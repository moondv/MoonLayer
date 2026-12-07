//
//  DeckAction.swift
//  MoonLayer
//
//  키에 연결할 수 있는 클로드(AI) 기능 정의. (도구/ai deck 의 기능을 가져와 정리)
//

import AppKit

enum DeckAction: String, CaseIterable, Identifiable, Codable {
    // 한도 · 상태
    case usagePanel
    case usageWeb
    case statusPage
    // 클로드 채팅
    case newChat
    case restartClaudeApp
    case openClaudeWeb
    case recents
    case projects
    case artifacts
    case design
    // Claude Code
    case openClaudeCode
    case continueClaudeCode
    case claudeCodeInFolder
    case claudeCodeWeb
    case openClaudeConfigFolder
    // 클립보드 프롬프트
    case askClipboard
    case summarizeClipboard
    case translateClipboard
    case explainCodeClipboard
    case proofreadClipboard
    // 바로가기
    case openConsole
    case openDocs

    var id: String { rawValue }

    enum Category: String, CaseIterable, Identifiable {
        case usage
        case chat
        case code
        case clipboard
        case shortcuts

        var id: String { rawValue }

        var title: String {
            switch self {
            case .usage: return "한도 · 상태"
            case .chat: return "클로드 채팅"
            case .code: return "Claude Code"
            case .clipboard: return "클립보드 프롬프트"
            case .shortcuts: return "바로가기"
            }
        }

        var actions: [DeckAction] {
            DeckAction.allCases.filter { $0.category == self }
        }
    }

    var category: Category {
        switch self {
        case .usagePanel, .usageWeb, .statusPage:
            return .usage
        case .newChat, .restartClaudeApp, .openClaudeWeb, .recents, .projects, .artifacts, .design:
            return .chat
        case .openClaudeCode, .continueClaudeCode, .claudeCodeInFolder, .claudeCodeWeb,
             .openClaudeConfigFolder:
            return .code
        case .askClipboard, .summarizeClipboard, .translateClipboard,
             .explainCodeClipboard, .proofreadClipboard:
            return .clipboard
        case .openConsole, .openDocs:
            return .shortcuts
        }
    }

    var title: String {
        switch self {
        case .usagePanel: return "클로드 한도 보기"
        case .usageWeb: return "사용량 웹페이지"
        case .statusPage: return "Anthropic 상태 페이지"
        case .newChat: return "새 채팅"
        case .restartClaudeApp: return "클로드 데스크톱 재시작"
        case .openClaudeWeb: return "클로드 웹 열기"
        case .recents: return "최근 대화"
        case .projects: return "프로젝트"
        case .artifacts: return "아티팩트"
        case .design: return "클로드 디자인"
        case .openClaudeCode: return "Claude Code 열기"
        case .continueClaudeCode: return "Claude Code 이어서 하기"
        case .claudeCodeInFolder: return "폴더 골라서 Claude Code 열기"
        case .claudeCodeWeb: return "Claude Code 웹"
        case .openClaudeConfigFolder: return "~/.claude 폴더 열기"
        case .askClipboard: return "클립보드로 질문"
        case .summarizeClipboard: return "클립보드 요약"
        case .translateClipboard: return "클립보드 번역"
        case .explainCodeClipboard: return "클립보드 코드 설명"
        case .proofreadClipboard: return "클립보드 글 다듬기"
        case .openConsole: return "Anthropic 콘솔"
        case .openDocs: return "Claude 문서"
        }
    }

