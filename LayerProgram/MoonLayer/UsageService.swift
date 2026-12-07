//
//  UsageService.swift
//  MoonLayer
//
//  Claude Code OAuth 토큰(키체인)으로 사용량 한도를 조회
//

import Foundation
import OSLog
import Security

/// 키체인 허용 창이 왜 떴는지 확인할 수 있게 남긴다.
/// 확인: log show --predicate 'subsystem == "deck.MoonLayer"' --info --last 1h
nonisolated let usageLog = Logger(subsystem: "deck.MoonLayer", category: "usage")

nonisolated struct UsageBucket: Identifiable, Sendable {
    let id = UUID()
    /// 응답의 원본 키 (five_hour 등). 메뉴 막대에 어떤 항목을 띄울지 고르는 데 쓴다.
    let key: String
    let label: String
    /// 0~100 사용률(%)
    let utilization: Double
    let resetsAt: Date?
}

nonisolated enum UsageError: LocalizedError {
    case tokenExpired
    case rateLimited(retryAfterSeconds: Int?)
    case offline
    /// 키체인 항목을 읽으려면 사용자가 허용 창에서 한 번 승인해야 하는 상태
    case keychainApprovalNeeded

    var errorDescription: String? {
        switch self {
        case .tokenExpired:
            return "Claude Code 토큰이 만료됐어요. 터미널에서 claude를 한 번 실행하면 자동으로 갱신돼요."
        case .rateLimited(let seconds):
            if let seconds {
                let minutes = max(1, seconds / 60)
                return "요청이 제한됐어요. 약 \(minutes)분 후에 다시 시도해 주세요."
            }
            return "요청이 제한됐어요. 잠시 후 다시 시도해 주세요."
        case .offline:
            return "네트워크에 연결할 수 없어요. 연결을 확인한 뒤 다시 시도해 주세요."
        case .keychainApprovalNeeded:
            return "Claude 로그인 정보를 읽으려면 키체인 접근 허용이 필요해요."
        }
    }
}

