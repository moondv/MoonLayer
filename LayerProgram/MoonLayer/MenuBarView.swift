//
//  MenuBarView.swift
//  MoonLayer
//
//  메뉴 막대 표시, Dock 표시, 백그라운드 실행을 설정하는 화면
//

import SwiftUI

struct MenuBarView: View {
    @AppStorage(MenuBarKey.showIcon) private var showIcon = true
    @AppStorage(MenuBarKey.showDock) private var showDock = true
    @AppStorage(MenuBarKey.runInBackground) private var runInBackground = true
    @AppStorage(MenuBarKey.openWindowAtLaunch) private var openWindowAtLaunch = true

    @AppStorage(MenuBarKey.style) private var style: MenuBarStyle = .iconOnly
    @AppStorage(MenuBarKey.bucket) private var bucket: MenuBarUsageBucket = .fiveHour
    @AppStorage(MenuBarKey.spacing) private var spacing = 4.0

    @AppStorage(MenuBarKey.iconKind) private var iconKind: MenuBarIconKind = .logo
    @AppStorage(MenuBarKey.logoSize) private var logoSize = 16.0

    @AppStorage(MenuBarKey.format) private var format: MenuBarUsageFormat = .percent
    @AppStorage(MenuBarKey.shape) private var shape: MenuBarGaugeShape = .capsule
    @AppStorage(MenuBarKey.tint) private var tint: MenuBarGaugeTint = .monochrome
    @AppStorage(MenuBarKey.gaugeWidth) private var gaugeWidth = 30.0
    @AppStorage(MenuBarKey.barThickness) private var barThickness = 5.0
    @AppStorage(MenuBarKey.ringDiameter) private var ringDiameter = 13.0
    @AppStorage(MenuBarKey.ringLine) private var ringLine = 2.5
    @AppStorage(MenuBarKey.textSize) private var textSize = 12.0

    @AppStorage(MenuBarKey.characterTint) private var characterTint: MenuBarCharacterTint = .original
    @AppStorage(MenuBarKey.characterPixel) private var characterPixel = 2.0
    @AppStorage(MenuBarKey.characterReacts) private var characterReacts = true
    @AppStorage(MenuBarKey.characterAnimates) private var characterAnimates = true

    @ObservedObject private var usage = UsageViewModel.shared
    @State private var launchAtLogin = LoginItem.isEnabled

    var body: some View {
        Page("메뉴 막대", subtitle: "메뉴 막대 아이콘과 한도 표시, 백그라운드 실행을 설정해요") {
            VStack(spacing: 20) {
                previewCard
                menuBarCard
                if showIcon {
                    switch style {
                    case .character:
                        characterCard
                    case .iconOnly:
                        iconCard
                    case .iconAndUsage, .usageOnly:
                        iconCard
                        usageCard
                    }
                }
                behaviorCard
            }
        }
        .onChange(of: showDock) { isOn in
            AppVisibility.applyDock()
            MainWindowController.shared.show()
            if !isOn && !showIcon { showIcon = true }
        }
        .onChange(of: showIcon) { isOn in
            if !isOn && !showDock {
                showDock = true
            }
        }
        .onAppear {
            launchAtLogin = LoginItem.isEnabled
            usage.loadIfNeeded()
        }
    }

    // MARK: 미리보기

    private var config: MenuBarRenderer.Config {
        MenuBarRenderer.Config(
            style: style, bucket: bucket, spacing: CGFloat(spacing),
            iconKind: iconKind, logoSize: CGFloat(logoSize),
            format: format, shape: shape, tint: tint,
            gaugeWidth: CGFloat(gaugeWidth), barThickness: CGFloat(barThickness),
            ringDiameter: CGFloat(ringDiameter), ringLine: CGFloat(ringLine), textSize: CGFloat(textSize),
            characterTint: characterTint, characterPixel: CGFloat(characterPixel),
            characterReacts: characterReacts, characterAnimates: characterAnimates
        )
    }

