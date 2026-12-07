//
//  MenuBarRenderer.swift
//  MoonLayer
//
//  메뉴 막대에 들어갈 이미지(아이콘 / 캐릭터 / 게이지)와 글자를 만든다.
//

import AppKit

enum MenuBarRenderer {
    struct Config {
        var style: MenuBarStyle
        var bucket: MenuBarUsageBucket
        var spacing: CGFloat

        var iconKind: MenuBarIconKind
        var logoSize: CGFloat

        var format: MenuBarUsageFormat
        var shape: MenuBarGaugeShape
        var tint: MenuBarGaugeTint
        var gaugeWidth: CGFloat
        var barThickness: CGFloat
        var ringDiameter: CGFloat
        var ringLine: CGFloat
        var textSize: CGFloat

        var characterTint: MenuBarCharacterTint
        var characterPixel: CGFloat
        var characterReacts: Bool
        var characterAnimates: Bool

        /// 한도 값을 실제로 조회해야 하는 설정인지
        var needsUsage: Bool {
            switch style {
            case .iconOnly: return false
            case .iconAndUsage, .usageOnly: return true
            case .character: return characterReacts || characterTint == .utilization
            }
        }

        static func current() -> Config {
            let defaults = UserDefaults.standard
            func value<T: RawRepresentable>(_ key: String, _ fallback: T) -> T where T.RawValue == String {
                defaults.string(forKey: key).flatMap(T.init(rawValue:)) ?? fallback
            }
            func number(_ key: String, _ fallback: Double) -> CGFloat {
                CGFloat(defaults.object(forKey: key) == nil ? fallback : defaults.double(forKey: key))
            }
            return Config(
                style: value(MenuBarKey.style, .iconOnly),
                bucket: value(MenuBarKey.bucket, .fiveHour),
                spacing: number(MenuBarKey.spacing, 4),
                iconKind: value(MenuBarKey.iconKind, .logo),
                logoSize: number(MenuBarKey.logoSize, 16),
                format: value(MenuBarKey.format, .percent),
                shape: value(MenuBarKey.shape, .capsule),
                tint: value(MenuBarKey.tint, .monochrome),
                gaugeWidth: number(MenuBarKey.gaugeWidth, 30),
                barThickness: number(MenuBarKey.barThickness, 5),
                ringDiameter: number(MenuBarKey.ringDiameter, 13),
                ringLine: number(MenuBarKey.ringLine, 2.5),
                textSize: number(MenuBarKey.textSize, 12),
                characterTint: value(MenuBarKey.characterTint, .original),
                characterPixel: number(MenuBarKey.characterPixel, 2),
                characterReacts: defaults.bool(forKey: MenuBarKey.characterReacts),
                characterAnimates: defaults.bool(forKey: MenuBarKey.characterAnimates)
            )
        }
    }

    // MARK: 색

    static func usageColor(_ utilization: Double) -> NSColor {
        switch utilization {
        case ..<60: return .systemGreen
        case ..<85: return .systemOrange
        default: return .systemRed
        }
    }

    // MARK: 아이콘

    static func icon(kind: MenuBarIconKind, size: CGFloat) -> NSImage {
        switch kind {
        case .logo:
            return logo(side: size)
        case .keyboard, .star, .moon:
            let name: String
            switch kind {
            case .keyboard: name = "keyboard"
            case .star: name = "star.fill"
            default: name = "moon.fill"
            }
            let configuration = NSImage.SymbolConfiguration(pointSize: size * 0.95, weight: .medium)
            if let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                .withSymbolConfiguration(configuration) {
                symbol.isTemplate = true
                return symbol
            }
            return logo(side: size)
        }
    }

