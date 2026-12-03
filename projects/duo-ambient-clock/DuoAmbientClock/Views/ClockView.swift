import SwiftUI

struct ClockView: View {
    let settings: ClockSettings
    var isActive = true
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
        return VStack(spacing: 4) {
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
            if settings.showsDate {
                Text(date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                    .font(.system(size: max(20, settings.size * 0.25), weight: .medium))
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.2)
        .foregroundStyle(settings.color.color)
        .offset(settings.shiftsPosition ? shifts[((shift % shifts.count) + shifts.count) % shifts.count] : .zero)
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private static let formatter = DateFormatter()

    private static func format(_ date: Date, pattern: String) -> String {
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }

}