    private var previewCard: some View {
        let config = config
        let real = usage.utilization(for: bucket)
        let sample = real ?? 42
        let usesUsage = style != .iconOnly
        let image = showIcon ? MenuBarRenderer.image(config: config, utilization: usesUsage ? sample : nil) : nil

        return VStack(alignment: .leading, spacing: 14) {
            Text("미리보기")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)

            HStack {
                Spacer()
                HStack(spacing: 0) {
                    if let image {
                        Image(nsImage: image)
                            .renderingMode(image.isTemplate ? .template : .original)
                            .foregroundStyle(Color.primary)
                    } else {
                        Text("메뉴 막대에 표시 안 함")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    if showIcon, style.showsReadout, format.showsPercent {
                        Text(" \(Int(sample))%")
                            .font(.system(size: CGFloat(textSize), weight: .medium).monospacedDigit())
                            .foregroundStyle(tint == .utilization ? Color(nsColor: MenuBarRenderer.usageColor(sample)) : Color.primary)
                    }
                }
                .padding(.horizontal, 18)
                .frame(height: 40)
                .background(Color.primary.opacity(0.07), in: Capsule())
                Spacer()
            }

            if usesUsage, real == nil, config.needsUsage {
                Text("아직 한도를 못 읽어서 예시 값(42%)으로 보여드려요. 한도를 읽으면 실제 값으로 바뀌어요.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 20, radius: 24)
    }

    // MARK: 표시 방식

    private var menuBarCard: some View {
        VStack(spacing: 4) {
            ToggleRow(
                symbol: "menubar.rectangle",
                title: "메뉴 막대에 아이콘 표시",
                detail: "아이콘을 누르면 한도, 창 열기, 종료 메뉴가 나와요",
                isOn: $showIcon
            )
            if showIcon {
                Divider().padding(.vertical, 4)
                SegmentedRow(
                    title: "표시 방식",
                    selection: $style,
                    options: MenuBarStyle.allCases.map { (value: $0, title: $0.title) }
                )
                Divider().padding(.vertical, 4)
                SliderRow(title: "요소 사이 간격", value: $spacing, range: 0...12, step: 0.5)
            }
        }
        .card(padding: 16)
    }

    private var iconCard: some View {
        VStack(spacing: 4) {
            SegmentedRow(
                title: "아이콘 모양",
                selection: $iconKind,
                options: MenuBarIconKind.allCases.map { (value: $0, title: $0.title) }
            )
            Divider().padding(.vertical, 4)
            SliderRow(title: "아이콘 크기", value: $logoSize, range: 10...20, step: 0.5)
        }
        .card(padding: 16)
    }

    private var usageCard: some View {
        VStack(spacing: 4) {
            SegmentedRow(
                title: "표시할 한도",
                selection: $bucket,
                options: MenuBarUsageBucket.allCases.map { (value: $0, title: $0.title) }
            )
            Divider().padding(.vertical, 4)
            SegmentedRow(
                title: "형식",
                selection: $format,
                options: MenuBarUsageFormat.allCases.map { (value: $0, title: $0.title) }
            )
            if format.showsPercent {
                Divider().padding(.vertical, 4)
                SliderRow(title: "숫자 크기", value: $textSize, range: 9...16, step: 0.5)
            }
            if format.showsGauge {
                Divider().padding(.vertical, 4)
                SegmentedRow(
                    title: "게이지 모양",
                    selection: $shape,
                    options: MenuBarGaugeShape.allCases.map { (value: $0, title: $0.title) }
                )
                Divider().padding(.vertical, 4)
                if shape.isRing {
                    SliderRow(title: "원 지름", value: $ringDiameter, range: 8...17, step: 0.5)
                    Divider().padding(.vertical, 4)
                    SliderRow(title: "원 선 굵기", value: $ringLine, range: 1...6, step: 0.25)
                } else {
                    SliderRow(title: "게이지 길이", value: $gaugeWidth, range: 14...70, step: 1)
                    if shape.hasThickness {
                        Divider().padding(.vertical, 4)
                        SliderRow(title: "게이지 두께", value: $barThickness, range: 2...14, step: 0.5)
                    }
                }
            }
            Divider().padding(.vertical, 4)
            SegmentedRow(
                title: "색",
                selection: $tint,
                options: MenuBarGaugeTint.allCases.map { (value: $0, title: $0.title) }
            )
        }
        .card(padding: 16)
    }

    private var characterCard: some View {
        VStack(spacing: 4) {
            SliderRow(title: "캐릭터 크기", value: $characterPixel, range: 0.8...2.6, step: 0.05, unit: "배")
            Divider().padding(.vertical, 4)
            SegmentedRow(
                title: "색",
                selection: $characterTint,
                options: MenuBarCharacterTint.allCases.map { (value: $0, title: $0.title) }
            )
            Divider().padding(.vertical, 4)
            ToggleRow(
                symbol: "face.smiling",
                title: "한도에 따라 표정 바꾸기",
                detail: "여유로우면 그냥 서 있고, 높아지면 땀을 흘리고, 위험하면 칼을 뽑아요",
                isOn: $characterReacts
            )
            Divider().padding(.vertical, 4)
            ToggleRow(
                symbol: "eye",
                title: "눈 깜빡이기",
                detail: "4초쯤에 한 번 눈을 감았다 떠요",
                isOn: $characterAnimates
            )
            if characterReacts || characterTint == .utilization {
                Divider().padding(.vertical, 4)
                SegmentedRow(
                    title: "반응할 한도",
                    selection: $bucket,
                    options: MenuBarUsageBucket.allCases.map { (value: $0, title: $0.title) }
                )
            }
        }
        .card(padding: 16)
    }

    // MARK: 앱 동작

    private var behaviorCard: some View {
        VStack(spacing: 0) {
            ToggleRow(
                symbol: "dock.rectangle",
                title: "Dock에 아이콘 표시",
                detail: "끄면 메뉴 막대에서만 앱을 열 수 있어요",
                isOn: $showDock
            )
            Divider().padding(.vertical, 4)
            ToggleRow(
                symbol: "moon.zzz",
                title: "백그라운드에서 계속 실행",
                detail: "창을 닫아도 앱이 꺼지지 않아 키패드 단축키가 계속 동작해요",
                isOn: $runInBackground
            )
            Divider().padding(.vertical, 4)
            ToggleRow(
                symbol: "power",
                title: "로그인할 때 자동 실행",
                detail: "Mac을 켜면 MoonLayer도 함께 시작돼요",
                isOn: Binding(
                    get: { launchAtLogin },
                    set: { newValue in
                        if LoginItem.setEnabled(newValue) {
                            launchAtLogin = newValue
                        } else {
                            launchAtLogin = LoginItem.isEnabled
                        }
                    }
                )
            )
            Divider().padding(.vertical, 4)
            ToggleRow(
                symbol: "macwindow",
                title: "실행할 때 창 열기",
                detail: "끄면 메뉴 막대에서만 조용히 시작해요",
                isOn: $openWindowAtLaunch
            )
        }
        .card(padding: 16)
    }
}
