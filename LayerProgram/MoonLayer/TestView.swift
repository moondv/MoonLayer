//
//  TestView.swift
//  MoonLayer
//
//  키패드가 제대로 눌리는지, 각 키에 무엇이 연결돼 있는지 확인하는 화면
//

import SwiftUI

struct TestView: View {
    @EnvironmentObject private var ble: BLEManager
    @EnvironmentObject private var bindings: KeyBindingStore
    @State private var pulse: Int?
    @State private var lastPosition: Int?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 14), count: 4)

    var body: some View {
        Page("적용 테스트", subtitle: "키패드를 눌러 각 키에 무엇이 연결돼 있는지 확인해요") {
            VStack(spacing: 22) {
                heroCard

                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(1...16, id: \.self) { position in
                        keyTile(position)
                    }
                }

                runToggle
            }
        }
        .keypadPulse($pulse) { lastPosition = $0 }
        .onAppear {
            if let event = ble.lastKeyEvent {
                lastPosition = ble.position(for: event.rawNumber)
            }
        }
    }

    private var heroCard: some View {
        HStack(spacing: 22) {
            Text(lastPosition.map { "\($0)" } ?? "–")
                .font(.system(size: 54, weight: .bold, design: .rounded))
                .foregroundStyle(lastPosition == nil ? Color.secondary : Theme.onAccent)
                .frame(width: 112, height: 112)
                .background(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(lastPosition == nil ? AnyShapeStyle(Color.primary.opacity(0.08)) : AnyShapeStyle(Theme.accent))
                )
                .scaleEffect(pulse == nil ? 1 : 1.06)
                .animation(.easeOut(duration: 0.15), value: pulse)

            VStack(alignment: .leading, spacing: 8) {
                Text("마지막으로 눌린 키")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)

                if let lastPosition {
                    if let action = bindings.action(for: lastPosition) {
                        HStack(spacing: 8) {
                            Image(systemName: action.systemImage)
                                .foregroundStyle(Theme.accent)
                            Text(action.title)
                                .font(.system(size: 20, weight: .semibold, design: .rounded))
                        }
                        Text(action.kindLabel + "이(가) 연결돼 있어요")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("연결된 동작 없음")
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                        Text("단축키 지정 또는 AI 기능 연결에서 등록할 수 있어요")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("아직 눌린 키가 없어요")
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                    Text("키패드를 누르거나 아래 키를 클릭해 보세요")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .card(padding: 22, radius: 24)
    }

    private func keyTile(_ position: Int) -> some View {
        let action = bindings.action(for: position)
        let isPulsing = pulse == position

        return Button {
            simulate(position)
        } label: {
            VStack(spacing: 9) {
                Text("\(position)")
                    .font(.system(size: 27, weight: .bold, design: .rounded))
                HStack(spacing: 4) {
                    if let action {
                        Image(systemName: action.systemImage)
                            .font(.system(size: 10, weight: .semibold))
                        Text(action.title)
                            .lineLimit(1)
                    } else {
                        Text("미지정")
                    }
                }
                .font(.system(size: 11, weight: .medium))
                .opacity(action == nil ? 0.4 : 0.75)
            }
            .foregroundStyle(isPulsing ? Theme.onAccent : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 104)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(isPulsing ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Theme.cardFill))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.primary.opacity(isPulsing ? 0 : 0.07), lineWidth: 1)
            )
            .shadow(
                color: isPulsing ? Color.black.opacity(0.22) : Color.black.opacity(0.03),
                radius: isPulsing ? 14 : 6,
                y: 2
            )
            .scaleEffect(isPulsing ? 1.05 : 1)
            .animation(.easeOut(duration: 0.15), value: isPulsing)
        }
        .buttonStyle(.plain)
    }

    private var runToggle: some View {
        HStack(spacing: 14) {
            SymbolIcon(name: "play", size: 26)
            VStack(alignment: .leading, spacing: 3) {
                Text("눌렀을 때 실제로 실행하기")
                    .font(.system(size: 14, weight: .semibold))
                Text("끄면 확인만 하고, 켜면 연결된 단축키·AI 기능도 함께 실행돼요")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: $bindings.testRunsActions)
                .labelsHidden()
                .toggleStyle(.switch)
        }
        .card(padding: 16)
    }

    private func simulate(_ position: Int) {
        lastPosition = position
        pulse = position
        if bindings.testRunsActions, bindings.runsActions, let action = bindings.action(for: position) {
            ActionRunner.shared.perform(action)
        }
        Task {
            try? await Task.sleep(nanoseconds: 200_000_000)
            if pulse == position { pulse = nil }
        }
    }
}
