//
//  LinksView.swift
//  MoonLayer
//
//  키에 앱·웹페이지·파일 열기, 단축어 실행, 방해금지·화면 미러링 같은 시스템 기능을 연결하는 화면
//

import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct LinksView: View {
    @EnvironmentObject private var bindings: KeyBindingStore
    @State private var selected = 1
    @State private var pulse: Int?
    @State private var kind: Kind = .app

    @State private var appPath = ""
    @State private var url = ""
    @State private var filePath = ""
    @State private var shortcutNames: [String] = []
    @State private var isLoadingShortcuts = false

    enum Kind: Hashable {
        case app
        case web
        case file
        case shortcut
        case system
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        Page(
            "단축키 연결",
            subtitle: "키를 누르면 앱이나 웹페이지를 열고, 방해금지·화면 미러링 같은 시스템 기능을 켜요",
            scrolls: false
        ) {
            VStack(alignment: .leading, spacing: 18) {
                Picker("", selection: $kind) {
                    Text("앱").tag(Kind.app)
                    Text("웹페이지").tag(Kind.web)
                    Text("파일·폴더").tag(Kind.file)
                    Text("단축어").tag(Kind.shortcut)
                    Text("시스템").tag(Kind.system)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 440)

                HStack(alignment: .top, spacing: 20) {
                    keyPicker
                        .frame(width: 300)
                    editor
                }
                .frame(maxHeight: .infinity)
            }
        }
        .keypadPulse($pulse) { selected = $0 }
        .onAppear {
            load()
            refreshShortcuts()
        }
        .onChange(of: selected) { _ in load() }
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

    // MARK: 편집 영역

    @ViewBuilder
    private var editor: some View {
        switch kind {
        case .app: appEditor
        case .web: webEditor
        case .file: fileEditor
        case .shortcut: shortcutEditor
        case .system: systemEditor
        }
    }

    private func editorShell<Content: View>(
        title: String,
        hint: String,
        canSave: Bool,
        onSave: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
            Text(hint)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            content()
            Spacer(minLength: 0)
            Button("키 \(selected)에 연결", action: onSave)
                .buttonStyle(PillButtonStyle(prominent: true))
                .disabled(!canSave)
                .opacity(canSave ? 1 : 0.4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card(padding: 20)
    }

    private var appEditor: some View {
        editorShell(
            title: "앱 열기",
            hint: "키를 누르면 선택한 앱을 열어요. 이미 켜져 있으면 앞으로 가져와요.",
            canSave: !appPath.isEmpty,
            onSave: { bindings.set(.link(.openApp(path: appPath)), for: selected) }
        ) {
            pathBox(path: appPath, placeholder: "선택된 앱 없음", buttonTitle: "앱 선택…") {
                pick(types: [.application], directories: false, start: "/Applications", message: "키에 연결할 앱을 선택하세요") { appPath = $0 }
            }
        }
    }

    private var webEditor: some View {
        editorShell(
            title: "웹페이지 열기",
            hint: "키를 누르면 기본 브라우저로 이 주소를 열어요.",
            canSave: !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            onSave: { bindings.set(.link(.openURL(url.trimmingCharacters(in: .whitespacesAndNewlines))), for: selected) }
        ) {
            TextField("예: https://claude.ai", text: $url)
                .textFieldStyle(.roundedBorder)
        }
    }

    private var fileEditor: some View {
        editorShell(
            title: "파일·폴더 열기",
            hint: "키를 누르면 파일은 기본 앱으로, 폴더는 Finder로 열어요.",
            canSave: !filePath.isEmpty,
            onSave: { bindings.set(.link(.openFile(path: filePath)), for: selected) }
        ) {
            pathBox(path: filePath, placeholder: "선택된 항목 없음", buttonTitle: "선택…") {
                pick(types: [], directories: true, start: NSHomeDirectory(), message: "키에 연결할 파일이나 폴더를 선택하세요") { filePath = $0 }
            }
        }
    }

    private func pathBox(path: String, placeholder: String, buttonTitle: String, choose: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            if path.isEmpty {
                Text(placeholder)
                    .foregroundStyle(.secondary)
            } else {
                Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                    .resizable()
                    .frame(width: 28, height: 28)
                Text(URL(fileURLWithPath: path).lastPathComponent)
                    .font(.system(size: 13.5, weight: .semibold))
                    .lineLimit(1)
            }
            Spacer()
            Button(buttonTitle, action: choose)
                .buttonStyle(PillButtonStyle())
        }
        .font(.system(size: 13))
        .padding(10)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func pick(types: [UTType], directories: Bool, start: String, message: String, onPick: (String) -> Void) {
        let panel = NSOpenPanel()
        if !types.isEmpty {
            panel.allowedContentTypes = types
        }
        panel.canChooseFiles = true
        panel.canChooseDirectories = directories
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: start)
        panel.message = message
        panel.prompt = "선택"
        if panel.runModal() == .OK, let picked = panel.url {
            onPick(picked.path)
        }
    }

    // MARK: 단축어

    private var shortcutEditor: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("단축어 실행")
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Button("새로고침") { refreshShortcuts() }
                    .buttonStyle(PillButtonStyle(compact: true))
                Button("단축어 앱 열기") { openShortcutsApp() }
                    .buttonStyle(PillButtonStyle(compact: true))
            }
            Text("단축어 앱에 만들어 둔 단축어를 골라 연결해요. 단축어로 할 수 있는 건 뭐든 키 하나로 실행돼요.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)

            ScrollView {
                VStack(spacing: 2) {
                    if shortcutNames.isEmpty {
                        Text(isLoadingShortcuts ? "불러오는 중…" : "단축어가 없어요. 단축어 앱에서 만들어 주세요.")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                    }
                    ForEach(shortcutNames, id: \.self) { name in
                        listRow(
                            symbol: "wand.and.stars",
                            title: name,
                            subtitle: nil,
                            isCurrent: bindings.action(for: selected) == .link(.runShortcut(name: name))
                        ) {
                            bindings.set(.link(.runShortcut(name: name)), for: selected)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card(padding: 20)
    }

    // MARK: 시스템

    private var systemEditor: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(SystemAction.Group.allCases) { group in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(group.title)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                        ForEach(group.actions) { action in
                            listRow(
                                symbol: action.systemImage,
                                title: action.title,
                                subtitle: action.subtitle,
                                isCurrent: bindings.action(for: selected) == .link(.system(action))
                            ) {
                                bindings.set(.link(.system(action)), for: selected)
                            }
                        }
                        if group == .focus {
                            focusSetup
                        }
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .card(padding: 14)
    }

    /// 방해금지 켜기·끄기가 쓰는 단축어가 준비됐는지 보여준다.
    private var focusSetup: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("방해금지는 macOS가 다른 앱에서 직접 켜고 끄는 걸 막아 놔서, 단축어 앱의 ‘집중 모드 설정’ 동작을 빌려 써요. 단축어 앱에서 아래 이름으로 단축어를 두 개 만들어 주세요. (‘집중 모드 설정’ 동작 하나만 넣고 켜기/끄기를 고르면 돼요)")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            ForEach([FocusShortcut.onName, FocusShortcut.offName], id: \.self) { name in
                HStack(spacing: 8) {
                    Image(systemName: shortcutNames.contains(name) ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(shortcutNames.contains(name) ? Color.green : Color.secondary)
                    Text(name)
                        .font(.system(size: 12.5, weight: .medium))
                        .textSelection(.enabled)
                    Spacer()
                    Button("이름 복사") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(name, forType: .string)
                    }
                    .buttonStyle(PillButtonStyle(compact: true))
                }
            }

            HStack(spacing: 6) {
                Button("단축어 앱 열기") { openShortcutsApp() }
                    .buttonStyle(PillButtonStyle(compact: true))
                Button("다시 확인") { refreshShortcuts() }
                    .buttonStyle(PillButtonStyle(compact: true))
            }
        }
        .padding(12)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func listRow(symbol: String, title: String, subtitle: String?, isCurrent: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                SymbolIcon(name: symbol, size: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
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

    // MARK: 동작

    /// 선택한 키에 이미 연결이 있으면 그 값을 폼에 채우고 탭도 맞춘다.
    private func load() {
        appPath = ""
        url = ""
        filePath = ""
        guard case .link(let link)? = bindings.action(for: selected) else { return }
        switch link {
        case .openApp(let path):
            kind = .app
            appPath = path
        case .openURL(let value):
            kind = .web
            url = value
        case .openFile(let path):
            kind = .file
            filePath = path
        case .runShortcut:
            kind = .shortcut
        case .system:
            kind = .system
        }
    }

    private func refreshShortcuts() {
        isLoadingShortcuts = true
        Task {
            let names = await Task.detached { ActionRunner.listShortcuts() }.value
            shortcutNames = names
            isLoadingShortcuts = false
        }
    }

    private func openShortcutsApp() {
        if let url = URL(string: "shortcuts://") {
            NSWorkspace.shared.open(url)
        }
    }
}