nonisolated enum UsageService {

    /// - Parameter allowKeychainPrompt: 사용자가 직접 부른 조회인지 여부.
    ///   자동 갱신은 `false`로 불러, 일하는 도중에 키체인 허용 창이 갑자기 뜨지 않게 한다.
    static func fetchUsage(allowKeychainPrompt: Bool) async throws -> [UsageBucket] {
        try await fetchUsage(allowKeychainPrompt: allowKeychainPrompt, afterRefreshingToken: false)
    }

    private static func fetchUsage(
        allowKeychainPrompt: Bool,
        afterRefreshingToken: Bool
    ) async throws -> [UsageBucket] {
        // 키체인 조회는 시스템 대화상자 때문에 오래 걸릴 수 있어 메인 스레드 밖에서 읽는다.
        let credentials = try await Task.detached(priority: .userInitiated) {
            try ClaudeCredentialStore.shared.credentials(allowPrompt: allowKeychainPrompt)
        }.value
        // 이 엔드포인트는 만료된 토큰에도 401 대신 429를 돌려주므로 만료를 먼저 확인한다.
        if let expiresAt = credentials.expiresAt, expiresAt < Date() {
            throw UsageError.tokenExpired
        }
        guard let url = URL(string: "https://api.anthropic.com/api/oauth/usage") else {
            throw DeckError("잘못된 URL이에요.")
        }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(credentials.token)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // 응답이 없는 네트워크에서 무한정 기다리지 않게 제한을 둔다.
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch let error as URLError {
            switch error.code {
            case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost,
                 .cannotConnectToHost, .dataNotAllowed, .timedOut:
                throw UsageError.offline
            case .cancelled:
                throw CancellationError()
            default:
                throw error
            }
        }
        guard let http = response as? HTTPURLResponse else {
            throw DeckError("서버 응답을 해석할 수 없어요.")
        }
        if http.statusCode == 401 {
            // 들고 있던 토큰이 만료 시각보다 먼저 무효가 됐을 수 있다.
            // (다른 기기에서 다시 로그인하는 등) 키체인에서 한 번만 다시 읽어 본다.
            if credentials.fromCache, !afterRefreshingToken {
                ClaudeCredentialStore.shared.discardCache()
                return try await fetchUsage(
                    allowKeychainPrompt: allowKeychainPrompt,
                    afterRefreshingToken: true
                )
            }
            throw UsageError.tokenExpired
        }
        if http.statusCode == 429 {
            let retryAfter = http.value(forHTTPHeaderField: "Retry-After").flatMap(Int.init)
            throw UsageError.rateLimited(retryAfterSeconds: retryAfter)
        }
        guard http.statusCode == 200 else {
            throw DeckError("API 오류가 발생했어요. (HTTP \(http.statusCode))")
        }
        return try await Task.detached(priority: .userInitiated) {
            try parse(data)
        }.value
    }

    // MARK: - 응답 파싱

    private static let knownBuckets: [(key: String, label: String)] = [
        ("five_hour", "5시간 세션"),
        ("seven_day", "주간 · 전체"),
        ("seven_day_opus", "주간 · Opus"),
        ("seven_day_sonnet", "주간 · Sonnet"),
        ("seven_day_oauth_apps", "주간 · 연동 앱"),
    ]

    /// 이름을 아는 항목만 보여준다. 응답에는 뜻을 알 수 없는 키(`nimbus_quill` 같은)도
    /// 섞여 오는데, 무슨 한도인지 모르는 걸 띄워 봐야 읽는 사람만 헷갈린다.
    /// 새 항목이 필요해지면 `knownBuckets`에 이름을 붙여 추가한다.
    private static func parse(_ data: Data) throws -> [UsageBucket] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw DeckError("사용량 데이터를 해석할 수 없어요.")
        }
        let buckets = knownBuckets.compactMap { key, label in
            makeBucket(from: root[key], key: key, label: label)
        }
        guard !buckets.isEmpty else {
            throw DeckError("사용량 항목이 없어요. 응답 형식이 바뀌었을 수 있어요.")
        }
        return buckets
    }

    private static func makeBucket(from value: Any?, key: String, label: String) -> UsageBucket? {
        guard let dict = value as? [String: Any],
              let number = dict["utilization"] as? NSNumber else {
            return nil
        }
        var resetsAt: Date?
        if let raw = dict["resets_at"] as? String {
            resetsAt = parseDate(raw)
        }
        return UsageBucket(
            key: key,
            label: label,
            utilization: min(max(number.doubleValue, 0), 100),
            resetsAt: resetsAt
        )
    }

    private static func parseDate(_ string: String) -> Date? {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = withFraction.date(from: string) { return date }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: string)
    }
}

// MARK: - 키체인

