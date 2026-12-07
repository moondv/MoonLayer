//
//  ShortcutsView.swift
//  MoonLayer
//
//  키패드 키마다 보낼 키보드 단축키를 지정하는 화면
//

import SwiftUI
import Combine

struct ShortcutsView: View {
    @EnvironmentObject private var bindings: KeyBindingStore
    @State private var pulse: Int?

    var body: some View {
        Page("단축키 지정", subtitle: "키패드 버튼을 누르면 보낼 키보드 단축키를 키마다 등록하세요") {
            VStack(spacing: 18) {
                AccessibilityBanner()

                VStack(spacing: 0) {
                    ForEach(1...16, id: \.self) { position in
                        row(position)
                        if position < 16 {
                            Divider().padding(.horizontal, 12)
                        }
                    }
                }
                .card(padding: 6)

                Text("키패드의 버튼을 눌러도 해당 줄이 표시돼요. 이 화면에서는 눌러도 동작이 실행되지 않아요.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .keypadPulse($pulse)
    }

    private func currentShortcut(_ position: Int) -> ShortcutKey? {
        if case .shortcut(let shortcut)? = bindings.action(for: position) {
            return shortcut
        }
        return nil
    }

    private func subtitle(_ position: Int) -> String {
        switch bindings.action(for: position) {
        case .shortcut?: return "키보드 단축키를 전송해요"
        case .deck(let deck)?: return "AI 기능 · \(deck.title) (단축키를 등록하면 대체돼요)"
        case .macro(let macro)?: return "매크로 · \(macro.title) (단축키를 등록하면 대체돼요)"
        case .link(let link)?: return "연결 · \(link.title) (단축키를 등록하면 대체돼요)"
        case nil: return "지정된 동작 없음"
        }
    }

    private func row(_ position: Int) -> some View {
        let isPulsing = pulse == position

        return HStack(spacing: 14) {
            Text("\(position)")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(isPulsing ? Theme.onAccent : Color.primary)
                .frame(width: 36, height: 36)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isPulsing ? Theme.accent : Color.primary.opacity(0.07))
                )

            VStack(alignment: .leading, spacing: 2) {
                Text("키 \(position)")
                    .font(.system(size: 14, weight: .semibold))
                Text(subtitle(position))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            ShortcutRecorderButton(shortcut: currentShortcut(position)) { newShortcut in
                bindings.set(newShortcut.map { KeyAction.shortcut($0) }, for: position)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isPulsing ? Color.primary.opacity(0.05) : Color.clear)
        )
        .animation(.easeOut(duration: 0.15), value: isPulsing)
    }
}

/// 단축키 전송에 필요한 손쉬운 사용 권한이 없을 때만 보이는 안내
struct AccessibilityBanner: View {
    @State private var trusted = ActionRunner.isAccessibilityTrusted

    var body: some View {
        Group {
            if !trusted {
                HStack(spacing: 14) {
                    SymbolIcon(name: "hand.raised", size: 26)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("손쉬운 사용 권한이 필요해요")
                            .font(.system(size: 14, weight: .semibold))
                        Text("시스템 설정 > 개인정보 보호 및 보안 > 손쉬운 사용에서 MoonLayer를 켜 주세요. 이미 켰는데도 이 안내가 계속 보이면 목록에서 MoonLayer를 −로 지운 뒤 다시 추가하고 앱을 다시 실행해 주세요.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("권한 허용") {
                        ActionRunner.requestAccessibility()
                        AccessibilityBanner.openSystemSettings()
                    }
                    .buttonStyle(PillButtonStyle(prominent: true))
                }
                .card(padding: 14)
            }
        }
        .onAppear { trusted = ActionRunner.isAccessibilityTrusted }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
            trusted = ActionRunner.isAccessibilityTrusted
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            trusted = ActionRunner.isAccessibilityTrusted
        }
    }

    static func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
