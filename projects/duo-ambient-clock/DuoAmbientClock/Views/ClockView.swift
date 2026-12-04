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
        let time = Self.format(date, pattern: (settings.uses24Hour ? "HH:mm" : "h:mm")
                               + (settings.showsSeconds ? ":ss" : ""))
        let period = settings.uses24Hour ? "" : Self.format(date, pattern: "a")
        let shift = Int(date.timeIntervalSinceReferenceDate / 300)
        let shifts: [CGSize] = [.zero, CGSize(width: 4, height: -4),
                               CGSize(width: -4, height: -4), CGSize(width: -4, height: 4),
                               CGSize(width: 4, height: 4)]
        let offset = settings.shiftsPosition ? shifts[((shift % shifts.count) + shifts.count) % shifts.count] : .zero
        return VStack(spacing: 4) {
            if settings.showsDate && settings.datePosition == .above {
                dateLabel(at: date)
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(time)
                    .font(.system(size: settings.size, weight: settings.weight.fontWeight, design: settings.style.design))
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
            if settings.showsDate && settings.datePosition == .below {
                dateLabel(at: date)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.2)
        .foregroundStyle(settings.color.color)
        .offset(offset)
        .padding(20)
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