/// Claude Code가 키체인에 넣어 둔 OAuth 토큰을 읽고, 만료 전까지 메모리에 들고 있는다.
///
/// 키체인을 읽을 때마다 macOS가 "MoonLayer이 항목에 접근하려고 합니다" 창을 띄울 수 있다.
/// 한 번 '항상 허용'을 눌러도 Claude Code가 토큰을 다시 저장하면 허용 기록이 풀리곤 해서,
/// 5분마다 읽으면 그때마다 창이 튀어나온다. 그래서
///   1. 토큰이 만료되기 전까지는 읽어 둔 값을 그대로 쓰고,
///   2. 자동 갱신 중에는 시스템 창이 아예 뜨지 않게 막는다. (사용자가 직접 누를 때만 띄운다)
private nonisolated final class ClaudeCredentialStore: @unchecked Sendable {
    static let shared = ClaudeCredentialStore()

    struct Credentials {
        let token: String
        let expiresAt: Date?
        /// 키체인을 새로 읽지 않고 들고 있던 값을 쓴 경우
        let fromCache: Bool
    }

    /// 만료 직전 토큰으로 요청을 보내지 않도록 두는 여유
    private let expiryMargin: TimeInterval = 120
    /// 만료 시각을 모르는 토큰을 들고 있을 최대 시간
    private let maxAgeWithoutExpiry: TimeInterval = 1800

    private let lock = NSLock()
    private var cachedToken: String?
    private var cachedExpiresAt: Date?
    private var cachedReadAt: Date?

    private init() {}

    /// 키체인 접근은 시스템 창 때문에 오래 걸릴 수 있으므로 메인 스레드 밖에서 부른다.
    func credentials(allowPrompt: Bool) throws -> Credentials {
        lock.lock()
        defer { lock.unlock() }

        if let cachedToken, isCacheUsable(now: Date()) {
            return Credentials(token: cachedToken, expiresAt: cachedExpiresAt, fromCache: true)
        }
        let fresh = try readFromKeychain(allowPrompt: allowPrompt)
        cachedToken = fresh.token
        cachedExpiresAt = fresh.expiresAt
        cachedReadAt = Date()
        return Credentials(token: fresh.token, expiresAt: fresh.expiresAt, fromCache: false)
    }

    func discardCache() {
        lock.lock()
        defer { lock.unlock() }
        cachedToken = nil
        cachedExpiresAt = nil
        cachedReadAt = nil
    }

    private func isCacheUsable(now: Date) -> Bool {
        if let cachedExpiresAt {
            return cachedExpiresAt.timeIntervalSince(now) > expiryMargin
        }
        guard let cachedReadAt else { return false }
        return now.timeIntervalSince(cachedReadAt) < maxAgeWithoutExpiry
    }

    // MARK: 읽기

    /// Claude Code는 버전에 따라 "Claude Code-credentials" 또는
    /// "Claude Code-credentials-<해시>" 서비스 이름으로 저장한다. 예전 이름으로 남은
    /// 항목까지 읽으면 쓰지도 않는 항목 때문에 허용 창이 한 번 더 뜨므로,
    /// 가장 최근에 저장된 것부터 보고 쓸 만한 토큰이 나오면 거기서 멈춘다.
    private func readFromKeychain(allowPrompt: Bool) throws -> (token: String, expiresAt: Date?) {
        var needsApproval = false

        for item in credentialItems() {
            // Claude Code가 토큰을 새로 쓸 때마다 키체인 허용 목록이 초기화돼 `/usr/bin/security`만 남는다.
            // 그 도구는 항상 허용돼 있으니 먼저 그걸로 읽으면 허용 창이 아예 뜨지 않는다.
            if let data = readViaSecurityTool(service: item.service, account: item.account),
               let parsed = parseCredentials(data) {
                usageLog.info("키체인 읽기 성공(security): \(item.service, privacy: .public)")
                return parsed
            }
            switch copyData(service: item.service, account: item.account, allowPrompt: allowPrompt) {
            case .success(let data):
                if let parsed = parseCredentials(data) {
                    usageLog.info("키체인 읽기 성공: \(item.service, privacy: .public)")
                    return parsed
                }
            case .needsApproval(let status):
                usageLog.info("""
                    키체인 허용 필요: \(item.service, privacy: .public) \
                    상태=\(status, privacy: .public) 허용창=\(allowPrompt, privacy: .public)
                    """)
                needsApproval = true
            case .failure:
                continue
            }
        }

        if needsApproval {
            throw UsageError.keychainApprovalNeeded
        }
        throw DeckError("Claude Code 로그인 정보를 키체인에서 찾을 수 없어요. Claude Code에 로그인되어 있는지 확인해 주세요.")
    }

    private struct CredentialItem {
        let service: String
        let account: String?
        let modifiedAt: Date
    }

    /// 데이터 없이 속성만 조회하면 허용 창 없이 어떤 항목이 있는지 알 수 있다.
    private func credentialItems() -> [CredentialItem] {
        let fallback = [CredentialItem(service: "Claude Code-credentials", account: nil, modifiedAt: .distantPast)]
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecMatchLimit as String: kSecMatchLimitAll,
            kSecReturnAttributes as String: true,
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let items = result as? [[String: Any]] else {
            return fallback
        }
        let candidates = items.compactMap { attributes -> CredentialItem? in
            guard let service = attributes[kSecAttrService as String] as? String,
                  service.hasPrefix("Claude Code-credentials") else {
                return nil
            }
            return CredentialItem(
                service: service,
                account: attributes[kSecAttrAccount as String] as? String,
                modifiedAt: attributes[kSecAttrModificationDate as String] as? Date ?? .distantPast
            )
        }
        guard !candidates.isEmpty else { return fallback }
        return candidates.sorted { $0.modifiedAt > $1.modifiedAt }
    }

    /// `security find-generic-password -w` 로 비밀번호(토큰 JSON)만 읽는다. 창이 뜨며 멈추는 일이 없게 8초 안에 못 끝내면 포기한다.
    private func readViaSecurityTool(service: String, account: String?) -> Data? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        var arguments = ["find-generic-password", "-s", service]
        if let account {
            arguments += ["-a", account]
        }
        arguments.append("-w")
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return nil
        }
        let finished = DispatchGroup()
        finished.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            process.waitUntilExit()
            finished.leave()
        }
        if finished.wait(timeout: .now() + 8) == .timedOut {
            process.terminate()
            return nil
        }
        guard process.terminationStatus == 0 else { return nil }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        return data.isEmpty ? nil : data
    }

    private enum ReadResult {
        case success(Data)
        case needsApproval(OSStatus)
        case failure(OSStatus)
    }

    private func copyData(service: String, account: String?, allowPrompt: Bool) -> ReadResult {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        // 같은 서비스 이름이 여러 개면 속성 조회에서 고른 그 항목을 그대로 읽는다.
        if let account {
            query[kSecAttrAccount as String] = account
        }

        var item: CFTypeRef?
        let status = KeychainInteraction.run(allowingUI: allowPrompt) {
            SecItemCopyMatching(query as CFDictionary, &item)
        }
        switch status {
        case errSecSuccess:
            guard let data = item as? Data else { return .failure(status) }
            return .success(data)
        case errSecInteractionNotAllowed, errSecInteractionRequired,
             errSecUserCanceled, errSecAuthFailed:
            return .needsApproval(status)
        default:
            return .failure(status)
        }
    }

    private func parseCredentials(_ data: Data) -> (token: String, expiresAt: Date?)? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let oauth = root["claudeAiOauth"] as? [String: Any],
              let token = oauth["accessToken"] as? String else {
            return nil
        }
        var expiresAt: Date?
        if let millis = (oauth["expiresAt"] as? NSNumber)?.doubleValue {
            expiresAt = Date(timeIntervalSince1970: millis / 1000)
        }
        return (token: token, expiresAt: expiresAt)
    }
}

