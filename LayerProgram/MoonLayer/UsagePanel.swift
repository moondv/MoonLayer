//
//  UsagePanel.swift
//  MoonLayer
//
//  클로드 사용량(한도) 조회 모델과, 키로 토글되는 플로팅 패널. (도구/ai deck 에서 가져옴)
//

import AppKit
import Combine
import SwiftUI

// MARK: - 뷰모델

final class UsageViewModel: ObservableObject {
    static let shared = UsageViewModel()

    /// 왜 못 읽었는지에 따라 보여줄 버튼이 다르다.
    enum Failure {
        case general
        case tokenExpired
        /// 키체인 허용 창을 한 번 띄워야 하는 상태
        case keychainApproval
    }

    enum LoadState {
        case idle
        case loading
        case loaded([UsageBucket])
        case failed(message: String, reason: Failure)
    }

    @Published private(set) var state: LoadState = .idle
    @Published private(set) var updatedAt: Date?
    @Published private(set) var lastError: String?
    @Published private(set) var needsKeychainApproval = false

    private var lastAttemptAt: Date?
    private var task: Task<Void, Never>?
    private var refreshTimer: AnyCancellable?
    private let freshnessInterval: TimeInterval = 60
    private let refreshInterval: TimeInterval = 300

    var buckets: [UsageBucket] {
        if case .loaded(let buckets) = state { return buckets }
        return []
    }

    var errorMessage: String? {
        if case .failed(let message, _) = state { return message }
        return lastError
    }

    /// 메뉴 막대에 띄울 한도. 고른 항목이 없으면 가장 높은 항목으로 대신한다.
    func utilization(for selection: MenuBarUsageBucket) -> Double? {
        let buckets = buckets
        guard !buckets.isEmpty else { return nil }
        let highest = buckets.max { $0.utilization < $1.utilization }
        switch selection {
        case .fiveHour: return (buckets.first { $0.key == "five_hour" } ?? highest)?.utilization
        case .sevenDay: return (buckets.first { $0.key == "seven_day" } ?? highest)?.utilization
        case .highest: return highest?.utilization
        }
    }

    /// 메뉴 막대에 한도를 띄우는 설정일 때만 주기적으로 갱신한다. (키체인 허용 창은 띄우지 않는다)
    func syncMenuBarRefresh() {
        guard UserDefaults.standard.bool(forKey: MenuBarKey.showIcon),
              MenuBarRenderer.Config.current().needsUsage else {
            refreshTimer = nil
            return
        }
        loadIfNeeded()
        guard refreshTimer == nil else { return }
        refreshTimer = Timer.publish(every: refreshInterval, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.load() }
    }

    /// 최근에 한 번 시도했으면 다시 부르지 않는다. 화면을 여는 것만으로는 키체인 허용 창을 띄우지 않는다.
    func loadIfNeeded() {
        if let lastAttemptAt, Date().timeIntervalSince(lastAttemptAt) < freshnessInterval {
            return
        }
        load()
    }

    /// - Parameter interactive: 사용자가 버튼을 눌러 부른 조회인지. 아니면 키체인 허용 창을 띄우지 않는다.
    func load(interactive: Bool = false) {
        lastAttemptAt = Date()
        task?.cancel()
        if buckets.isEmpty {
            state = .loading
        }
        task = Task { [weak self] in
            do {
                let buckets = try await UsageService.fetchUsage(allowKeychainPrompt: interactive)
                try Task.checkCancellation()
                guard let self else { return }
                self.updatedAt = Date()
                self.lastError = nil
                self.needsKeychainApproval = false
                self.state = .loaded(buckets)
            } catch is CancellationError {
                // 새 조회가 시작돼 취소된 것이므로 화면은 그대로 둔다.
            } catch {
                guard let self, !Task.isCancelled else { return }
                let reason: Failure
                switch error {
                case UsageError.tokenExpired: reason = .tokenExpired
                case UsageError.keychainApprovalNeeded: reason = .keychainApproval
                default: reason = .general
                }
                self.needsKeychainApproval = reason == .keychainApproval
                if self.buckets.isEmpty {
                    self.state = .failed(message: error.localizedDescription, reason: reason)
                }
                self.lastError = error.localizedDescription
            }
        }
    }
}

// MARK: - 패널 컨트롤러

final class UsagePanelController {
    static let shared = UsagePanelController()

    private var panel: NSPanel?
    private var hostingView: NSHostingView<UsagePanelView>?
    private var clickMonitors: [Any] = []
    private var stateObserver: AnyCancellable?

    private init() {}

    func toggle() {
        if panel == nil {
            show()
        } else {
            close()
        }
    }

    func close() {
        for monitor in clickMonitors {
            NSEvent.removeMonitor(monitor)
        }
        clickMonitors.removeAll()
        stateObserver = nil
        panel?.orderOut(nil)
        panel = nil
        hostingView = nil
    }

    private func show() {
        guard panel == nil else { return }
        let model = UsageViewModel.shared
        let host = NSHostingView(rootView: UsagePanelView(model: model))

        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: host.fittingSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = host

        self.panel = panel
        self.hostingView = host

        // 상태가 바뀌면 내용 크기에 맞게 패널을 다시 맞춘다.
        stateObserver = model.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async { self?.resizeToFit() }
            }

