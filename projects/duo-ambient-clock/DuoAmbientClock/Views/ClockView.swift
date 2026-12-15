import SwiftUI
import UIKit

func displayOffset(at date: Date) -> CGSize {
    let shift = Int(date.timeIntervalSinceReferenceDate / 300)
    let shifts: [CGSize] = [.zero, CGSize(width: 4, height: -4),
                           CGSize(width: -4, height: -4), CGSize(width: -4, height: 4),
                           CGSize(width: 4, height: 4)]
    return shifts[((shift % shifts.count) + shifts.count) % shifts.count]
}

struct CalendarSlot: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

extension EnvironmentValues {
    @Entry var musicInCalendar = false
}

struct ClockView: View {
    @Environment(\.musicInCalendar) private var musicInCalendar
    let settings: ClockSettings
    var isActive = true
    var isPreview = false
    var book = false
    var notification: AlertSequence? = nil
    private var illuminated: Bool { notification?.colors.isEmpty == false }
    private var style: FaceAppearance { settings.appearance }
    private var neon: Bool { style.neon && !illuminated }
    private var clockTint: Color {
        if illuminated { return .white }
        return neon ? style.colors.top.color : settings.color.color
    }
    private var digits: LinearGradient {
        LinearGradient(colors: [clockTint, neon ? style.colors.base.color : clockTint],
                       startPoint: .top, endPoint: .bottom)
    }
    private var halo: Color {
        neon ? style.colors.top.color.opacity(style.glow) : .clear
    }
    private let preferences = CalendarPreferences.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if !style.analog && settings.showsSeconds && isActive {
                let epoch = Date(timeIntervalSinceReferenceDate: floor(Date.now.timeIntervalSinceReferenceDate))
                TimelineView(.periodic(from: epoch, by: 1)) { second in
                    face(at: second.date)
                }
            } else {
                TimelineView(.everyMinute) { minute in
                    face(at: minute.date)
                }
            }
        }
        .background {
            if let notification {
                ScreenGlow(sequence: notification, intensity: FlashController.shared.intensity * 0.44)
            }
        }
        .background(Color.black.ignoresSafeArea())
    }

    private func face(at date: Date) -> some View {
        let offset = settings.shiftsPosition ? displayOffset(at: date) : .zero
        return Group {
            if settings.layout == .split {
                GeometryReader { geometry in
                    let stacked = !isPreview && geometry.size.height > geometry.size.width
                    let gap: CGFloat = isPreview ? 6 : (book ? 48 : 28)
                    let layout = stacked ? AnyLayout(VStackLayout(spacing: gap)) : AnyLayout(HStackLayout(spacing: gap))
                    let width = stacked ? geometry.size.width : max(0, (geometry.size.width - gap) / 2)
                    let timeOnly = !settings.showsDateInSplitView
                    layout {
                        if settings.calendarSide == .left {
                            calendarPanel(at: date, width: width)
                        }
                        clockFace(at: date, showsDate: !timeOnly, emphasizesTime: timeOnly)
                            .frame(width: width)
                        if settings.calendarSide == .right {
                            calendarPanel(at: date, width: width)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(.horizontal, isPreview ? 4 : 18)
                .padding(.top, isPreview ? (settings.showsBatteryIndicator ? 20 : 5) : 42)
                .padding(.bottom, isPreview ? 5 : (musicInCalendar ? 36 : 60))
            } else {
                GeometryReader { proxy in
                    if !style.analog && !isPreview && proxy.size.height > proxy.size.width * 1.3 {
                        portraitClock(date, width: proxy.size.width, height: proxy.size.height)
                    } else {
                        clockFace(at: date, showsDate: settings.showsDate)
                    }
                }
                .padding(20)
            }
        }
        .foregroundStyle(clockTint)
        .offset(offset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topTrailing) {
            if settings.showsBatteryIndicator {
                ClockBatteryIndicator(showsPercentage: settings.showsBatteryPercentage, compact: isPreview)
                    .foregroundStyle(clockTint)
                    .offset(offset)
                    .padding(isPreview ? 5 : 20)
                    .allowsHitTesting(false)
            }
        }
    }

    private func portraitClock(_ date: Date, width: CGFloat, height: CGFloat) -> some View {
        let size = min(width * 0.74, height * 0.31, settings.size * 2)
        let hour = Self.format(date, pattern: settings.uses24Hour ? "HH" : "h")
        let minute = Self.format(date, pattern: "mm")
        return VStack(spacing: 8) {
            if settings.showsDate && settings.datePosition == .above { dateLabel(at: date) }
            VStack(spacing: -size * 0.15) {
                Text(hour)
                Text(minute)
            }
            .font(.system(size: size, weight: settings.weight.fontWeight, design: settings.style.design))
            .foregroundStyle(digits)
            .shadow(color: halo, radius: 6)
            .monospacedDigit()
            .contentTransition(settings.animatesDigits && !reduceMotion ? .numericText() : .identity)
            .animation(settings.animatesDigits && !reduceMotion ? .easeOut(duration: 0.2) : nil, value: minute)
            HStack {
                if settings.showsSeconds { Text(Self.format(date, pattern: "ss")).monospacedDigit() }
                if !settings.uses24Hour { Text(Self.format(date, pattern: "a")) }
            }
            .font(.system(size: size * 0.18, weight: .medium))
            if settings.showsDate && settings.datePosition == .below { dateLabel(at: date) }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func calendarPanel(at date: Date, width: CGFloat) -> some View {
        if musicInCalendar && !isPreview {
            Color.clear
                .frame(width: width)
                .anchorPreference(key: CalendarSlot.self, value: .bounds) { $0 }
        } else {
            ClockMonthCalendar(date: date, preferences: preferences,
                               accent: neon ? (preferences.custom ? preferences.tint : clockTint) : nil,
                               glow: style.glow)
                .foregroundStyle(illuminated ? Color.white : (preferences.custom ? preferences.tint : clockTint))
                .frame(width: width)
        }
    }

    @ViewBuilder
    private func clockFace(at date: Date, showsDate: Bool, emphasizesTime: Bool = false) -> some View {
        if style.analog {
            VStack(spacing: isPreview ? 2 : 8) {
                if showsDate && settings.datePosition == .above { dateLabel(at: date) }
                AnalogDial(style: style, active: isActive, illuminated: illuminated)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(date.formatted(date: .omitted, time: .shortened))
                if showsDate && settings.datePosition == .below { dateLabel(at: date) }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.2)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            digitalFace(at: date, showsDate: showsDate, emphasizesTime: emphasizesTime)
        }
    }

    private func timeText(_ time: String) -> Text {
        guard neon else { return Text(time) }
        var value = AttributedString(time)
        for index in value.characters.indices where value.characters[index] == ":" {
            value[index...index].foregroundColor = Color(red: 0.84, green: 0.76, blue: 1)
        }
        return Text(value)
    }

    private func digitalFace(at date: Date, showsDate: Bool, emphasizesTime: Bool) -> some View {
        let digitSize = settings.size * (emphasizesTime ? 1.35 : 1)
        let digitFont = Font.system(size: digitSize, weight: settings.weight.fontWeight,
                                    design: settings.style.design)
        let time = Self.format(date, pattern: (settings.uses24Hour ? "HH:mm" : "h:mm")
                               + (settings.showsSeconds ? ":ss" : ""))
        let period = settings.uses24Hour ? "" : Self.format(date, pattern: "a")
        return VStack(spacing: 4) {
            if showsDate && settings.datePosition == .above {
                dateLabel(at: date)
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                timeText(time)
                    .font(emphasizesTime ? digitFont.width(.condensed) : digitFont)
                    .foregroundStyle(digits)
                    .shadow(color: halo, radius: isPreview ? 2 : 6)
                    .monospacedDigit()
                    .contentTransition(settings.animatesDigits && !reduceMotion ? .numericText() : .identity)
                    .animation(settings.animatesDigits && !reduceMotion ? .easeOut(duration: 0.20) : nil, value: time)
                if !settings.uses24Hour {
                    Text(period)
                        .font(.system(size: max(16, settings.size * 0.27), weight: .medium))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(settings.uses24Hour ? time : "\(time) \(period)")
            if showsDate && settings.datePosition == .below {
                dateLabel(at: date)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.2)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func dateLabel(at date: Date) -> some View {
        Text(date, format: .dateTime.weekday(.abbreviated)
            .month(settings.showsFullMonthName ? .wide : .abbreviated).day())
            .font(.system(size: max(20, settings.size * 0.25), weight: .medium))
    }

    private static let formatter = DateFormatter()

    private static func format(_ date: Date, pattern: String) -> String {
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }

}

private struct ClockMonthCalendar: View {
    let date: Date
    let preferences: CalendarPreferences
    let accent: Color?
    let glow: Double
    private var highlight: Color { (accent ?? .clear).opacity(glow) }

    private func week(_ calendar: Calendar) -> some View {
        let back = (calendar.component(.weekday, from: date) - calendar.firstWeekday + 7) % 7
        let offset = preferences.range == .current ? -back : 0
        let days = (0..<7).compactMap {
            calendar.date(byAdding: .day, value: offset + $0, to: calendar.startOfDay(for: date))
        }
        return GeometryReader { proxy in
            let size = min(32, proxy.size.width / 11, proxy.size.height / 5)
            VStack(spacing: size * 0.65) {
                if let first = days.first, let last = days.last {
                    Text(first.formatted(.dateTime.month(.abbreviated).day()) + " – " + last.formatted(.dateTime.month(.abbreviated).day()))
                        .shadow(color: highlight, radius: 4)
                        .font(.system(size: size, weight: .semibold))
                }
                HStack(spacing: 0) {
                    ForEach(days, id: \.self) { day in
                        VStack(spacing: size * 0.3) {
                            Text(day, format: .dateTime.weekday(.narrow)).opacity(0.7)
                            Text(day, format: .dateTime.day())
                                .frame(width: size * 1.48, height: size * 1.48)
                                .fontWeight(calendar.isDate(day, inSameDayAs: date) ? .black : .regular)
                                .shadow(color: calendar.isDate(day, inSameDayAs: date) ? highlight : .clear, radius: 4)
                                .opacity(accent == nil || calendar.isDate(day, inSameDayAs: date) ? 1 : 0.78)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
                    }
                }
                .font(.system(size: size, weight: .medium, design: .rounded))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    var body: some View {
        let calendar = preferences.calendar
        if preferences.range != .month {
            week(calendar)
        } else if let month = calendar.dateInterval(of: .month, for: date),
           let days = calendar.range(of: .day, in: .month, for: date) {
            let firstColumn = (calendar.component(.weekday, from: month.start) - calendar.firstWeekday + 7) % 7
            let rowCount = (firstColumn + days.count + 6) / 7
            let symbols = calendar.veryShortStandaloneWeekdaySymbols
            let columns = Array(repeating: GridItem(.flexible(minimum: 0), spacing: 2), count: 7)
            GeometryReader { geometry in
                let rowHeight = min(36, geometry.size.height / CGFloat(rowCount + 2))
                let textSize = max(4, min(rowHeight * 0.70, (geometry.size.width / 7) * 0.62))
                VStack(spacing: 0) {
                    Text(date, format: .dateTime.month(.wide).year())
                        .textCase(accent == nil ? nil : .uppercase)
                        .shadow(color: highlight, radius: 4)
                        .font(.system(size: textSize * 1.2, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(height: rowHeight)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: columns, spacing: 0) {
                        ForEach(0..<7, id: \.self) { column in
                            Text(symbols[(calendar.firstWeekday - 1 + column) % 7])
                                .frame(maxWidth: .infinity)
                                .frame(height: rowHeight)
                                .opacity(0.7)
                                .accessibilityHidden(true)
                        }
                        ForEach(0..<(rowCount * 7), id: \.self) { cell in
                            let index = cell - firstColumn
                            if (0..<days.count).contains(index),
                               let day = calendar.date(byAdding: .day, value: index, to: month.start) {
                                let today = calendar.isDate(day, inSameDayAs: date)
                                Text(day, format: .dateTime.day())
                                    .fontWeight(today ? .black : .regular)
                                    .shadow(color: today ? highlight : .clear, radius: 4)
                                    .opacity(accent == nil || today ? 1 : 0.78)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: rowHeight)

                                    .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
                            } else {
                                Color.clear
                                    .frame(height: rowHeight)
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                    .font(.system(size: textSize, design: .monospaced))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

private struct ClockBatteryIndicator: View {
    let showsPercentage: Bool
    let compact: Bool
    @State private var level: Float = -1
    @State private var batteryState: UIDevice.BatteryState = .unknown

    private var percentage: Int? {
        guard (0...1).contains(level) else { return nil }
        return Int((level * 100).rounded())
    }

    private var powerStatus: String {
        switch batteryState {
        case .charging: "Charging"
        case .full: "Fully charged, connected to power"
        case .unplugged: "Unplugged"
        default: "Charging status unavailable"
        }
    }

    var body: some View {
        HStack(spacing: 1) {
            if batteryState == .charging || batteryState == .full {
                Image(systemName: batteryState == .charging ? "bolt.fill" : "powerplug.fill")
                    .font(.system(size: compact ? 8 : 11, weight: .semibold))
                    .padding(.trailing, 3)
            }
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(.foreground, lineWidth: 1)
                .frame(width: compact ? 29 : 42, height: compact ? 13 : 20)
                .overlay {
                    if showsPercentage, let percentage {
                        Text("\(percentage)%")
                            .font(.system(size: compact ? 8 : 11, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                    } else if let percentage {
                        GeometryReader { geometry in
                            RoundedRectangle(cornerRadius: 2)
                                .fill(.foreground)
                                .frame(width: geometry.size.width * CGFloat(percentage) / 100,
                                       height: compact ? 3 : 5)
                                .frame(maxHeight: .infinity)
                        }
                        .padding(.horizontal, 3)
                    } else {
                        Text("–").font(.system(size: 10, weight: .medium))
                    }
                }
            Capsule()
                .fill(.foreground)
                .frame(width: compact ? 2 : 3, height: compact ? 4 : 7)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Battery")
        .accessibilityValue([percentage.map { "\($0) percent" } ?? "Level unavailable", powerStatus]
            .joined(separator: ", "))
        .onAppear {
            // Monitoring is shared by the main clock, accessory clock, and preview.
            UIDevice.current.isBatteryMonitoringEnabled = true
            refreshBattery()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryLevelDidChangeNotification)) { _ in
            refreshBattery()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryStateDidChangeNotification)) { _ in
            refreshBattery()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            refreshBattery()
        }
    }

    private func refreshBattery() {
        level = UIDevice.current.batteryLevel
        batteryState = UIDevice.current.batteryState
    }
}

struct OuterAccessoryLayout<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @State private var orientation: UIDeviceOrientation = .unknown

    var body: some View {
        GeometryReader { geometry in
            // iOS normally rotates the accessory. Compensate only if its bounds stay portrait.
            let rotate = orientation.isLandscape && geometry.size.height > geometry.size.width
            content()
                .frame(width: rotate ? geometry.size.height : geometry.size.width,
                       height: rotate ? geometry.size.width : geometry.size.height)
                .rotationEffect(.degrees(rotate ? (orientation == .landscapeLeft ? 90 : -90) : 0))
                .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
        }
        .onAppear {
            UIDevice.current.beginGeneratingDeviceOrientationNotifications()
            updateOrientation()
        }
        .onDisappear {
            UIDevice.current.endGeneratingDeviceOrientationNotifications()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
            updateOrientation()
        }
    }

    private func updateOrientation() {
        let next = UIDevice.current.orientation
        if next.isPortrait || next.isLandscape { orientation = next }
    }
}

@MainActor @Observable
final class CalendarPreferences {
    static let shared = CalendarPreferences()
    enum RangeChoice: String, CaseIterable {
        case month = "Month"
        case current = "Current Week"
        case next = "Next 7 Days"
    }
    var range = RangeChoice(rawValue: UserDefaults.standard.string(forKey: "calendar.range") ?? "") ?? .month {
        didSet { UserDefaults.standard.set(range.rawValue, forKey: "calendar.range") }
    }
    var monday = UserDefaults.standard.object(forKey: "calendar.monday") as? Bool ?? (Calendar.current.firstWeekday == 2) {
        didSet { UserDefaults.standard.set(monday, forKey: "calendar.monday") }
    }
    var matchesClock: Bool {
        get { !custom }
        set { custom = !newValue }
    }
    var custom = UserDefaults.standard.bool(forKey: "calendar.custom") {
        didSet { UserDefaults.standard.set(custom, forKey: "calendar.custom") }
    }
    var tint = UserDefaults.standard.data(forKey: "calendar.tint").flatMap {
        try? JSONDecoder().decode(RGB.self, from: $0)
    }?.color ?? Color.orange {
        didSet {
            if let rgb = RGB(tint) { UserDefaults.standard.set(try? JSONEncoder().encode(rgb), forKey: "calendar.tint") }
        }
    }
    var calendar: Calendar {
        var result = Calendar.current
        result.firstWeekday = monday ? 2 : 1
        return result
    }
    func reset() {
        range = .month
        monday = Calendar.current.firstWeekday == 2
        custom = false
        tint = .orange
    }
}

private struct AnalogDial: View {
    let style: FaceAppearance
    let active: Bool
    let illuminated: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var reducedLuminance

    var body: some View {
        Group {
            if !active || style.motion == .hidden {
                TimelineView(.everyMinute) { dial($0.date, smooth: false) }
            } else if style.motion == .sweep && !reduceMotion && !reducedLuminance &&
                        !ProcessInfo.processInfo.isLowPowerModeEnabled && ProcessInfo.processInfo.thermalState.rawValue < ProcessInfo.ThermalState.serious.rawValue {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { dial($0.date, smooth: true) }
            } else {
                TimelineView(.periodic(from: Date(timeIntervalSince1970: floor(Date.now.timeIntervalSince1970)), by: 1)) {
                    dial($0.date, smooth: false)
                }
            }
        }
    }

    private func dial(_ date: Date, smooth: Bool) -> some View {
        let parts = Calendar.current.dateComponents([.hour, .minute, .second, .nanosecond], from: date)
        let fraction = smooth ? Double(parts.nanosecond ?? 0) / 1e9 : 0
        let seconds = style.motion == .hidden ? 0 : Double(parts.second ?? 0) + fraction
        let minutes = Double(parts.minute ?? 0) + seconds / 60
        let hours = Double((parts.hour ?? 0) % 12) + minutes / 60
        let neon = style.neon && !illuminated
        let primary = neon ? style.colors.top.color : Color.white
        let base = neon ? style.colors.base.color : Color.white
        let custom = style.customHands && !illuminated
        return Canvas { context, size in
            let radius = min(size.width, size.height) * 0.46
            guard radius > 0 else { return }
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            func point(_ turn: Double, _ length: Double) -> CGPoint {
                let angle = turn * 2 * Double.pi
                return CGPoint(x: center.x + sin(angle) * radius * length,
                               y: center.y - cos(angle) * radius * length)
            }
            if neon {
                var arcs = Path()
                for index in 0..<12 {
                    let start = Double(index) * 30
                    arcs.move(to: point((start + 3) / 360, 1))
                    arcs.addArc(center: center, radius: radius, startAngle: .degrees(start - 87),
                                endAngle: .degrees(start - 63), clockwise: false)
                }
                context.stroke(arcs, with: .color(base), lineWidth: max(0.6, radius * 0.009))
            }
            var ticks = Path()
            var marks = Path()
            for index in 0..<60 {
                let turn = Double(index) / 60
                if index.isMultiple(of: 5) {
                    marks.move(to: point(turn, 0.79))
                    marks.addLine(to: point(turn, 0.94))
                } else if neon {
                    ticks.move(to: point(turn, 0.89))
                    ticks.addLine(to: point(turn, 0.93))
                }
            }
            context.stroke(ticks, with: .color(base.opacity(0.85)), lineWidth: max(0.5, radius * 0.008))
            if neon && style.glow > 0 {
                context.addFilter(.shadow(color: primary.opacity(style.glow), radius: radius * 0.035))
            }
            context.stroke(marks, with: .color(primary), lineWidth: radius * 0.03)
            func hand(_ turn: Double, length: Double, width: Double) -> Path {
                var path = Path()
                path.move(to: center)
                path.addLine(to: point(turn, length))
                return path.strokedPath(StrokeStyle(lineWidth: max(0.7, radius * width), lineCap: .round))
            }
            context.fill(hand(hours / 12, length: 0.53, width: 0.067), with: .color(custom ? style.hour.color : primary))
            context.fill(hand(minutes / 60, length: 0.76, width: 0.035), with: .color(custom ? style.minute.color : primary))
            if style.motion != .hidden {
                let tint = custom ? style.second.color : (neon ? Color.purple : Color.cyan)
                context.fill(hand(seconds / 60, length: 0.87, width: 0.011), with: .color(tint))
            }
            let hub = radius * 0.06
            context.fill(Path(ellipseIn: CGRect(x: center.x - hub, y: center.y - hub,
                                               width: 2 * hub, height: 2 * hub)), with: .color(base))
        }
    }
}