    /// 앱 아이콘과 같은 모양(3×2 키 + 이어진 긴 키). 템플릿이라 메뉴 막대 색에 맞춰진다.
    static func logo(side: CGFloat) -> NSImage {
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { _ in
            let gap = side * 0.081
            let key = (side - gap * 2) / 3
            let radius = side * 0.081
            NSColor.black.setFill()
            for row in 0..<2 {
                for column in 0..<3 {
                    let x = CGFloat(column) * (key + gap)
                    let y = side - CGFloat(row + 1) * key - CGFloat(row) * gap
                    NSBezierPath(
                        roundedRect: NSRect(x: x, y: y, width: key, height: key),
                        xRadius: radius, yRadius: radius
                    ).fill()
                }
            }
            NSBezierPath(
                roundedRect: NSRect(x: 0, y: 0, width: side, height: key),
                xRadius: radius, yRadius: radius
            ).fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    // MARK: 게이지

    static func gauge(utilization: Double, config: Config, template: Bool) -> NSImage {
        let fraction = CGFloat(min(max(utilization, 0), 100) / 100)
        let canvasHeight: CGFloat = 18
        let width = config.gaugeWidth
        let thickness = min(config.barThickness, canvasHeight - 2)
        let shape = config.shape
        let ringDiameter = min(config.ringDiameter, canvasHeight - 1)
        let ringLine = config.ringLine

        func trackColor() -> NSColor {
            template ? NSColor.black.withAlphaComponent(0.3) : NSColor.labelColor.withAlphaComponent(0.3)
        }
        func fillColor() -> NSColor {
            template ? NSColor.black : usageColor(utilization)
        }

        switch shape {
        case .capsule, .bar:
            let rounded = shape == .capsule
            return NSImage(size: NSSize(width: width, height: canvasHeight), flipped: false) { _ in
                let y = (canvasHeight - thickness) / 2
                let radius = rounded ? thickness / 2 : min(1, thickness / 2)
                trackColor().setFill()
                NSBezierPath(
                    roundedRect: NSRect(x: 0, y: y, width: width, height: thickness),
                    xRadius: radius, yRadius: radius
                ).fill()
                if fraction > 0 {
                    fillColor().setFill()
                    NSBezierPath(
                        roundedRect: NSRect(x: 0, y: y, width: width * fraction, height: thickness),
                        xRadius: radius, yRadius: radius
                    ).fill()
                }
                return true
            }.marked(template: template)

        case .blocks:
            let count = 5
            let gap: CGFloat = 1.5
            let blockWidth = max(1, (width - gap * CGFloat(count - 1)) / CGFloat(count))
            return NSImage(size: NSSize(width: width, height: canvasHeight), flipped: false) { _ in
                let y = (canvasHeight - thickness) / 2
                for index in 0..<count {
                    let x = CGFloat(index) * (blockWidth + gap)
                    trackColor().setFill()
                    NSBezierPath(
                        roundedRect: NSRect(x: x, y: y, width: blockWidth, height: thickness),
                        xRadius: 1, yRadius: 1
                    ).fill()
                    // 칸을 통째로 채우지 않고 실제 값만큼만 채워서 값을 부풀리지 않는다.
                    let portion = min(max(fraction * CGFloat(count) - CGFloat(index), 0), 1)
                    if portion > 0 {
                        fillColor().setFill()
                        NSBezierPath(
                            roundedRect: NSRect(x: x, y: y, width: blockWidth * portion, height: thickness),
                            xRadius: 1, yRadius: 1
                        ).fill()
                    }
                }
                return true
            }.marked(template: template)

        case .steps:
            let count = 5
            let gap: CGFloat = 1.5
            let barWidth = max(1, (width - gap * CGFloat(count - 1)) / CGFloat(count))
            let maxHeight = min(thickness * 2.2, canvasHeight - 2)
            return NSImage(size: NSSize(width: width, height: canvasHeight), flipped: false) { _ in
                let baseline = (canvasHeight - maxHeight) / 2
                for index in 0..<count {
                    let height = maxHeight * CGFloat(index + 1) / CGFloat(count)
                    let x = CGFloat(index) * (barWidth + gap)
                    trackColor().setFill()
                    NSBezierPath(
                        roundedRect: NSRect(x: x, y: baseline, width: barWidth, height: height),
                        xRadius: 1, yRadius: 1
                    ).fill()
                    let portion = min(max(fraction * CGFloat(count) - CGFloat(index), 0), 1)
                    if portion > 0 {
                        fillColor().setFill()
                        NSBezierPath(
                            roundedRect: NSRect(x: x, y: baseline, width: barWidth * portion, height: height),
                            xRadius: 1, yRadius: 1
                        ).fill()
                    }
                }
                return true
            }.marked(template: template)

        case .ring:
            return NSImage(size: NSSize(width: canvasHeight, height: canvasHeight), flipped: false) { _ in
                let center = NSPoint(x: canvasHeight / 2, y: canvasHeight / 2)
                let radius = max(1, (ringDiameter - ringLine) / 2)
                let circle = NSBezierPath()
                circle.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
                circle.lineWidth = ringLine
                trackColor().setStroke()
                circle.stroke()
                if fraction > 0 {
                    let arc = NSBezierPath()
                    arc.appendArc(
                        withCenter: center, radius: radius,
                        startAngle: 90, endAngle: 90 - 360 * fraction, clockwise: true
                    )
                    arc.lineWidth = ringLine
                    // 둥근 끝은 양쪽으로 선 굵기의 절반씩 더 길어 보이므로 평평하게 끝내 값 그대로 보이게 한다.
                    arc.lineCapStyle = .butt
                    fillColor().setStroke()
                    arc.stroke()
                }
                return true
            }.marked(template: template)

        case .battery:
            let bodyHeight = min(max(width * 0.42, 8), canvasHeight - 2)
            return NSImage(size: NSSize(width: width + 3, height: canvasHeight), flipped: false) { _ in
                let stroke = template ? NSColor.black.withAlphaComponent(0.55) : NSColor.labelColor.withAlphaComponent(0.55)
                let y = (canvasHeight - bodyHeight) / 2
                let body = NSBezierPath(
                    roundedRect: NSRect(x: 0.5, y: y, width: width - 1, height: bodyHeight),
                    xRadius: 2.5, yRadius: 2.5
                )
                body.lineWidth = 1
                stroke.setStroke()
                body.stroke()
                stroke.setFill()
                NSBezierPath(
                    roundedRect: NSRect(x: width, y: y + bodyHeight * 0.3, width: 2, height: bodyHeight * 0.4),
                    xRadius: 1, yRadius: 1
                ).fill()
                if fraction > 0 {
                    let inner = NSRect(x: 2, y: y + 1.5, width: (width - 4) * fraction, height: bodyHeight - 3)
                    fillColor().setFill()
                    NSBezierPath(roundedRect: inner, xRadius: 1.2, yRadius: 1.2).fill()
                }
                return true
            }.marked(template: template)
        }
    }

    // MARK: 합치기

    /// - Parameter showsAlt: 캐릭터의 두 번째 그림(눈 깜빡임)을 쓸 차례인지
    static func image(config: Config, utilization: Double?, showsAlt: Bool = false) -> NSImage? {
        var parts: [NSImage] = []

        switch config.style {
        case .character:
            parts.append(CharacterArt.image(
                utilization: utilization,
                tint: config.characterTint,
                pixel: config.characterPixel,
                reacts: config.characterReacts,
                showsAlt: showsAlt
            ))
        case .iconOnly, .iconAndUsage, .usageOnly:
            // 한도만 보기로 했어도 아직 값을 못 읽었으면 빈 자리가 되지 않게 아이콘을 띄운다.
            if config.style != .usageOnly || utilization == nil {
                parts.append(icon(kind: config.iconKind, size: config.logoSize))
            }
            if config.style.showsReadout, config.format.showsGauge, let utilization {
                parts.append(gauge(
                    utilization: utilization,
                    config: config,
                    template: config.tint == .monochrome
                ))
            }
        }
        guard !parts.isEmpty else { return nil }

        // 그릴 게 하나뿐이면 다시 합성하지 않는다. 한 번 더 그리면 크기가 바뀔 때 도트 사이에 틈이 생길 수 있다.
        if parts.count == 1 {
            return parts[0]
        }

        let isTemplate = parts.allSatisfy(\.isTemplate)
        let spacing = config.spacing
        let width = parts.reduce(0) { $0 + $1.size.width } + spacing * CGFloat(parts.count - 1)
        let height = parts.map(\.size.height).max() ?? 16
        let composed = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            var x: CGFloat = 0
            for part in parts {
                let rect = NSRect(x: x, y: (height - part.size.height) / 2, width: part.size.width, height: part.size.height)
                if part.isTemplate && !isTemplate {
                    part.tinted(with: .labelColor).draw(in: rect)
                } else {
                    part.draw(in: rect)
                }
                x += part.size.width + spacing
            }
            return true
        }
        composed.isTemplate = isTemplate
        return composed
    }

    static func title(config: Config, utilization: Double?) -> NSAttributedString {
        guard config.style.showsReadout, config.format.showsPercent else { return NSAttributedString() }
        let text = utilization.map { "\(Int($0))%" } ?? "—"
        let color: NSColor = config.tint == .utilization && utilization != nil
            ? usageColor(utilization ?? 0)
            : .labelColor
        return NSAttributedString(
            string: " " + text,
            attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: config.textSize, weight: .medium),
                .foregroundColor: color,
            ]
        )
    }
}