    var subtitle: String {
        switch self {
        case .usagePanel: return "사용량 패널 표시 — 한 번 더 누르면 닫힘"
        case .usageWeb: return "claude.ai 설정의 사용량 페이지 열기"
        case .statusPage: return "장애·점검 여부 확인 (status.anthropic.com)"
        case .newChat: return "새 대화 시작 — 데스크톱 앱 또는 웹에서 열려요"
        case .restartClaudeApp: return "앱을 종료했다가 다시 실행"
        case .openClaudeWeb: return "브라우저에서 claude.ai 열기"
        case .recents: return "최근 대화 목록 열기"
        case .projects: return "프로젝트 목록 열기"
        case .artifacts: return "아티팩트 목록 열기 (데스크톱 앱 우선)"
        case .design: return "claude.ai/design 열기 (데스크톱 앱은 외부에서 여는 방법이 없어 브라우저로 열려요)"
        case .openClaudeCode: return "클로드 앱에서 Claude Code 새 세션 열기"
        case .continueClaudeCode: return "클로드 앱에서 마지막 Claude Code 세션 이어서 열기"
        case .claudeCodeInFolder: return "폴더를 선택하면 클로드 앱에서 그 폴더로 Claude Code 세션 열기"
        case .claudeCodeWeb: return "claude.ai/code 열기"
        case .openClaudeConfigFolder: return "Claude Code 설정 폴더를 Finder로 열기"
        case .askClipboard: return "복사해 둔 내용을 새 채팅에 붙여서 질문"
        case .summarizeClipboard: return "복사해 둔 내용을 요약해 달라고 요청"
        case .translateClipboard: return "복사해 둔 내용을 한↔영 번역 요청"
        case .explainCodeClipboard: return "복사해 둔 코드를 설명해 달라고 요청"
        case .proofreadClipboard: return "복사해 둔 글의 맞춤법·어순 교정 요청"
        case .openConsole: return "console.anthropic.com 열기"
        case .openDocs: return "docs.claude.com 열기"
        }
    }

    var systemImage: String {
        switch self {
        case .usagePanel: return "gauge.with.needle"
        case .usageWeb: return "chart.bar"
        case .statusPage: return "waveform.path.ecg"
        case .newChat: return "plus.bubble"
        case .restartClaudeApp: return "arrow.clockwise"
        case .openClaudeWeb: return "safari"
        case .recents: return "clock"
        case .projects: return "folder"
        case .artifacts: return "shippingbox"
        case .design: return "paintpalette"
        case .openClaudeCode: return "terminal"
        case .continueClaudeCode: return "arrow.uturn.forward"
        case .claudeCodeInFolder: return "folder.badge.plus"
        case .claudeCodeWeb: return "globe"
        case .openClaudeConfigFolder: return "gearshape.2"
        case .askClipboard: return "questionmark.bubble"
        case .summarizeClipboard: return "text.append"
        case .translateClipboard: return "character.bubble"
        case .explainCodeClipboard: return "curlybraces"
        case .proofreadClipboard: return "pencil.and.outline"
        case .openConsole: return "hammer"
        case .openDocs: return "book"
        }
    }

    /// 클립보드 프롬프트 기능이 새 채팅에 붙여 보내는 지시문
    var promptPrefix: String? {
        switch self {
        case .summarizeClipboard: return """
            다음 내용을 요약해줘.
            - 핵심 주장과 결론을 먼저 한두 문장으로
            - 이어서 중요한 세부 내용을 불릿 3~5개로
            - 원문에 없는 내용은 추가하지 마
            """
        case .translateClipboard: return """
            다음 텍스트를 번역해줘. 한국어면 영어로, 다른 언어면 한국어로.
            - 직역 대신 의미가 그대로 전달되는 자연스러운 문장으로
            - 전문 용어는 번역 뒤 괄호에 원어를 병기
            - 번역문만 출력하고 다른 설명은 붙이지 마
            """
        case .explainCodeClipboard: return """
            다음 코드를 설명해줘.
            - 먼저 이 코드가 전체적으로 무슨 일을 하는지 한 문단으로
            - 핵심 로직을 흐름 순서대로 단계별로
            - 버그 가능성이나 개선할 점이 있으면 마지막에 따로 정리
            """
        case .proofreadClipboard: return """
            다음 글에서 이상한 부분을 찾아 고쳐줘.
            - 맞춤법·띄어쓰기 오류
            - 어색한 어순과 문장 구조
            - 문맥에 맞지 않는 단어
            원래 어조와 의미는 유지해. 고친 글 전체를 먼저 보여주고, 무엇을 왜 고쳤는지 목록으로 알려줘.
            """
        default:
            return nil
        }
    }
}

// MARK: - 실행

final class ActionRunner {
    static let shared = ActionRunner()

    static let claudeBundleID = "com.anthropic.claudefordesktop"
    static let preferWebChatKey = "preferWebChat"

    private init() {}

