import SwiftUI
import UIKit

struct ClockView: View {
    let settings: ClockSettings
    var isActive = true
    var isPreview = false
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
                    let gap: CGFloat = isPreview ? 6 : min(32, max(16, geometry.size.width * 0.045))
                    let usableWidth = max(0, geometry.size.width - gap)
                    let timeOnly = !settings.showsDateInSplitView
                    let clockWidth = usableWidth * (timeOnly ? 0.54 : 0.50)
                    let calendarWidth = usableWidth - clockWidth
                    HStack(spacing: gap) {
                        if settings.calendarSide == .left {
                            calendarPanel(at: date, width: calendarWidth)
                        }
                        clockFace(at: date, showsDate: !timeOnly, emphasizesTime: timeOnly)
                            .frame(width: clockWidth)
                        if settings.calendarSide == .right {
                            calendarPanel(at: date, width: calendarWidth)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(.horizontal, isPreview ? 4 : 18)
                .padding(.top, isPreview ? (settings.showsBatteryIndicator ? 20 : 5) : 42)
                .padding(.bottom, isPreview ? 5 : 60)
            } else {
                clockFace(at: date, showsDate: settings.showsDate)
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

    private func calendarPanel(at date: Date, width: CGFloat) -> some View {
        ClockMonthCalendar(date: date)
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

    var body: some View {
        let calendar = Calendar.autoupdatingCurrent
        if let month = calendar.dateInterval(of: .month, for: date),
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