extension NSImage {
    fileprivate func marked(template: Bool) -> NSImage {
        isTemplate = template
        return self
    }

    /// 템플릿 이미지를 지정한 색으로 칠한 새 이미지를 만든다.
    func tinted(with color: NSColor) -> NSImage {
        let source = self
        let image = NSImage(size: size, flipped: false) { rect in
            source.draw(in: rect)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
        image.isTemplate = false
        return image
    }
}

// MARK: - Claude Code 캐릭터

/// 메뉴 막대에 세워 두는 Claude Code 캐릭터. (도구/ai deck 의 도트 그림을 그대로 가져옴)
/// 12칸 × 8줄 도트에 눈 두 개와 다리 네 개. 한도에 따라 땀방울·칼이 붙는다.
enum CharacterArt {
    enum Mood {
        case chill
        case worried
        case fired

        static func of(_ utilization: Double?) -> Mood {
            guard let utilization else { return .chill }
            switch utilization {
            case ..<60: return .chill
            case ..<85: return .worried
            default: return .fired
            }
        }

        var summary: String {
            switch self {
            case .chill: return "아직 여유로워요"
            case .worried: return "슬슬 아껴 쓸 때예요"
            case .fired: return "한도랑 싸우는 중이에요"
            }
        }
    }

    static let bodyColor = NSColor(srgbRed: 0.839, green: 0.557, blue: 0.435, alpha: 1)