/// 키체인 접근 허용 창을 잠시 막아 두는 스위치.
///
/// SecItem 쪽 `kSecUseAuthenticationUI`는 데이터 보호 키체인에만 먹히고, Claude Code가
/// 쓰는 login 키체인 항목에는 듣지 않는다. 그 항목까지 막으려면 예전 API인
/// `SecKeychainSetUserInteractionAllowed`를 써야 하는데, SDK 헤더에서는 빠졌지만 심벌은
/// 그대로 남아 있어 dlsym으로 찾아 쓴다. 찾지 못하면 지금까지처럼 창이 뜨게 둔다.
private nonisolated enum KeychainInteraction {
    private typealias SetUserInteractionAllowed = @convention(c) (UInt8) -> OSStatus

    private static let setAllowed: SetUserInteractionAllowed? = {
        // RTLD_DEFAULT: 이미 올라와 있는 이미지에서 찾는다.
        guard let symbol = dlsym(
            UnsafeMutableRawPointer(bitPattern: -2),
            "SecKeychainSetUserInteractionAllowed"
        ) else {
            usageLog.info("키체인 허용 창 억제를 쓸 수 없음 (심벌 없음)")
            return nil
        }
        return unsafeBitCast(symbol, to: SetUserInteractionAllowed.self)
    }()

    /// 프로세스 전체에 걸리는 설정이라, 호출하는 쪽에서 한 번에 하나씩만 들어와야 한다.
    static func run(allowingUI: Bool, _ body: () -> OSStatus) -> OSStatus {
        guard !allowingUI, let setAllowed else { return body() }
        _ = setAllowed(0)
        defer { _ = setAllowed(1) }
        return body()
    }
}

nonisolated struct DeckError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}
