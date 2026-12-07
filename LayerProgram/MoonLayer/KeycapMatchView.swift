//
//  KeycapMatchView.swift
//  MoonLayer
//
//  실제 키패드가 보내는 번호와 화면의 위치(1~16)가 다를 때, 위치를 고르고
//  실제 버튼을 눌러서 매칭을 학습시키는 화면.
//

import SwiftUI

struct KeycapMatchView: View {
    @EnvironmentObject private var ble: BLEManager
    @State private var listening: Int?
    @State private var guided = false
    @State private var justMatched: Int?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 14), count: 4)

    var body: some View {
        Page("키캡 매칭", subtitle: "화면의 번호와 실제 키패드 버튼의 위치를 서로 맞춰요") {
            VStack(spacing: 22) {
                instructionCard

                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(1...16, id: \.self) { position in
                        cell(position)
                    }
                }
            }
        }
        .onChange(of: ble.lastKeyEvent) { event in
            guard let event, let position = listening else { return }
            ble.mapKey(event.rawNumber, toPosition: position)
            flash(position)
            if guided, position < 16 {
                listening = position + 1
            } else {
                listening = nil
                guided = false
            }
        }
    }

    private var instructionCard: some View {
        HStack(spacing: 16) {
            SymbolIcon(name: "keyboard", size: 40)

            VStack(alignment: .leading, spacing: 5) {
                Text(headline)
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(spacing: 8) {
                if listening == nil {
                    Button("순서대로 매칭 시작") {
                        guided = true
                        listening = 1
                    }
                    .buttonStyle(PillButtonStyle(prominent: true))
                } else {
                    Button("매칭 취소") {
                        listening = nil
                        guided = false
                    }
                    .buttonStyle(PillButtonStyle())
                }
                Button("전체 초기화") {
                    ble.resetMapping()
                    listening = nil
                    guided = false
                }
                .buttonStyle(PillButtonStyle(destructive: true))
            }
        }
        .card(padding: 20, radius: 24)
    }

    private var headline: String {
        if let listening {
            return "키패드에서 \(listening)번 자리의 버튼을 눌러주세요"
        }
        return "번호를 고른 뒤, 그 자리의 실제 버튼을 눌러요"
    }

    private var detail: String {
        if guided {
            return "누를 때마다 다음 번호로 넘어가요. 1번부터 16번까지 차례대로 눌러주세요."
        }
        if listening != nil {
            return "고른 번호에 매칭할 버튼을 키패드에서 한 번 누르면 끝나요."
        }
        return "아래 번호 중 하나를 클릭하거나, ‘순서대로 매칭 시작’을 눌러 한 번에 맞출 수 있어요."
    }

    private func cell(_ position: Int) -> some View {
        let isListening = listening == position
        let matched = justMatched == position
        let mappedNumber = ble.mappedRawNumber(forPosition: position)

        return Button {
            guided = false
            listening = isListening ? nil : position
        } label: {
            VStack(spacing: 6) {
                Text("\(position)")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                Text(subtitle(isListening: isListening, mappedNumber: mappedNumber))
                    .font(.system(size: 11, weight: .medium))
                    .opacity(isListening ? 1 : 0.6)
            }
            .foregroundStyle(matched ? Theme.onAccent : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 92)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(fill(isListening: isListening, matched: matched))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(isListening ? Color.primary.opacity(0.6) : Color.primary.opacity(0.06), lineWidth: isListening ? 2 : 1)
            )
            .scaleEffect(matched ? 1.05 : 1)
            .animation(.easeOut(duration: 0.15), value: matched)
            .animation(.easeOut(duration: 0.15), value: isListening)
        }
        .buttonStyle(.plain)
    }

    private func subtitle(isListening: Bool, mappedNumber: Int?) -> String {
        if isListening { return "키를 눌러주세요" }
        if let mappedNumber { return "키패드 \(mappedNumber)번" }
        return "미설정"
    }

    private func fill(isListening: Bool, matched: Bool) -> AnyShapeStyle {
        if matched { return AnyShapeStyle(Theme.accent) }
        if isListening { return AnyShapeStyle(Color.primary.opacity(0.07)) }
        return AnyShapeStyle(Theme.cardFill)
    }

    private func flash(_ position: Int) {
        justMatched = position
        Task {
            try? await Task.sleep(nanoseconds: 450_000_000)
            if justMatched == position { justMatched = nil }
        }
    }
}
