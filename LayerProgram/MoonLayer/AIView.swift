//
//  AIView.swift
//  MoonLayer
//
//  키에 클로드(AI) 기능이나 간단한 매크로를 연결하는 화면
//

import SwiftUI
import UniformTypeIdentifiers

struct AIView: View {
    @EnvironmentObject private var bindings: KeyBindingStore
    @State private var mode: Mode = .ai
    @State private var selected = 1
    @State private var pulse: Int?

    enum Mode: Hashable {
        case ai
        case macro
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        Page("AI 기능 연결", subtitle: subtitle, scrolls: false) {
            VStack(alignment: .leading, spacing: 18) {
                Picker("", selection: $mode) {
                    Text("AI 기능").tag(Mode.ai)
                    Text("매크로").tag(Mode.macro)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 220)

                HStack(alignment: .top, spacing: 20) {
                    keyPicker
                        .frame(width: 300)
                    if mode == .ai {
                        actionList
                    } else {
                        MacroEditorView(position: selected)
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .keypadPulse($pulse) { selected = $0 }
    }

    private var subtitle: String {
        switch mode {
        case .ai: return "키를 고른 뒤, 그 키에 연결할 클로드 기능을 선택하세요"
        case .macro: return "키를 고른 뒤, 텍스트 입력이나 웹페이지 열기 같은 간단한 작업을 연결하세요"
        }
    }

    // MARK: 키 선택

    private var keyPicker: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("키 선택")
                .font(.system(size: 14, weight: .semibold))

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(1...16, id: \.self) { position in
                    keyCell(position)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Text("키 \(selected)")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)

                if let action = bindings.action(for: selected) {
                    HStack(spacing: 10) {
                        SymbolIcon(name: action.systemImage, size: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(action.title)
                                .font(.system(size: 13.5, weight: .semibold))
                                .lineLimit(1)
                            Text(action.kindLabel)
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                    Button("연결 해제") {
                        bindings.set(nil, for: selected)
                    }
                    .buttonStyle(PillButtonStyle(destructive: true))
                } else {
                    Text("아직 연결된 동작이 없어요")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)

            Text("키패드의 버튼을 눌러 바로 선택할 수도 있어요. 이 화면에서는 눌러도 동작이 실행되지 않아요.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .card(padding: 18)
    }

    private func keyCell(_ position: Int) -> some View {
        let isSelected = selected == position
        let isPulsing = pulse == position
        let action = bindings.action(for: position)

        return Button {
            selected = position
        } label: {
            VStack(spacing: 3) {
                Text("\(position)")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                Image(systemName: action?.systemImage ?? "plus")
                    .font(.system(size: 10, weight: .semibold))
                    .opacity(action == nil ? 0.25 : 0.8)
            }
            .foregroundStyle(isPulsing ? Theme.onAccent : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(isPulsing ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(isSelected ? Color.primary.opacity(0.10) : Color.primary.opacity(0.05)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(Color.primary.opacity(0.55), lineWidth: isSelected ? 1.5 : 0)
            )
            .animation(.easeOut(duration: 0.15), value: isPulsing)
        }
        .buttonStyle(.plain)
    }

    // MARK: 기능 목록

    private var actionList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(DeckAction.Category.allCases) { category in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(category.title)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                        ForEach(category.actions) { action in
                            actionRow(action)
                        }
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .card(padding: 14)
    }

    private func actionRow(_ action: DeckAction) -> some View {
        let isCurrent = bindings.action(for: selected) == .deck(action)

        return Button {
            bindings.set(.deck(action), for: selected)
        } label: {
            HStack(spacing: 12) {
                SymbolIcon(name: action.systemImage, size: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(action.title)
                        .font(.system(size: 13.5, weight: .semibold))
                    Text(action.subtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                if isCurrent {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Theme.accent)
                        .font(.system(size: 17))
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isCurrent ? Color.primary.opacity(0.07) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 매크로 편집

/// 텍스트 입력 / 웹페이지 열기 / 앱 열기 중 하나를 골라 선택한 키에 연결한다.
struct MacroEditorView: View {
    @EnvironmentObject private var bindings: KeyBindingStore
    let position: Int

    enum Kind: Hashable {
        case text
        case url
        case app
    }

    @State private var kind: Kind = .text
    @State private var text = ""
    @State private var pressReturn = false
    @State private var url = ""
    @State private var appPath = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("키 \(position)에 연결할 매크로")
                .font(.system(size: 15, weight: .semibold))

            Picker("", selection: $kind) {
                Text("텍스트 입력").tag(Kind.text)
                Text("웹페이지 열기").tag(Kind.url)
                Text("앱 열기").tag(Kind.app)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            switch kind {
            case .text: textForm
            case .url: urlForm
            case .app: appForm
            }

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                Button("이 키에 연결") { save() }
                    .buttonStyle(PillButtonStyle(prominent: true))
                    .disabled(!isValid)
                    .opacity(isValid ? 1 : 0.4)
                if hasMacro {
                    Button("연결 해제") { bindings.set(nil, for: position) }
                        .buttonStyle(PillButtonStyle(destructive: true))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card(padding: 20)
        .onAppear(perform: load)
        .onChange(of: position) { _ in load() }
    }

    // MARK: 입력 폼

    private var textForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("키를 누르면 지금 커서가 있는 곳에 이 글자를 그대로 입력해요. 한글도 돼요.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            TextEditor(text: $text)
                .font(.system(size: 13))
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(height: 130)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Toggle("입력한 뒤 Return 키도 누르기", isOn: $pressReturn)
                .toggleStyle(.switch)
                .font(.system(size: 13))
            Text("텍스트 입력은 손쉬운 사용 권한이 필요해요.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var urlForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("키를 누르면 기본 브라우저로 이 주소를 열어요.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            TextField("예: https://claude.ai", text: $url)
                .textFieldStyle(.roundedBorder)
        }
    }

    private var appForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("키를 누르면 선택한 앱을 열어요.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                if appPath.isEmpty {
                    Text("선택된 앱 없음")
                        .foregroundStyle(.secondary)
                } else {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: appPath))
                        .resizable()
                        .frame(width: 28, height: 28)
                    Text(URL(fileURLWithPath: appPath).deletingPathExtension().lastPathComponent)
                        .font(.system(size: 13.5, weight: .semibold))
                }
                Spacer()
                Button("앱 선택…") { pickApp() }
                    .buttonStyle(PillButtonStyle())
            }
            .font(.system(size: 13))
            .padding(10)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    // MARK: 동작

    private var isValid: Bool {
        switch kind {
        case .text: return !text.isEmpty
        case .url: return !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .app: return !appPath.isEmpty
        }
    }

    private var hasMacro: Bool {
        if case .macro? = bindings.action(for: position) { return true }
        return false
    }

    private func save() {
        let macro: MacroAction
        switch kind {
        case .text: macro = .typeText(text, pressReturn: pressReturn)
        case .url: macro = .openURL(url.trimmingCharacters(in: .whitespacesAndNewlines))
        case .app: macro = .openApp(path: appPath)
        }
        bindings.set(.macro(macro), for: position)
    }

    /// 선택한 키에 이미 매크로가 있으면 그 값을 폼에 채운다.
    private func load() {
        text = ""
        pressReturn = false
        url = ""
        appPath = ""
        guard case .macro(let macro)? = bindings.action(for: position) else { return }
        switch macro {
        case .typeText(let value, let enter):
            kind = .text
            text = value
            pressReturn = enter
        case .openURL(let value):
            kind = .url
            url = value
        case .openApp(let path):
            kind = .app
            appPath = path
        }
    }

    private func pickApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.message = "키에 연결할 앱을 선택하세요"
        panel.prompt = "선택"
        if panel.runModal() == .OK, let selected = panel.url {
            appPath = selected.path
        }
    }
}
