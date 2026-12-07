import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case test
    case shortcuts
    case links
    case ai
    case keycap
    case devices
    case menuBar
    case settings

    var id: String { rawValue }

    /// 사이드바에 나열되는 탭 (설정은 하단 사용자 영역에서 연다)
    static var sidebarTabs: [AppTab] { [.test, .shortcuts, .links, .ai, .keycap, .devices, .menuBar] }

    var title: String {
        switch self {
        case .test: return "적용 테스트"
        case .shortcuts: return "단축키 지정"
        case .links: return "단축키 연결"
        case .ai: return "AI 기능 연결"
        case .keycap: return "키캡 매칭"
        case .devices: return "기기 관리"
        case .menuBar: return "메뉴 막대"
        case .settings: return "설정"
        }
    }

    var symbol: String {
        switch self {
        case .test: return "hand.tap"
        case .shortcuts: return "command"
        case .links: return "link"
        case .ai: return "star"
        case .keycap: return "keyboard"
        case .devices: return "antenna.radiowaves.left.and.right"
        case .menuBar: return "menubar.rectangle"
        case .settings: return "gearshape"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var ble: BLEManager
    @EnvironmentObject private var bindings: KeyBindingStore
    @State private var selection: AppTab = .test

    var body: some View {
        HStack(spacing: 0) {
            SidebarView(selection: $selection)

            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: 1)
                .ignoresSafeArea()

            detail
                .ignoresSafeArea(.container, edges: .top)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.content, ignoresSafeAreaEdges: .all)
        }
        .frame(minWidth: 960, minHeight: 700)
        .onAppear {
            bindings.activeTab = selection
        }
        .onChange(of: selection) { tab in
            bindings.activeTab = tab
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch selection {
        case .test: TestView()
        case .shortcuts: ShortcutsView()
        case .links: LinksView()
        case .ai: AIView()
        case .keycap: KeycapMatchView()
        case .devices: DevicesView()
        case .menuBar: MenuBarView()
        case .settings: SettingsView()
        }
    }
}