    func perform(_ action: KeyAction) {
        switch action {
        case .shortcut(let shortcut):
            send(shortcut)
        case .deck(let deck):
            perform(deck)
        case .macro(let macro):
            perform(macro)
        case .link(let link):
            perform(link)
        }
    }

    // MARK: 연결 (앱·웹·파일·단축어·시스템)

    private func perform(_ link: LinkAction) {
        switch link {
        case .openApp(let path):
            NSWorkspace.shared.openApplication(
                at: URL(fileURLWithPath: path),
                configuration: NSWorkspace.OpenConfiguration()
            ) { _, _ in }
        case .openURL(let raw):
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            openURL(trimmed.contains("://") ? trimmed : "https://" + trimmed)
        case .openFile(let path):
            NSWorkspace.shared.open(URL(fileURLWithPath: path))
        case .runShortcut(let name):
            Self.runShortcut(named: name)
        case .system(let action):
            perform(action)
        }
    }

    private func perform(_ action: SystemAction) {
        switch action {
        case .focusOn:
            Self.runShortcut(named: FocusShortcut.onName)
        case .focusOff:
            Self.runShortcut(named: FocusShortcut.offName)
        case .mirroringToggle:
            toggleDisplayMirroring()
        case .displaySettings:
            openURL("x-apple.systempreferences:com.apple.Displays-Settings.extension")
        case .sleepDisplay:
            Self.runTool("/usr/bin/pmset", ["displaysleepnow"])
        case .lockScreen:
            sendKeys(keyCode: 12, flags: [.control, .command], display: "⌃⌘Q")
        case .screenSaver:
            NSWorkspace.shared.openApplication(
                at: URL(fileURLWithPath: "/System/Library/CoreServices/ScreenSaverEngine.app"),
                configuration: NSWorkspace.OpenConfiguration()
            ) { _, _ in }
        case .muteToggle:
            runAppleScript("set volume output muted (not (output muted of (get volume settings)))")
        case .volumeUp:
            runAppleScript("set v to (output volume of (get volume settings)) + 7\nif v > 100 then set v to 100\nset volume output volume v")
        case .volumeDown:
            runAppleScript("set v to (output volume of (get volume settings)) - 7\nif v < 0 then set v to 0\nset volume output volume v")
        case .screenshot:
            sendKeys(keyCode: 21, flags: [.shift, .command], display: "⇧⌘4")
        }
    }

    private func sendKeys(keyCode: UInt16, flags: NSEvent.ModifierFlags, display: String) {
        send(ShortcutKey(keyCode: keyCode, modifiers: flags.rawValue, display: display))
    }

    private func runAppleScript(_ source: String) {
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        if error != nil { NSSound.beep() }
    }

    /// 화면이 둘 이상이면 미러링을 켜고, 이미 미러링 중이면 끈다.
    private func toggleDisplayMirroring() {
        var count: UInt32 = 0
        CGGetOnlineDisplayList(0, nil, &count)
        guard count >= 2 else {
            // 연결된 외부 화면이 없으면 AirPlay 등을 고를 수 있는 디스플레이 설정을 대신 연다.
            NSSound.beep()
            openURL("x-apple.systempreferences:com.apple.Displays-Settings.extension")
            return
        }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetOnlineDisplayList(count, &ids, &count)
        let main = CGMainDisplayID()
        let isMirrored = ids.contains { CGDisplayIsInMirrorSet($0) != 0 }

        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success, let config else { return }
        for id in ids where id != main {
            CGConfigureDisplayMirrorOfDisplay(config, id, isMirrored ? kCGNullDirectDisplay : main)
        }
        CGCompleteDisplayConfiguration(config, .forSession)
    }

    // MARK: 명령줄 도구

    /// 단축어 앱의 단축어를 이름으로 실행한다. 없는 이름이면 소리만 낸다.
    static func runShortcut(named name: String) {
        DispatchQueue.global(qos: .userInitiated).async {
            let status = runToolSync("/usr/bin/shortcuts", ["run", name])
            if status != 0 {
                DispatchQueue.main.async { NSSound.beep() }
            }
        }
    }

