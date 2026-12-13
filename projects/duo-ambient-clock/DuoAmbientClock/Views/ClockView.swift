import SwiftUI
import UIKit

struct ClockView: View {
    let settings: ClockSettings
    var isActive = true
    var isPreview = false
    var book = false
    private let preferences = CalendarPreferences.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if settings.showsSeconds && isActive {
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
        .background(Color.black.ignoresSafeArea())
    }

    private func face(at date: Date) -> some View {
        let shift = Int(date.timeIntervalSinceReferenceDate / 300)
        let shifts: [CGSize] = [.zero, CGSize(width: 4, height: -4),
                               CGSize(width: -4, height: -4), CGSize(width: -4, height: 4),
                               CGSize(width: 4, height: 4)]
        let offset = settings.shiftsPosition ? shifts[((shift % shifts.count) + shifts.count) % shifts.count] : .zero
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
                .padding(.bottom, isPreview ? 5 : 60)
            } else {
                GeometryReader { proxy in
                    if !isPreview && proxy.size.height > proxy.size.width * 1.3 {
                        portraitClock(date, width: proxy.size.width, height: proxy.size.height)
                    } else {
                        clockFace(at: date, showsDate: settings.showsDate)
                    }
                }
                .padding(20)
            }
        }
        .foregroundStyle(settings.color.color)
        .offset(offset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topTrailing) {
            if settings.showsBatteryIndicator {
                ClockBatteryIndicator(showsPercentage: settings.showsBatteryPercentage, compact: isPreview)
                    .foregroundStyle(settings.color.color)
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

    private func calendarPanel(at date: Date, width: CGFloat) -> some View {
        ClockMonthCalendar(date: date, preferences: preferences)
            .foregroundStyle(preferences.custom ? preferences.tint : settings.color.color)
            .frame(width: width)
    }

    private func clockFace(at date: Date, showsDate: Bool, emphasizesTime: Bool = false) -> some View {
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
                Text(time)
                    .font(emphasizesTime ? digitFont.width(.condensed) : digitFont)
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
                        .font(.system(size: size, weight: .semibold))
                }
                HStack(spacing: 0) {
                    ForEach(days, id: \.self) { day in
                        VStack(spacing: size * 0.3) {
                            Text(day, format: .dateTime.weekday(.narrow)).opacity(0.7)
                            Text(day, format: .dateTime.day())
                                .frame(width: size * 1.48, height: size * 1.48)
                                .background {
                                    if calendar.isDate(day, inSameDayAs: date) {
                                        Circle().strokeBorder(lineWidth: 1.5)
                                    }
                                }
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
                                    .fontWeight(today ? .bold : .regular)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: rowHeight)
                                    .background {
                                        if today {
                                            Circle()
                                                .strokeBorder(lineWidth: 1)
                                                .frame(width: rowHeight * 0.85, height: rowHeight * 0.85)
                                                .opacity(0.8)
                                        }
                                    }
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
