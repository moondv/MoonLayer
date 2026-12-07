//
//  KeyBindings.swift
//  MoonLayer
//
//  키패드 위치(1~16)별로 연결된 단축키 / AI 기능을 저장하고 실행한다.
//

import AppKit
import Combine
import Carbon.HIToolbox

/// 키패드 버튼을 누르면 전송할 키보드 단축키
struct ShortcutKey: Codable, Equatable {
    var keyCode: UInt16
    var modifiers: UInt
    var display: String

    var cgFlags: CGEventFlags {
        let flags = NSEvent.ModifierFlags(rawValue: modifiers)
        var result: CGEventFlags = []
        if flags.contains(.command) { result.insert(.maskCommand) }
        if flags.contains(.option) { result.insert(.maskAlternate) }
        if flags.contains(.control) { result.insert(.maskControl) }
        if flags.contains(.shift) { result.insert(.maskShift) }
        return result
    }

    static func from(event: NSEvent) -> ShortcutKey {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let relevant = flags.intersection([.command, .option, .control, .shift])
        return ShortcutKey(
            keyCode: event.keyCode,
            modifiers: relevant.rawValue,
            display: modifierSymbols(relevant) + keyName(for: event)
        )
    }

    private static func modifierSymbols(_ flags: NSEvent.ModifierFlags) -> String {
        var text = ""
        if flags.contains(.control) { text += "⌃" }
        if flags.contains(.option) { text += "⌥" }
        if flags.contains(.shift) { text += "⇧" }
        if flags.contains(.command) { text += "⌘" }
        return text
    }

    private static func keyName(for event: NSEvent) -> String {
        let special: [Int: String] = [
            kVK_Return: "↩", kVK_Tab: "⇥", kVK_Space: "Space", kVK_Delete: "⌫",
            kVK_ForwardDelete: "⌦", kVK_Escape: "⎋", kVK_LeftArrow: "←",
            kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
            kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
            kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5",
            kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10",
            kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13", kVK_F14: "F14",
            kVK_F15: "F15", kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18",
            kVK_F19: "F19", kVK_F20: "F20",
        ]
        if let name = special[Int(event.keyCode)] { return name }
        if let chars = event.charactersIgnoringModifiers, !chars.isEmpty {
            return chars.uppercased()
        }
        return "키(\(event.keyCode))"
    }
}

/// 텍스트 입력, 웹페이지 열기 같은 간단한 매크로
enum MacroAction: Codable, Equatable {
    case typeText(String, pressReturn: Bool)
    case openURL(String)
    case openApp(path: String)

    var title: String {
        switch self {
        case .typeText(let text, _):
            let oneLine = text.replacingOccurrences(of: "\n", with: " ")
            return "입력 · " + (oneLine.count > 18 ? String(oneLine.prefix(18)) + "…" : oneLine)
        case .openURL(let url):
            let cleaned = url
                .replacingOccurrences(of: "https://", with: "")
                .replacingOccurrences(of: "http://", with: "")
            return "열기 · " + (cleaned.count > 22 ? String(cleaned.prefix(22)) + "…" : cleaned)
        case .openApp(let path):
            return "앱 · " + URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
        }
    }

    var systemImage: String {
        switch self {
        case .typeText: return "text.cursor"
        case .openURL: return "safari"
        case .openApp: return "app"
        }
    }
}

/// 방해금지 모드처럼 단축어 앱의 도움이 필요한 기능이 쓰는 단축어 이름
enum FocusShortcut {
    static let onName = "MoonLayer 방해금지 켜기"
    static let offName = "MoonLayer 방해금지 끄기"
}

/// 시스템을 직접 조작하는 기능
enum SystemAction: String, Codable, CaseIterable, Identifiable {
    case focusOn
    case focusOff
    case mirroringToggle
    case displaySettings
    case sleepDisplay
    case lockScreen
    case screenSaver
    case muteToggle
    case volumeUp
    case volumeDown
    case screenshot