    static func runTool(_ path: String, _ arguments: [String]) {
        DispatchQueue.global(qos: .userInitiated).async {
            _ = runToolSync(path, arguments)
        }
    }

    private nonisolated static func runToolSync(_ path: String, _ arguments: [String]) -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus
        } catch {
            return -1
        }
    }

    /// 단축어 앱에 등록된 단축어 이름 목록
    nonisolated static func listShortcuts() -> [String] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
        process.arguments = ["list"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return []
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
            .split(separator: "\n")
            .map { String($0) }
            .filter { !$0.isEmpty }
    }

    // MARK: 매크로

    private func perform(_ macro: MacroAction) {
        switch macro {
        case .typeText(let text, let pressReturn):
            type(text, pressReturn: pressReturn)
        case .openURL(let raw):
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            let urlString = trimmed.contains("://") ? trimmed : "https://" + trimmed
            openURL(urlString)
        case .openApp(let path):
            NSWorkspace.shared.openApplication(
                at: URL(fileURLWithPath: path),
                configuration: NSWorkspace.OpenConfiguration()
            ) { _, _ in }
        }
    }

    /// 글자를 그대로 타이핑한다. 한글 등 어떤 글자든 유니코드로 직접 넣는다.
    private func type(_ text: String, pressReturn: Bool) {
        guard Self.isAccessibilityTrusted else {
            Self.requestAccessibility()
            return
        }
        let source = CGEventSource(stateID: .hidSystemState)
        let units = Array(text.utf16)
        var index = 0
        while index < units.count {
            let chunk = Array(units[index..<min(index + 16, units.count)])
            for keyDown in [true, false] {
                guard let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: keyDown) else { continue }
                event.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
                event.post(tap: .cghidEventTap)
            }
            index += 16
        }
        if pressReturn {
            for keyDown in [true, false] {
                CGEvent(keyboardEventSource: source, virtualKey: 36, keyDown: keyDown)?.post(tap: .cghidEventTap)
            }
        }
    }

    // MARK: 단축키 전송

    static var isAccessibilityTrusted: Bool {
        AXIsProcessTrusted()
    }

    static func requestAccessibility() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    private func send(_ shortcut: ShortcutKey) {
        guard Self.isAccessibilityTrusted else {
            Self.requestAccessibility()
            return
        }
        let source = CGEventSource(stateID: .hidSystemState)
        for keyDown in [true, false] {
            guard let event = CGEvent(
                keyboardEventSource: source,
                virtualKey: CGKeyCode(shortcut.keyCode),
                keyDown: keyDown
            ) else { continue }
            event.flags = shortcut.cgFlags
            event.post(tap: .cghidEventTap)
        }
    }

    // MARK: 클로드 기능

    func perform(_ action: DeckAction) {
        switch action {
        case .usagePanel:
            UsagePanelController.shared.toggle()
        case .usageWeb:
            openURL("https://claude.ai/settings/usage")
        case .statusPage:
            openURL("https://status.anthropic.com")
        case .newChat:
            openChat()
        case .restartClaudeApp:
            restartClaudeApp()
        case .openClaudeWeb:
            openURL("https://claude.ai")
        case .recents:
            openClaudeRoute(deepLinkPath: "chat", webPath: "recents")
        case .projects:
            openClaudeRoute(deepLinkPath: "project", webPath: "projects")
        case .artifacts:
            // 데스크톱 앱은 /code/artifacts 를 /epitaxy/apps 로 옮겨 보여준다. 이 경로는 딥링크로 열 수 있다.
            openClaudeRoute(deepLinkPath: "epitaxy/apps", webPath: "artifacts")
        case .design:
            // 데스크톱 앱의 디자인 창은 앱 화면 안에서만 열리고, 딥링크·유니버설 링크·메뉴 어디에도
            // 바깥에서 부를 진입점이 없다. (앱 코드 확인) 그래서 브라우저로 연다.
            openURL("https://claude.ai/design")
        case .openClaudeCode:
            openClaudeCodeApp(query: "")
        case .continueClaudeCode:
            openClaudeCodeApp(path: "continue", query: "session=last&")
        case .claudeCodeInFolder:
            openClaudeCodeInPickedFolder()
        case .claudeCodeWeb:
            openURL("https://claude.ai/code")
        case .openClaudeConfigFolder:
            NSWorkspace.shared.open(realHomeDirectory.appendingPathComponent(".claude"))
        case .askClipboard, .summarizeClipboard, .translateClipboard,
             .explainCodeClipboard, .proofreadClipboard:
            promptFromClipboard(prefix: action.promptPrefix)
        case .openConsole:
            openURL("https://console.anthropic.com")
        case .openDocs:
            openURL("https://docs.claude.com")
        }
    }

    private func openURL(_ string: String) {
        guard let url = URL(string: string) else { return }
        NSWorkspace.shared.open(url)
    }

    private var prefersWebChat: Bool {
        UserDefaults.standard.bool(forKey: Self.preferWebChatKey)
    }

    private var runningClaudeApp: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: Self.claudeBundleID).first
    }

    private var claudeAppURL: URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.claudeBundleID)
    }

    /// claude.ai 라우트를 데스크톱 앱이 있으면 claude:// 딥링크로, 없거나 웹 선호면 브라우저로 연다.
    private func openClaudeRoute(deepLinkPath: String, webPath: String) {
        if !prefersWebChat, claudeAppURL != nil,
           let deepLink = URL(string: "claude://claude.ai/\(deepLinkPath)"),
           NSWorkspace.shared.open(deepLink) {
            return
        }
        openURL("https://claude.ai/\(webPath)")
    }

    private func openChat() {
        if prefersWebChat || claudeAppURL == nil {
            openURL("https://claude.ai/new")
            return
        }
        if let url = URL(string: "claude://claude.ai/new"), NSWorkspace.shared.open(url) {
            return
        }
        activateClaudeApp()
    }

    private func activateClaudeApp() {
        if let app = runningClaudeApp {
            app.unhide()
            app.activate()
            return
        }
        guard let url = claudeAppURL else {
            openURL("https://claude.ai")
            return
        }
        NSWorkspace.shared.openApplication(at: url, configuration: .init()) { _, _ in }
    }

    private func restartClaudeApp() {
        guard let app = runningClaudeApp else {
            activateClaudeApp()
            return
        }
        app.terminate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.activateClaudeApp()
        }
    }

    private var realHomeDirectory: URL {
        if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir {
            return URL(fileURLWithPath: String(cString: dir))
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }

    // MARK: Claude Code (클로드 데스크톱 앱)

    /// 클로드 앱이 자기 Dock 메뉴에서 쓰는 것과 같은 딥링크로 Claude Code를 연다.
    /// 앱이 없거나 웹 선호면 claude.ai/code 로 대신한다.
    private func openClaudeCodeApp(path: String = "new", query: String) {
        guard !prefersWebChat, claudeAppURL != nil,
              let link = URL(string: "claude://code/\(path)?\(query)source=desktop_action"),
              NSWorkspace.shared.open(link) else {
            openURL("https://claude.ai/code")
            return
        }
    }

    private func openClaudeCodeInPickedFolder() {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = "Claude Code를 열 폴더를 선택하세요"
        panel.prompt = "이 폴더로 열기"
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        let encoded = folder.path.addingPercentEncoding(withAllowedCharacters: allowed) ?? folder.path
        openClaudeCodeApp(query: "folder=\(encoded)&")
    }

    // MARK: 클립보드 프롬프트

    private func promptFromClipboard(prefix: String?) {
        guard let clipboard = NSPasteboard.general.string(forType: .string),
              !clipboard.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            NSSound.beep()
            return
        }
        var text = clipboard
        if text.count > 6000 {
            text = String(text.prefix(6000)) + "\n…(이하 생략)"
        }
        let query = prefix.map { "\($0)\n\n\(text)" } ?? text
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: allowed) else {
            NSSound.beep()
            return
        }
        // 데스크톱 앱 딥링크는 1,024자에서 잘리므로 더 긴 내용은 웹으로 보낸다.
        if !prefersWebChat, claudeAppURL != nil, query.count <= 1024,
           let deepLink = URL(string: "claude://claude.ai/new?q=\(encoded)"),
           NSWorkspace.shared.open(deepLink) {
            return
        }
        openURL("https://claude.ai/new?q=\(encoded)")
    }
}
