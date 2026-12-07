//
//  MenuBarSettings.swift
//  MoonLayer
//
//  메뉴 막대 / Dock / 백그라운드 실행 설정 값
//

import AppKit
import ServiceManagement

enum MenuBarKey {
    static let showIcon = "menuBar.showIcon"
    static let showDock = "app.showDockIcon"
    static let runInBackground = "app.runInBackground"
    static let openWindowAtLaunch = "app.openWindowAtLaunch"

    static let style = "menuBar.style"
    static let bucket = "menuBar.bucket"
    static let spacing = "menuBar.spacing"

    static let iconKind = "menuBar.iconKind"
    static let logoSize = "menuBar.logoSize"

    static let format = "menuBar.format"
    static let shape = "menuBar.gaugeShape"
    static let tint = "menuBar.gaugeTint"
    static let gaugeWidth = "menuBar.gaugeWidth"
    static let barThickness = "menuBar.barThickness"
    static let ringDiameter = "menuBar.ringDiameter"
    static let ringLine = "menuBar.ringLine"
    static let textSize = "menuBar.textSize"

    static let characterTint = "menuBar.characterTint"
    static let characterPixel = "menuBar.characterPixel"
    static let characterReacts = "menuBar.characterReacts"
    static let characterAnimates = "menuBar.characterAnimates"
}

/// 메뉴 막대에 무엇을 띄울지
enum MenuBarStyle: String, CaseIterable, Identifiable {
    case iconOnly
    case iconAndUsage
    case usageOnly
    case character

    var id: String { rawValue }

    var title: String {
        switch self {
        case .iconOnly: return "아이콘"
        case .iconAndUsage: return "아이콘 + 한도"
        case .usageOnly: return "한도만"
        case .character: return "캐릭터"
        }
    }

    /// 한도를 숫자·게이지로 적는 스타일인지 (캐릭터는 표정으로 대신한다)
    var showsReadout: Bool { self == .iconAndUsage || self == .usageOnly }
}

/// 메뉴 막대에 놓을 아이콘 모양
enum MenuBarIconKind: String, CaseIterable, Identifiable {
    case logo
    case keyboard
    case star
    case moon

    var id: String { rawValue }

    var title: String {
        switch self {
        case .logo: return "MoonLayer"
        case .keyboard: return "키보드"
        case .star: return "별"
        case .moon: return "달"
        }
    }
}

/// 한도를 어떤 모양으로 보여줄지
enum MenuBarUsageFormat: String, CaseIterable, Identifiable {
    case percent
    case gauge
    case both

    var id: String { rawValue }

    var title: String {
        switch self {
        case .percent: return "숫자"
        case .gauge: return "게이지"
        case .both: return "숫자 + 게이지"
        }
    }

    var showsPercent: Bool { self != .gauge }
    var showsGauge: Bool { self != .percent }
}

enum MenuBarGaugeShape: String, CaseIterable, Identifiable {
    case capsule
    case bar
    case blocks
    case steps
    case ring
    case battery

    var id: String { rawValue }

    var title: String {
        switch self {
        case .capsule: return "알약"
        case .bar: return "막대"
        case .blocks: return "칸"
        case .steps: return "계단"
        case .ring: return "원형"
        case .battery: return "배터리"
        }
    }

    var isRing: Bool { self == .ring }
    /// 두께를 따로 조절할 수 있는 모양
    var hasThickness: Bool { self != .battery && self != .ring }
}

enum MenuBarGaugeTint: String, CaseIterable, Identifiable {
    case monochrome
    case utilization

    var id: String { rawValue }

    var title: String {
        switch self {
        case .monochrome: return "메뉴 막대 색"
        case .utilization: return "사용률 색"
        }
    }
}

/// 캐릭터 색
enum MenuBarCharacterTint: String, CaseIterable, Identifiable {
    case original
    case white
    case monochrome
    case utilization

    var id: String { rawValue }

    var title: String {
        switch self {
        case .original: return "주황"
        case .white: return "하양"
        case .monochrome: return "자동(메뉴 막대 색)"
        case .utilization: return "사용률 색"
        }
    }
}

/// 여러 한도 중 어느 것을 메뉴 막대에 띄울지
enum MenuBarUsageBucket: String, CaseIterable, Identifiable {
    case fiveHour
    case sevenDay
    case highest

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fiveHour: return "5시간 세션"
        case .sevenDay: return "주간 · 전체"
        case .highest: return "가장 높은 것"
        }
    }
}

enum AppSettings {
    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            MenuBarKey.showIcon: true,
            MenuBarKey.showDock: true,
            MenuBarKey.runInBackground: true,
            MenuBarKey.openWindowAtLaunch: true,

            MenuBarKey.style: MenuBarStyle.iconOnly.rawValue,
            MenuBarKey.bucket: MenuBarUsageBucket.fiveHour.rawValue,
            MenuBarKey.spacing: 4.0,

            MenuBarKey.iconKind: MenuBarIconKind.logo.rawValue,
            MenuBarKey.logoSize: 16.0,

            MenuBarKey.format: MenuBarUsageFormat.percent.rawValue,
            MenuBarKey.shape: MenuBarGaugeShape.capsule.rawValue,
            MenuBarKey.tint: MenuBarGaugeTint.monochrome.rawValue,
            MenuBarKey.gaugeWidth: 30.0,
            MenuBarKey.barThickness: 5.0,
            MenuBarKey.ringDiameter: 13.0,
            MenuBarKey.ringLine: 2.5,
            MenuBarKey.textSize: 12.0,

            MenuBarKey.characterTint: MenuBarCharacterTint.original.rawValue,
            MenuBarKey.characterPixel: 2.0,
            MenuBarKey.characterReacts: true,
            MenuBarKey.characterAnimates: true,
        ])
    }
}

enum AppVisibility {
    /// Dock 아이콘 표시 여부를 실제 앱에 반영한다. (숨기면 메뉴 막대 전용 앱이 된다)
    static func applyDock() {
        let show = UserDefaults.standard.bool(forKey: MenuBarKey.showDock)
        NSApp.setActivationPolicy(show ? .regular : .accessory)
    }
}

/// 로그인할 때 자동 실행
enum LoginItem {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    @discardableResult
    static func setEnabled(_ enabled: Bool) -> Bool {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return true
        } catch {
            return false
        }
    }
}
