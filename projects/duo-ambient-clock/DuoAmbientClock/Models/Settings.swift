import SwiftUI

struct RGB: Codable, Equatable {
    var red: Double
    var green: Double
    var blue: Double

    var color: Color { Color(red: red, green: green, blue: blue) }

    init(_ red: Double, _ green: Double, _ blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    init?(_ color: Color) {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        guard UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return nil }
        self.init(Double(red), Double(green), Double(blue))
    }

    func mixed(with other: RGB, fraction: Double) -> RGB {
        RGB(red + (other.red - red) * fraction,
            green + (other.green - green) * fraction,
            blue + (other.blue - blue) * fraction)
    }
}

enum ClockStyle: String, CaseIterable, Codable {
    case rounded = "Rounded", monospaced = "Monospaced", serif = "Serif"

    var design: Font.Design {
        switch self {
        case .rounded: .rounded
        case .monospaced: .monospaced
        case .serif: .serif
        }
    }
}

enum ClockWeight: String, CaseIterable, Codable {
    case light = "Light", regular = "Regular", bold = "Bold"

    var fontWeight: Font.Weight {
        switch self {
        case .light: .light
        case .regular: .regular
        case .bold: .bold
        }
    }
}

enum ClockDatePosition: String, CaseIterable, Codable {
    case above = "Above"
    case below = "Below"
}

enum ClockLayout: String, CaseIterable, Codable {
    case full = "Full Clock"
    case split = "Split View"
}

enum CalendarSide: String, CaseIterable, Codable {
    case left = "Left"
    case right = "Right"
}

enum NeonPalette: String, CaseIterable, Codable {
    case arctic = "Arctic Blue", cyan = "Electric Cyan", violet = "Midnight Violet", custom = "Custom"
}

enum SecondMotion: String, Codable, CaseIterable {
    case hidden = "Hidden", tick = "Tick", sweep = "Sweep"
}

struct FaceAppearance: Codable {
    var analog = false
    var neon = false
    var palette = NeonPalette.arctic
    var glow = 0.45
    var customTop = RGB(0.36, 0.98, 1)
    var customBase = RGB(0.04, 0.25, 1)
    var motion = SecondMotion.tick
    var customHands = false
    var hour = RGB(1, 1, 1)
    var minute = RGB(0.55, 0.94, 1)
    var second = RGB(0.65, 0.25, 1)
    var matchLight = false
    var tintPlayer = true

    var colors: (top: RGB, base: RGB) {
        switch palette {
        case .arctic: (RGB(0.35, 0.98, 1), RGB(0.03, 0.30, 1))
        case .cyan: (RGB(0.52, 1, 0.94), RGB(0, 0.62, 0.94))
        case .violet: (RGB(0.73, 0.65, 1), RGB(0.39, 0.12, 1))
        case .custom: (customTop, customBase)
        }
    }

    func lighting(_ original: LightingSettings) -> LightingSettings {
        guard neon && matchLight else { return original }
        var result = original
        result.mode = .gradient
        result.primary = colors.top
        result.secondary = colors.base
        return result
    }
}

struct ClockSettings: Codable {
    private var savedAppearance: FaceAppearance?
    var appearance: FaceAppearance {
        get { savedAppearance ?? FaceAppearance() }
        set { savedAppearance = newValue }
    }

    private var preferredLayout: ClockLayout?
    private var preferredCalendarSide: CalendarSide?
    private var splitDateEnabled: Bool?

    var showsDateInSplitView: Bool {
        get { splitDateEnabled ?? showsDate }
        set { splitDateEnabled = newValue }
    }

    var layout: ClockLayout {
        get { preferredLayout ?? .full }
        set { preferredLayout = newValue }
    }

    var calendarSide: CalendarSide {
        get { preferredCalendarSide ?? .right }
        set { preferredCalendarSide = newValue }
    }

    var uses24Hour = false
    var showsSeconds = false
    var showsDate = true
    private var preferredDatePosition: ClockDatePosition?
    private var fullMonthNameEnabled: Bool?

    var datePosition: ClockDatePosition {
        get { preferredDatePosition ?? .below }
        set { preferredDatePosition = newValue }
    }

    var showsFullMonthName: Bool {
        get { fullMonthNameEnabled ?? false }
        set { fullMonthNameEnabled = newValue }
    }

    private var batteryIndicatorEnabled: Bool? = nil
    private var batteryPercentageEnabled: Bool? = nil

    // Older settings and presets lack these preferences.
    var showsBatteryIndicator: Bool {
        get { batteryIndicatorEnabled ?? false }
        set { batteryIndicatorEnabled = newValue }
    }

    var showsBatteryPercentage: Bool {
        get { batteryPercentageEnabled ?? false }
        set { batteryPercentageEnabled = newValue }
    }
    var color = RGB(1, 0.78, 0.44)
    var style = ClockStyle.rounded
    var weight = ClockWeight.light
    var size = 112.0
    var animatesDigits = false
    var shiftsPosition = true
}

enum LightingMode: String, CaseIterable, Codable {
    case solid = "Solid Color", cycle = "Color Cycle", breathing = "Breathing"
    case gradient = "Gradient", rainbow = "Rainbow", warm = "Warm Light"

    case alternatingFlash = "Alternating Flash"

    var isAnimated: Bool { self == .cycle || self == .breathing || self == .rainbow || self == .alternatingFlash }
}

enum GradientDirection: String, CaseIterable, Codable {
    case horizontal = "Horizontal", vertical = "Vertical", diagonal = "Diagonal"

    var points: (UnitPoint, UnitPoint) {
        switch self {
        case .horizontal: (.leading, .trailing)
        case .vertical: (.top, .bottom)
        case .diagonal: (.topLeading, .bottomTrailing)
        }
    }
}

struct LightingSettings: Codable {
    var mode = LightingMode.solid
    var primary = RGB(1, 0.34, 0.12)
    var secondary = RGB(0.32, 0.16, 1)
    var intensity = 0.65
    var speed = 0.65
    var smoothness = 1.0
    var direction = GradientDirection.diagonal
    private var staticLightSweepEnabled: Bool?

    var sweepsStaticLight: Bool {
        get { staticLightSweepEnabled ?? false }
        set { staticLightSweepEnabled = newValue }
    }
}

struct LightingPreset: Identifiable, Codable {
    var id = UUID()
    var name: String
    var lighting: LightingSettings
    var clock: ClockSettings? = nil
}

struct DisplaySettings: Codable {
    private var outerDimmingLevel: Double?
    private var innerDimmingLevel: Double?

    var outerContentBrightness: Double {
        get { outerDimmingLevel ?? 1 }
        set { outerDimmingLevel = newValue }
    }

    var innerContentBrightness: Double {
        get { innerDimmingLevel ?? 1 }
        set { innerDimmingLevel = newValue }
    }

    var showsPreview = true
    var keepAwake = true
    var stopWhenFlat = false
    var adjustsScreenBrightness = false
    var screenBrightness = 0.65
}

struct Settings: Codable {
    var clock = ClockSettings()
    var lighting = LightingSettings()
    var display = DisplaySettings()
    var presets: [LightingPreset] = []
}

@MainActor @Observable
final class SettingsStore {
    private static let key = "duoAmbientClock.settings.v1"

    var value: Settings {
        didSet {
            if let data = try? JSONEncoder().encode(value) {
                UserDefaults.standard.set(data, forKey: Self.key)
            }
        }
    }

    init() {
        value = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(Settings.self, from: $0) } ?? Settings()
    }
}
