//
//  MenuBarController.swift
//  MoonLayer
//
//  메뉴 막대 항목(NSStatusItem)과 클릭하면 뜨는 팝오버를 직접 관리한다.
//

import AppKit
import Combine
import SwiftUI

final class MenuBarController: NSObject, NSPopoverDelegate {
    static let shared = MenuBarController()

    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var popoverMonitors: [Any] = []
    private var defaultsObserver: AnyCancellable?
    private var usageObserver: AnyCancellable?
    private var wakeObserver: AnyCancellable?
    private var characterTimer: AnyCancellable?
    private var characterBeat = 0

    /// 8박자 중 마지막 한 박자만 눈을 감는다. (4초쯤에 한 번 깜빡)
    private let characterBeatCount = 8

    private override init() {
        super.init()
    }

    // MARK: 설정 반영

    var isInstalled: Bool { statusItem != nil }

    /// 설정이 바뀌었을 때 부른다. 메뉴 막대 항목을 만들거나 없애고 모습을 다시 그린다.
    func applySettings() {
        startObservingIfNeeded()
        UsageViewModel.shared.syncMenuBarRefresh()
        if UserDefaults.standard.bool(forKey: MenuBarKey.showIcon) {
            installIfNeeded()
            refresh()
        } else {
            remove()
        }
    }

    /// 메뉴 막대를 껐다 켜도 계속 설정 변화를 알아차려야 하므로, 항목과 상관없이 한 번만 건다.
    private func startObservingIfNeeded() {
        if defaultsObserver == nil {
            defaultsObserver = NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in self?.applySettings() }
        }
        if wakeObserver == nil {
            // 잠자기에서 깨면 그동안 못 받은 한도를 바로 다시 읽는다.
            wakeObserver = NSWorkspace.shared.notificationCenter
                .publisher(for: NSWorkspace.didWakeNotification)
                .sink { _ in
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                        UsageViewModel.shared.load()
                    }
                }
        }
        if usageObserver == nil {
            usageObserver = UsageViewModel.shared.objectWillChange
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in
                    DispatchQueue.main.async { self?.refresh() }
                }
        }
    }

    private func installIfNeeded() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(statusItemClicked)
        item.button?.imagePosition = .imageLeading
        statusItem = item
    }

    private func remove() {
        closePopover()
        stopCharacterAnimation()
        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
        }
        statusItem = nil
    }

    // MARK: 그리기

    func refresh() {
        guard let button = statusItem?.button else { return }
        let config = MenuBarRenderer.Config.current()
        let utilization = config.needsUsage
            ? UsageViewModel.shared.utilization(for: config.bucket)
            : nil

        syncCharacterAnimation(config)
        button.image = MenuBarRenderer.image(
            config: config,
            utilization: utilization,
            showsAlt: characterBeat == characterBeatCount - 1
        )
        button.attributedTitle = MenuBarRenderer.title(config: config, utilization: utilization)

        var lines = ["MoonLayer"]
        if config.needsUsage {
            if let utilization {
                lines.append("Claude 사용량 \(Int(utilization))%")
                if config.style == .character, config.characterReacts {
                    lines.append(CharacterArt.Mood.of(utilization).summary)
                }
            } else if let message = UsageViewModel.shared.errorMessage {
                lines.append("한도를 못 읽었어요 — \(message)")
            } else {
                lines.append("한도를 불러오는 중…")
            }
        }
        button.toolTip = lines.joined(separator: "\n")
    }

    // MARK: 캐릭터 움직임

    /// 캐릭터를 띄우는 동안에만 타이머를 돌린다.
    private func syncCharacterAnimation(_ config: MenuBarRenderer.Config) {
        guard config.style == .character, config.characterAnimates else {
            stopCharacterAnimation()
            return
        }
        guard characterTimer == nil else { return }
        characterTimer = Timer.publish(every: 0.55, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self else { return }
                self.characterBeat = (self.characterBeat + 1) % self.characterBeatCount
                self.refresh()
            }
    }

    private func stopCharacterAnimation() {
        characterTimer = nil
        characterBeat = 0
    }

    // MARK: 팝오버

    @objc private func statusItemClicked() {
        if let popover, popover.isShown {
            closePopover()
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let button = statusItem?.button else { return }
        // 아이콘을 누른 순간 곧바로 최신 한도를 읽는다. (메뉴 막대 숫자·게이지도 같이 갱신된다)
        UsageViewModel.shared.load()
        let model = AppModel.shared
        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = false
        popover.delegate = self
        popover.contentViewController = NSHostingController(
            rootView: MenuBarPanel()
                .environmentObject(model.ble)
        )

        // 앱을 먼저 앞으로 가져온 다음에 띄워야 팝오버가 바랜 모습으로 그려지지 않는다.
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .maxY)
        popover.contentViewController?.view.window?.makeKey()

        self.popover = popover
        installPopoverMonitors()
    }

    func closePopover() {
        removePopoverMonitors()
        popover?.performClose(nil)
        popover = nil
    }

    /// 팝오버 밖을 클릭하면 닫는다. (`.transient`만으로는 다른 앱을 눌러도 남는 경우가 있다)
    private func installPopoverMonitors() {
        removePopoverMonitors()
        let events: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]

        if let global = NSEvent.addGlobalMonitorForEvents(matching: events, handler: { [weak self] _ in
            self?.closePopover()
        }) {
            popoverMonitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: events, handler: { [weak self] event in
            self?.closePopoverIfClickedOutside(event.window)
            return event
        }) {
            popoverMonitors.append(local)
        }
    }

    private func closePopoverIfClickedOutside(_ window: NSWindow?) {
        guard let popover, popover.isShown else { return }
        if window === statusItem?.button?.window { return }
        if window === popover.contentViewController?.view.window { return }
        closePopover()
    }

    private func removePopoverMonitors() {
        for monitor in popoverMonitors {
            NSEvent.removeMonitor(monitor)
        }
        popoverMonitors.removeAll()
    }

    func popoverDidClose(_ notification: Notification) {
        removePopoverMonitors()
        popover = nil
    }
}

// MARK: - 팝오버 내용

/// 메뉴 막대 아이콘을 누르면 뜨는 창. 한도와 기본 동작을 함께 보여준다.
struct MenuBarPanel: View {
    @ObservedObject private var usage = UsageViewModel.shared
    @EnvironmentObject private var ble: BLEManager

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                MoonLayerLogo(size: 26)
                Text("MoonLayer")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                Spacer()
                StatusPill()
            }
            .padding(.horizontal, 6)

            Divider()

            UsageContentView(model: usage)
                .padding(.horizontal, 6)

            Divider()

            VStack(alignment: .leading, spacing: 2) {
                MenuPanelButton(title: "MoonLayer 열기", systemImage: "macwindow") {
                    MenuBarController.shared.closePopover()
                    MainWindowController.shared.show()
                }
                MenuPanelButton(title: "종료", systemImage: "power") {
                    NSApp.terminate(nil)
                }
            }
        }
        .padding(12)
        .frame(width: 310)
    }
}

private struct MenuPanelButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .frame(width: 18)
                Text(title)
                Spacer()
            }
            .font(.system(size: 13))
            .contentShape(Rectangle())
            .padding(.vertical, 7)
            .padding(.horizontal, 8)
        }
        .buttonStyle(.plain)
        .background(
            isHovering ? Color.gray.opacity(0.16) : Color.clear,
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .onHover { isHovering = $0 }
    }
}
