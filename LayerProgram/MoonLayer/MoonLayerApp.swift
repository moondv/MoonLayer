import SwiftUI

@main
struct MoonLayerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    // 메인 창은 AppKit(MainWindowController)이 관리한다. 그래야 창을 닫아도 앱이 살아 있고,
    // 메뉴 막대나 Dock에서 다시 열 수 있다. SwiftUI 씬은 자리만 차지한다.
    var body: some Scene {
        Settings {
            EmptyView()
        }
        .commands {
            CommandGroup(replacing: .appSettings) {}
        }
    }
}

/// 앱 전체에서 공유하는 상태. 창이 없어도 키패드 연결과 단축키는 계속 동작한다.
final class AppModel {
    static let shared = AppModel()

    let ble = BLEManager()
    let bindings = KeyBindingStore()
    let profile = ProfileStore()

    private init() {
        bindings.attach(to: ble)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        AppSettings.registerDefaults()
        _ = AppModel.shared
        AppVisibility.applyDock()
        MenuBarController.shared.applySettings()

        let defaults = UserDefaults.standard
        // 메뉴 막대도 Dock도 없으면 창이라도 열어야 앱을 다시 쓸 수 있다.
        let hasNoEntryPoint = !defaults.bool(forKey: MenuBarKey.showIcon) && !defaults.bool(forKey: MenuBarKey.showDock)
        if defaults.bool(forKey: MenuBarKey.openWindowAtLaunch) || hasNoEntryPoint {
            MainWindowController.shared.show()
        }
    }

    /// 백그라운드 실행이 켜져 있으면 창을 다 닫아도 종료하지 않는다.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !UserDefaults.standard.bool(forKey: MenuBarKey.runInBackground)
    }

    /// Dock 아이콘을 누르거나 앱을 다시 실행하면 창을 연다.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MainWindowController.shared.show()
        return true
    }
}

/// 메인 창. 닫아도 내용을 들고 있다가 다시 보여준다.
final class MainWindowController: NSObject {
    static let shared = MainWindowController()
    static let identifier = NSUserInterfaceItemIdentifier("MoonLayerMain")

    private var window: NSWindow?

    private override init() {
        super.init()
    }

    /// 지금 메인 창이 사용자 앞에 있는지. 이때는 편집 중이라고 보고 키패드 동작을 막는다.
    var isFrontmost: Bool {
        NSApp.isActive && NSApp.keyWindow?.identifier == Self.identifier
    }

    func show() {
        if window == nil {
            window = makeWindow()
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let model = AppModel.shared
        let root = ContentView()
            .environmentObject(model.ble)
            .environmentObject(model.bindings)
            .environmentObject(model.profile)
            .tint(Theme.accent)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1080, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.identifier = Self.identifier
        window.contentMinSize = NSSize(width: 960, height: 700)
        window.contentView = NSHostingView(rootView: root)
        if !window.setFrameUsingName("MoonLayerMain") {
            window.center()
        }
        window.setFrameAutosaveName("MoonLayerMain")
        return window
    }
}
