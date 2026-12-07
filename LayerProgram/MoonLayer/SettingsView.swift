//
//  SettingsView.swift
//  MoonLayer
//
//  사용자 이름 / 프로필 사진과 앱 동작 설정
//

import SwiftUI
import Combine
import AppKit
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var profile: ProfileStore
    @EnvironmentObject private var bindings: KeyBindingStore
    @AppStorage(ActionRunner.preferWebChatKey) private var preferWebChat = false
    @State private var trusted = ActionRunner.isAccessibilityTrusted
    @State private var confirmingReset = false

    var body: some View {
        Page("설정", subtitle: "프로필과 앱 동작을 바꿔요") {
            VStack(spacing: 20) {
                profileCard
                behaviorCard
                dangerCard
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

    // MARK: 프로필

    private var profileCard: some View {
        HStack(spacing: 24) {
            AvatarView(image: profile.avatar, size: 96)
                .overlay(Circle().stroke(Color.primary.opacity(0.1), lineWidth: 1))

            VStack(alignment: .leading, spacing: 12) {
                Text("이름")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
                TextField("User", text: $profile.name)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 280)

                HStack(spacing: 8) {
                    Button("사진 변경") { pickAvatar() }
                        .buttonStyle(PillButtonStyle(prominent: true))
                    if profile.avatar != nil {
                        Button("사진 삭제") { profile.removeAvatar() }
                            .buttonStyle(PillButtonStyle(destructive: true))
                    }
                }
            }
            Spacer()
        }
        .card(padding: 22, radius: 24)
    }

    private func pickAvatar() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = "프로필 사진으로 쓸 이미지를 선택하세요"
        panel.prompt = "선택"
        if panel.runModal() == .OK, let url = panel.url {
            profile.setAvatar(from: url)
        }
    }

    // MARK: 동작

    private var behaviorCard: some View {
        VStack(spacing: 0) {
            toggleRow(
                symbol: "bolt",
                title: "키 입력 실행",
                detail: "끄면 키패드를 눌러도 단축키·AI 기능이 실행되지 않아요",
                isOn: $bindings.runsActions
            )
            Divider().padding(.vertical, 4)
            toggleRow(
                symbol: "safari",
                title: "클로드를 항상 웹에서 열기",
                detail: "끄면 클로드 데스크톱 앱이 있을 때 앱에서 열어요",
                isOn: $preferWebChat
            )
            Divider().padding(.vertical, 4)
            accessibilityRow
        }
        .card(padding: 16)
    }

    private func toggleRow(symbol: String, title: String, detail: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 14) {
            SymbolIcon(name: symbol, size: 26)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
        }
        .padding(.vertical, 6)
    }

    private var accessibilityRow: some View {
        HStack(spacing: 14) {
            SymbolIcon(name: "hand.raised", size: 26)
            VStack(alignment: .leading, spacing: 3) {
                Text("손쉬운 사용 권한")
                    .font(.system(size: 14, weight: .semibold))
                HStack(spacing: 6) {
                    Circle()
                        .fill(trusted ? Color.green : Color.orange)
                        .frame(width: 7, height: 7)
                    Text(trusted ? "허용됨 — 단축키를 보낼 수 있어요" : "허용 필요 — 단축키 전송에 필요해요")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if !trusted {
                Button("권한 허용") {
                    ActionRunner.requestAccessibility()
                    AccessibilityBanner.openSystemSettings()
                }
                .buttonStyle(PillButtonStyle(prominent: true))
            }
        }
        .padding(.vertical, 6)
    }

    // MARK: 초기화

    private var dangerCard: some View {
        HStack(spacing: 14) {
            SymbolIcon(name: "arrow.counterclockwise", size: 26)
            VStack(alignment: .leading, spacing: 3) {
                Text("연결 초기화")
                    .font(.system(size: 14, weight: .semibold))
                Text("모든 키의 단축키·AI 기능 연결을 지워요 (키캡 매칭은 그대로예요)")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("초기화") { confirmingReset = true }
                .buttonStyle(PillButtonStyle(destructive: true))
        }
        .card(padding: 16)
        .confirmationDialog("모든 키의 연결을 지울까요?", isPresented: $confirmingReset) {
            Button("모두 지우기", role: .destructive) { bindings.resetAll() }
            Button("취소", role: .cancel) {}
        }
    }
}