    var id: String { rawValue }

    enum Group: String, CaseIterable, Identifiable {
        case focus
        case display
        case sound
        case capture

        var id: String { rawValue }

        var title: String {
            switch self {
            case .focus: return "방해금지"
            case .display: return "화면"
            case .sound: return "소리"
            case .capture: return "캡처"
            }
        }

        var actions: [SystemAction] {
            SystemAction.allCases.filter { $0.group == self }
        }
    }

    var group: Group {
        switch self {
        case .focusOn, .focusOff: return .focus
        case .mirroringToggle, .displaySettings, .sleepDisplay, .lockScreen, .screenSaver: return .display
        case .muteToggle, .volumeUp, .volumeDown: return .sound
        case .screenshot: return .capture
        }
    }

    var title: String {
        switch self {
        case .focusOn: return "방해금지 켜기"
        case .focusOff: return "방해금지 끄기"
        case .mirroringToggle: return "화면 미러링 켜기/끄기"
        case .displaySettings: return "디스플레이 설정 열기"
        case .sleepDisplay: return "화면 끄기"
        case .lockScreen: return "화면 잠금"
        case .screenSaver: return "화면 보호기 시작"
        case .muteToggle: return "음소거 켜기/끄기"
        case .volumeUp: return "볼륨 올리기"
        case .volumeDown: return "볼륨 내리기"
        case .screenshot: return "화면 캡처"
        }
    }

    var subtitle: String {
        switch self {
        case .focusOn: return "단축어 앱에 만든 ‘\(FocusShortcut.onName)’ 실행"
        case .focusOff: return "단축어 앱에 만든 ‘\(FocusShortcut.offName)’ 실행"
        case .mirroringToggle: return "연결된 외부 디스플레이에 화면을 똑같이 보여주거나 되돌려요"
        case .displaySettings: return "시스템 설정의 디스플레이 화면 열기 (AirPlay 미러링 등)"
        case .sleepDisplay: return "화면만 바로 꺼요"
        case .lockScreen: return "⌃⌘Q 로 화면을 잠가요 (손쉬운 사용 권한 필요)"
        case .screenSaver: return "화면 보호기를 바로 시작해요"
        case .muteToggle: return "소리를 껐다 켜요"
        case .volumeUp: return "볼륨을 한 칸 올려요"
        case .volumeDown: return "볼륨을 한 칸 내려요"
        case .screenshot: return "⇧⌘4 로 영역 캡처를 시작해요 (손쉬운 사용 권한 필요)"
        }
    }

    var systemImage: String {
        switch self {
        case .focusOn: return "moon"
        case .focusOff: return "bell"
        case .mirroringToggle: return "rectangle.on.rectangle"
        case .displaySettings: return "display"
        case .sleepDisplay: return "powersleep"
        case .lockScreen: return "lock"
        case .screenSaver: return "tv"
        case .muteToggle: return "speaker.slash"
        case .volumeUp: return "speaker.wave.3"
        case .volumeDown: return "speaker.wave.1"
        case .screenshot: return "camera.viewfinder"
        }
    }
}

/// 앱·웹페이지·파일 열기, 단축어 실행, 시스템 기능 같은 ‘연결’ 동작
enum LinkAction: Codable, Equatable {
    case openApp(path: String)
    case openURL(String)
    case openFile(path: String)
    case runShortcut(name: String)
    case system(SystemAction)

    var title: String {
        switch self {
        case .openApp(let path):
            return "앱 · " + URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
        case .openURL(let url):
            let cleaned = url
                .replacingOccurrences(of: "https://", with: "")
                .replacingOccurrences(of: "http://", with: "")
            return "웹 · " + (cleaned.count > 22 ? String(cleaned.prefix(22)) + "…" : cleaned)
        case .openFile(let path):
            return "열기 · " + URL(fileURLWithPath: path).lastPathComponent
        case .runShortcut(let name):
            return "단축어 · " + name
        case .system(let action):
            return action.title
        }
    }

