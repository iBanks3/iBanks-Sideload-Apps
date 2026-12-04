import SwiftUI

struct AmbientLightingView: View {
    let settings: LightingSettings
    let isActive: Bool
    let thermallyLimited: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Color.black
            Group {
                if settings.mode.isAnimated && isActive && !thermallyLimited && !reduceMotion {
                    if settings.mode == .alternatingFlash {
                        TimelineView(.animation(minimumInterval: 1.0 / 20.0)) { context in
                            surface(at: context.date.timeIntervalSinceReferenceDate)
                        }
                    } else {
                        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                            surface(at: context.date.timeIntervalSinceReferenceDate)
                        }
                    }
                } else {
                    surface(at: 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .opacity(settings.intensity * (thermallyLimited ? 0.45 : 1))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            if settings.sweepsStaticLight && !settings.mode.isAnimated && isActive && !thermallyLimited && !reduceMotion {
                staticLightSweep
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private var staticLightSweep: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 12.0)) { context in
            GeometryReader { geometry in
                let width = geometry.size.width
                let bandWidth = width * 0.65
                let progress = context.date.timeIntervalSinceReferenceDate
                    .truncatingRemainder(dividingBy: 45) / 45
                let center = -bandWidth / 2 + (width + bandWidth) * CGFloat(progress)
                LinearGradient(colors: [.clear, .black.opacity(0.20), .clear],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: bandWidth, height: geometry.size.height)
                    .position(x: center, y: geometry.size.height / 2)
            }
            .clipped()
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func surface(at elapsed: TimeInterval) -> some View {
        let phase = (elapsed * settings.speed / 8).truncatingRemainder(dividingBy: 1)
        let triangle = 1 - abs(2 * phase - 1)
        let cosine = (1 - cos(phase * 2 * .pi)) / 2
        let eased = triangle + (cosine - triangle) * settings.smoothness

        switch settings.mode {
        case .solid:
            settings.primary.color
        case .cycle:
            settings.primary.mixed(with: settings.secondary, fraction: eased).color
        case .breathing:
            settings.primary.color.opacity(0.25 + 0.75 * eased)
        case .gradient:
            LinearGradient(colors: [settings.primary.color, settings.secondary.color],
                           startPoint: settings.direction.points.0, endPoint: settings.direction.points.1)
        case .rainbow:
            Color(hue: phase, saturation: 0.86, brightness: 1)
        case .alternatingFlash:
            let swapsPerSecond = 0.4 + 0.6 * settings.speed
            let usesPrimary = floor(elapsed * swapsPerSecond).truncatingRemainder(dividingBy: 2) == 0
            usesPrimary ? settings.primary.color : settings.secondary.color
        case .warm:
            RGB(1, 0.48, 0.20).color
        }
    }
}