        positionAtCenter()
        panel.orderFrontRegardless()
        installClickMonitors()
        model.loadIfNeeded()
    }

    /// 패널 밖을 클릭하면 닫는다.
    private func installClickMonitors() {
        let events: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: events, handler: { [weak self] _ in
            self?.close()
        }) {
            clickMonitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: events, handler: { [weak self] event in
            if let self, let panel = self.panel, event.window !== panel {
                self.close()
            }
            return event
        }) {
            clickMonitors.append(local)
        }
    }

    private func positionAtCenter() {
        guard let panel, let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        let size = panel.frame.size
        let origin = NSPoint(
            x: visible.midX - size.width / 2,
            y: visible.midY - size.height / 2 + visible.height * 0.12
        )
        panel.setFrameOrigin(origin)
    }

    private func resizeToFit() {
        guard let panel, let hostingView else { return }
        var size = hostingView.fittingSize
        if let visible = NSScreen.main?.visibleFrame {
            size.width = min(size.width, visible.width)
            size.height = min(size.height, visible.height)
        }
        guard size.width > 0, size.height > 0, size != panel.frame.size else { return }
        let center = NSPoint(x: panel.frame.midX, y: panel.frame.midY)
        panel.setFrame(
            NSRect(x: center.x - size.width / 2, y: center.y - size.height / 2,
                   width: size.width, height: size.height),
            display: true,
            animate: false
        )
    }
}

// MARK: - 패널 뷰

struct UsagePanelView: View {
    @ObservedObject var model: UsageViewModel

    var body: some View {
        UsageContentView(model: model)
            .padding(18)
            .frame(width: 330)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
    }
}

struct UsageContentView: View {
    @ObservedObject var model: UsageViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            switch model.state {
            case .idle, .loading:
                HStack {
                    Spacer()
                    ProgressView()
                        .controlSize(.small)
                    Spacer()
                }
                .padding(.vertical, 20)

            case .failed(let message, let reason):
                VStack(alignment: .leading, spacing: 10) {
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if reason == .keychainApproval {
                        keychainHint
                    }
                    HStack(spacing: 6) {
                        switch reason {
                        case .keychainApproval:
                            Button("키체인 접근 허용") { model.load(interactive: true) }
                                .buttonStyle(PillButtonStyle(prominent: true, compact: true))
                        case .tokenExpired:
                            Button("Claude Code로 갱신") {
                                ActionRunner.shared.perform(.openClaudeCode)
                                UsagePanelController.shared.close()
                            }
                            .buttonStyle(PillButtonStyle(prominent: true, compact: true))
                        case .general:
                            EmptyView()
                        }
                        Button("다시 시도") { model.load(interactive: true) }
                            .buttonStyle(PillButtonStyle(compact: true))
                        Button("웹에서 확인") {
                            ActionRunner.shared.perform(.usageWeb)
                            UsagePanelController.shared.close()
                        }
                        .buttonStyle(PillButtonStyle(compact: true))
                    }
                }

            case .loaded(let buckets):
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(buckets) { bucket in
                        bucketRow(bucket)
                    }
                    if model.needsKeychainApproval {
                        VStack(alignment: .leading, spacing: 6) {
                            keychainHint
                            Button("키체인 접근 허용") { model.load(interactive: true) }
                                .buttonStyle(PillButtonStyle(compact: true))
                        }
                    } else if let lastError = model.lastError {
                        Label(lastError, systemImage: "exclamationmark.triangle")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private var keychainHint: some View {
        Text("허용 창에서 ‘항상 허용’을 골라 주세요. Claude Code가 토큰을 다시 저장하면 허용 기록이 풀릴 수 있는데, 그때는 자동 갱신 대신 여기서만 다시 물어봐요.")
            .font(.caption2)
            .foregroundStyle(.tertiary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var header: some View {
        HStack(spacing: 6) {
            Text("Claude 사용량")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
            if let updatedAt = model.updatedAt {
                Text(updatedAt.formatted(date: .omitted, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
            Button {
                model.load(interactive: true)
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.caption.weight(.semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("새로고침")
        }
    }

    private func bucketRow(_ bucket: UsageBucket) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(bucket.label)
                    .font(.callout)
                Spacer()
                Text("\(Int(bucket.utilization))%")
                    .font(.callout.monospacedDigit().weight(.semibold))
                    .foregroundStyle(tintColor(for: bucket.utilization))
            }
            UsageBar(fraction: bucket.utilization / 100, color: tintColor(for: bucket.utilization))
            if let resetsAt = bucket.resetsAt {
                Text("\(resetsAt.formatted(date: .abbreviated, time: .shortened)) 리셋")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    /// 평소엔 중립 색, 한도에 가까워질 때만 색을 넣는다.
    private func tintColor(for utilization: Double) -> Color {
        switch utilization {
        case ..<60: return Theme.accent
        case ..<85: return .orange
        default: return .red
        }
    }
}

/// 시스템 ProgressView는 창이 비활성일 때 회색으로 바래므로, 항상 또렷한 색으로 직접 그린다.
struct UsageBar: View {
    let fraction: Double
    let color: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.14))
                Capsule()
                    .fill(color)
                    .frame(width: proxy.size.width * CGFloat(min(max(fraction, 0), 1)))
            }
        }
        .frame(height: 6)
    }
}