    static func image(
        utilization: Double?,
        tint: MenuBarCharacterTint,
        pixel: CGFloat,
        reacts: Bool,
        showsAlt: Bool
    ) -> NSImage {
        let clamped = utilization.map { min(max($0, 0), 100) }
        // 사용률 색을 골랐어도 한도를 아직 못 읽었으면 칠할 색이 없으니 단색으로 그린다.
        let resolvedTint: MenuBarCharacterTint = tint == .utilization && clamped == nil ? .monochrome : tint
        let mood: Mood = reacts ? Mood.of(clamped) : .chill

        let rows = grid(alt: showsAlt)
        var cells: [(column: Int, row: Int, alpha: CGFloat)] = []
        for (rowIndex, line) in rows.enumerated() {
            for (columnIndex, symbol) in line.enumerated() {
                let alpha: CGFloat?
                switch symbol {
                case "#": alpha = 1
                case "s": alpha = mood == .worried ? 0.8 : nil
                case "w": alpha = mood == .fired ? 1 : nil
                default: alpha = nil
                }
                if let alpha {
                    cells.append((columnIndex, rowIndex, alpha))
                }
            }
        }

        let color: NSColor
        switch resolvedTint {
        case .monochrome: color = .black
        case .white: color = .white
        case .original: color = bodyColor
        case .utilization: color = MenuBarRenderer.usageColor(clamped ?? 0)
        }

        let minColumn = cells.map(\.column).min() ?? 0
        let maxColumn = cells.map(\.column).max() ?? 0
        let rowCount = rows.count
        let size = NSSize(
            width: CGFloat(maxColumn - minColumn + 1) * pixel,
            height: CGFloat(rowCount) * pixel
        )

        let image = NSImage(size: size, flipped: false) { _ in
            // 칸 경계를 화면 픽셀에 맞춰 도트 테두리가 흐려지지 않게 한다.
            let scale = abs(NSGraphicsContext.current?.cgContext.ctm.a ?? 2)
            func snap(_ value: CGFloat) -> CGFloat {
                scale > 0 ? (value * scale).rounded() / scale : value
            }
            // 칸마다 따로 칠하면 이웃한 칸의 가장자리가 안티앨리어싱으로 겹치지 않아 가는 틈이 보인다.
            // 같은 진하기의 칸을 하나의 도형으로 합쳐 한 번에 칠한다.
            var pathsByAlpha: [CGFloat: NSBezierPath] = [:]
            for cell in cells {
                let left = snap(CGFloat(cell.column - minColumn) * pixel)
                let right = snap(CGFloat(cell.column - minColumn + 1) * pixel)
                let bottom = snap(CGFloat(rowCount - 1 - cell.row) * pixel)
                let top = snap(CGFloat(rowCount - cell.row) * pixel)
                let path = pathsByAlpha[cell.alpha] ?? NSBezierPath()
                path.appendRect(NSRect(x: left, y: bottom, width: right - left, height: top - bottom))
                pathsByAlpha[cell.alpha] = path
            }
            for (alpha, path) in pathsByAlpha {
                color.withAlphaComponent(color.alphaComponent * alpha).setFill()
                path.windingRule = .nonZero
                path.fill()
            }
            return true
        }
        image.isTemplate = resolvedTint == .monochrome
        return image
    }

    /// 위에서 아래로 적은 8줄짜리 격자. 왼쪽 세 칸은 칼을 뽑았을 때만 쓴다.
    /// 두 번째 그림은 눈만 감아서, 깜빡일 때 몸이 들썩이지 않는다.
    private static func grid(alt: Bool) -> [String] {
        alt
            ? [
                "......########..",
                "......########s.",
                "...w############",
                "..w.############",
                ".w....########..",
                "w.....########..",
                "......#.#..#.#..",
                "......#.#..#.#..",
            ]
            : [
                "......########s.",
                "......#.####.#..",
                "...w############",
                "..w.############",
                ".w....########..",
                "w.....########..",
                "......#.#..#.#..",
                "......#.#..#.#..",
            ]
    }
}
