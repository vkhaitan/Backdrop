import Foundation
import AppKit

public enum WallpaperScalingMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case fill
    case fit
    case stretch
    case center

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .fill: return "Fill Screen"
        case .fit: return "Fit to Screen"
        case .stretch: return "Stretch"
        case .center: return "Center"
        }
    }

    public var workspaceOptions: [NSWorkspace.DesktopImageOptionKey: Any] {
        switch self {
        case .fill:
            return [
                .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue,
                .allowClipping: true
            ]
        case .fit:
            return [
                .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue,
                .allowClipping: false
            ]
        case .stretch:
            return [
                .imageScaling: NSImageScaling.scaleAxesIndependently.rawValue,
                .allowClipping: true
            ]
        case .center:
            return [
                .imageScaling: NSImageScaling.scaleNone.rawValue,
                .allowClipping: false
            ]
        }
    }
}

public enum RotationMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case customInterval
    case daily

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .customInterval: return "Custom Interval"
        case .daily: return "Daily"
        }
    }
}

public struct AppearancePreset: Codable, Equatable, Sendable {
    public var tag: String
    public var colorHex: String?

    public init(tag: String = "", colorHex: String? = nil) {
        self.tag = tag
        self.colorHex = colorHex
    }
}

public struct HotkeyConfig: Codable, Equatable, Hashable, Sendable {
    public var keyCode: UInt32
    public var carbonModifiers: UInt32
    public var displayString: String

    public init(keyCode: UInt32 = 45, carbonModifiers: UInt32 = 6144, displayString: String = "⌃⌥N") {
        // Default: kVK_ANSI_N (45), controlKey (4096) + optionKey (2048) = 6144
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
        self.displayString = displayString
    }

    public static let presets: [HotkeyConfig] = [
        HotkeyConfig(keyCode: 45, carbonModifiers: 6144, displayString: "⌃⌥N"),
        HotkeyConfig(keyCode: 45, carbonModifiers: 4352, displayString: "⌃⌘N"),
        HotkeyConfig(keyCode: 45, carbonModifiers: 2304, displayString: "⌥⌘N"),
        HotkeyConfig(keyCode: 17, carbonModifiers: 6144, displayString: "⌃⌥T"),
        HotkeyConfig(keyCode: 13, carbonModifiers: 6144, displayString: "⌃⌥W")
    ]
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var scalingMode: WallpaperScalingMode
    public var rotationEnabled: Bool
    public var rotationMode: RotationMode
    public var customIntervalMinutes: Int
    public var dailyHour: Int
    public var dailyMinute: Int
    public var rotationTagSource: String? // nil = rotate across all saved tags
    public var shuffleRotation: Bool
    public var dayNightEnabled: Bool
    public var lightModePreset: AppearancePreset
    public var darkModePreset: AppearancePreset
    public var wallhavenAPIKey: String
    public var launchAtLogin: Bool
    public var hotkey: HotkeyConfig
    public var maxCachedWallpapers: Int
    public var lastRotationDate: Date?

    public init(
        scalingMode: WallpaperScalingMode = .fill,
        rotationEnabled: Bool = false,
        rotationMode: RotationMode = .customInterval,
        customIntervalMinutes: Int = 60,
        dailyHour: Int = 9,
        dailyMinute: Int = 0,
        rotationTagSource: String? = nil,
        shuffleRotation: Bool = true,
        dayNightEnabled: Bool = false,
        lightModePreset: AppearancePreset = AppearancePreset(tag: "nature bright", colorHex: nil),
        darkModePreset: AppearancePreset = AppearancePreset(tag: "dark minimal", colorHex: "000000"),
        wallhavenAPIKey: String = "",
        launchAtLogin: Bool = false,
        hotkey: HotkeyConfig = HotkeyConfig(),
        maxCachedWallpapers: Int = 50,
        lastRotationDate: Date? = nil
    ) {
        self.scalingMode = scalingMode
        self.rotationEnabled = rotationEnabled
        self.rotationMode = rotationMode
        self.customIntervalMinutes = customIntervalMinutes
        self.dailyHour = dailyHour
        self.dailyMinute = dailyMinute
        self.rotationTagSource = rotationTagSource
        self.shuffleRotation = shuffleRotation
        self.dayNightEnabled = dayNightEnabled
        self.lightModePreset = lightModePreset
        self.darkModePreset = darkModePreset
        self.wallhavenAPIKey = wallhavenAPIKey
        self.launchAtLogin = launchAtLogin
        self.hotkey = hotkey
        self.maxCachedWallpapers = maxCachedWallpapers
        self.lastRotationDate = lastRotationDate
    }

    public var effectiveIntervalSeconds: TimeInterval {
        switch rotationMode {
        case .daily:
            return 24 * 60 * 60
        case .customInterval:
            return TimeInterval(max(1, customIntervalMinutes) * 60)
        }
    }
}
