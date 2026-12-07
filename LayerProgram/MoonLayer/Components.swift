//
//  Components.swift
//  MoonLayer
//
//  앱 전반에서 쓰는 공용 디자인 요소
//

import SwiftUI
import AppKit

/// 무채색 위주의 팔레트. 색은 연결 상태 같은 의미가 있는 곳에만 쓴다.
enum Theme {
    private static func dynamic(light: CGFloat, dark: CGFloat) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(white: isDark ? dark : light, alpha: 1)
        })
    }

    static let sidebar = dynamic(light: 0.86, dark: 0.15)
    static let content = dynamic(light: 0.965, dark: 0.105)
    static let cardFill = dynamic(light: 1.0, dark: 0.165)

    /// 강조가 필요한 곳(눌린 키, 주요 버튼)에 쓰는 진한 중립색
    static let accent = dynamic(light: 0.11, dark: 0.95)
    /// `accent` 위에 올리는 글자·아이콘 색
    static let onAccent = dynamic(light: 1.0, dark: 0.08)
}

extension View {
    func card(padding: CGFloat = 20, radius: CGFloat = 20) -> some View {
        self
            .padding(padding)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Theme.cardFill))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Color.primary.opacity(0.06), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.03), radius: 6, y: 1)
    }
}

// MARK: - 로고

/// 앱 아이콘과 같은 모양: 위쪽 3×2 키 + 아래쪽 3칸이 이어진 긴 키
struct MoonLayerLogo: View {
    var size: CGFloat = 34

    var body: some View {
        let pad = size * 0.16
        let gap = size * 0.036
        let inner = size - pad * 2
        let keyWidth = (inner - gap * 2) / 3
        let radius = size * 0.07
        let key = Color(red: 0.07, green: 0.07, blue: 0.08)

        return VStack(spacing: gap) {
            ForEach(0..<2, id: \.self) { _ in
                HStack(spacing: gap) {
                    ForEach(0..<3, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .fill(key)
                            .frame(width: keyWidth, height: keyWidth)
                    }
                }
            }
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(key)
                .frame(width: inner, height: keyWidth)
        }
        .frame(width: size, height: size)
        .background(
            RoundedRectangle(cornerRadius: size * 0.2245, style: .continuous)
                .fill(Color(white: 0.957))
        )
        .shadow(color: .black.opacity(0.14), radius: size * 0.06, y: size * 0.02)
    }
}

// MARK: - 심볼 / 아바타

/// 배경 없이 검정(다크 모드에선 흰색) 선 심볼만 보여준다.
struct SymbolIcon: View {
    let name: String
    var size: CGFloat = 20

    var body: some View {
        Image(systemName: name)
            .font(.system(size: size * 0.8, weight: .regular))
            .foregroundStyle(Color.primary)
            .frame(width: size, height: size)
    }
}

struct AvatarView: View {
    let image: NSImage?
    var size: CGFloat = 28

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Color.gray.opacity(0.4)
                    Image(systemName: "person.fill")
                        .font(.system(size: size * 0.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

// MARK: - 연결 상태

struct StatusPill: View {
    @EnvironmentObject private var ble: BLEManager

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(ble.connectionState.rawValue)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.primary.opacity(0.75))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Color.primary.opacity(0.06), in: Capsule())
    }

    private var color: Color {
        switch ble.connectionState {
        case .scanning: return .orange
        case .connected: return .green
        case .disconnected: return .red
        }
    }
}

// MARK: - 페이지 틀

struct Page<Content: View>: View {
    let title: String
    let subtitle: String
    let scrolls: Bool
    let content: Content

    init(_ title: String, subtitle: String, scrolls: Bool = true, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.scrolls = scrolls
        self.content = content()
    }

    var body: some View {
        if scrolls {
            ScrollView { inner }
        } else {
            inner
        }
    }

    private var inner: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                    Text(subtitle)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                StatusPill()
            }
            content
        }
        .padding(.horizontal, 34)
        .padding(.top, 38)
        .padding(.bottom, 30)
        .frame(maxWidth: .infinity, maxHeight: scrolls ? nil : .infinity, alignment: .topLeading)
    }
}

// MARK: - 키패드 입력 반짝임

/// 키패드에서 키가 눌리면 그 위치를 0.2초 동안 `pulse`에 넣어준다.
/// 같은 키를 연달아 눌러도 매번 반응한다.
struct KeypadPulse: ViewModifier {
    @EnvironmentObject private var ble: BLEManager
    @Binding var pulse: Int?
    var onPress: (Int) -> Void
    @State private var token = UUID()

    func body(content: Content) -> some View {
        content.onChange(of: ble.lastKeyEvent) { event in
            guard let event else { return }
            let position = ble.position(for: event.rawNumber)
            pulse = position
            onPress(position)
            let current = UUID()
            token = current
            Task {
                try? await Task.sleep(nanoseconds: 200_000_000)
                if token == current { pulse = nil }
            }
        }
    }
}

extension View {
    func keypadPulse(_ pulse: Binding<Int?>, onPress: @escaping (Int) -> Void = { _ in }) -> some View {
        modifier(KeypadPulse(pulse: pulse, onPress: onPress))
    }
}

// MARK: - 버튼 스타일

struct PillButtonStyle: ButtonStyle {
    var prominent = false
    var destructive = false
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        let foreground: Color = prominent ? Theme.onAccent : (destructive ? .red : .primary)
        let fill: Color = prominent ? Theme.accent : (destructive ? Color.red.opacity(0.10) : Color.primary.opacity(0.07))
        return configuration.label
            .font(.system(size: compact ? 11.5 : 13, weight: .semibold))
            .foregroundStyle(foreground)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, compact ? 10 : 14)
            .padding(.vertical, compact ? 5 : 8)
            .background(Capsule().fill(fill))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

// MARK: - 설정 행

struct ToggleRow: View {
    let symbol: String
    let title: String
    let detail: String
    @Binding var isOn: Bool

    var body: some View {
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
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
        }
        .padding(.vertical, 6)
    }
}

/// 제목과 분할 선택 컨트롤을 한 줄에 놓는다.
struct SegmentedRow<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [(value: Value, title: String)]

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 13, weight: .medium))
            Spacer()
            Picker("", selection: $selection) {
                ForEach(options.indices, id: \.self) { index in
                    Text(options[index].title).tag(options[index].value)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
        }
        .padding(.vertical, 5)
    }
}

/// 제목, 슬라이더, 현재 값을 한 줄에 놓는다.
struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 1
    var unit: String = "pt"

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
            Spacer()
            Slider(value: $value, in: range, step: step)
                .frame(width: 200)
            Text(value.formatted(.number.precision(.fractionLength(0...2))) + unit)
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 58, alignment: .trailing)
        }
        .padding(.vertical, 5)
    }
}