    var systemImage: String {
        switch self {
        case .openApp: return "app"
        case .openURL: return "safari"
        case .openFile: return "folder"
        case .runShortcut: return "wand.and.stars"
        case .system(let action): return action.systemImage
        }
    }
}

/// 한 키에 연결되는 동작. 단축키, AI 기능, 매크로, 연결 중 하나.
enum KeyAction: Codable, Equatable {
    case shortcut(ShortcutKey)
    case deck(DeckAction)
    case macro(MacroAction)
    case link(LinkAction)

    var title: String {
        switch self {
        case .shortcut(let shortcut): return shortcut.display
        case .deck(let deck): return deck.title
        case .macro(let macro): return macro.title
        case .link(let link): return link.title
        }
    }

    var kindLabel: String {
        switch self {
        case .shortcut: return "단축키"
        case .deck: return "AI 기능"
        case .macro: return "매크로"
        case .link: return "연결"
        }
    }

    var systemImage: String {
        switch self {
        case .shortcut: return "command"
        case .deck(let deck): return deck.systemImage
        case .macro(let macro): return macro.systemImage
        case .link(let link): return link.systemImage
        }
    }
}

final class KeyBindingStore: ObservableObject {
    private static let bindingsKey = "KeyBindingStore.bindings"
    private static let runsActionsKey = "KeyBindingStore.runsActions"

    @Published private(set) var bindings: [Int: KeyAction] = [:] {
        didSet { save() }
    }

    /// 키를 눌렀을 때 실제로 동작을 실행할지 (전체 스위치)
    @Published var runsActions: Bool {
        didSet { UserDefaults.standard.set(runsActions, forKey: Self.runsActionsKey) }
    }

    /// 적용 테스트 화면에서 눌러도 실제로 실행할지
    @Published var testRunsActions = false

    /// 현재 보고 있는 탭. 편집 중인 화면에서는 눌러도 실행하지 않는다.
    var activeTab: AppTab = .test

    private var cancellable: AnyCancellable?

    init() {
        if UserDefaults.standard.object(forKey: Self.runsActionsKey) == nil {
            runsActions = true
        } else {
            runsActions = UserDefaults.standard.bool(forKey: Self.runsActionsKey)
        }
        if let data = UserDefaults.standard.data(forKey: Self.bindingsKey),
           let decoded = try? JSONDecoder().decode([Int: KeyAction].self, from: data) {
            bindings = decoded
        }
    }

    func action(for position: Int) -> KeyAction? {
        bindings[position]
    }

    func set(_ action: KeyAction?, for position: Int) {
        if let action {
            bindings[position] = action
        } else {
            bindings.removeValue(forKey: position)
        }
    }

    func resetAll() {
        bindings.removeAll()
    }

    /// BLE 키 입력을 받아 연결된 동작을 실행한다. 한 번만 연결하면 된다.
    func attach(to ble: BLEManager) {
        guard cancellable == nil else { return }
        cancellable = ble.$lastKeyEvent
            .compactMap { $0 }
            .sink { [weak self, weak ble] event in
                guard let self, let ble else { return }
                self.handle(position: ble.position(for: event.rawNumber))
            }
    }

    private var isSuppressed: Bool {
        guard MainWindowController.shared.isFrontmost else { return false }
        switch activeTab {
        case .shortcuts, .links, .ai, .keycap: return true
        case .test: return !testRunsActions
        case .devices, .menuBar, .settings: return false
        }
    }

    private func handle(position: Int) {
        guard runsActions, !isSuppressed, let action = bindings[position] else { return }
        ActionRunner.shared.perform(action)
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(bindings) else { return }
        UserDefaults.standard.set(data, forKey: Self.bindingsKey)
    }
}
