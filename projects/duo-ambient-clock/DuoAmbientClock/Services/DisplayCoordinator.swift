import SwiftUI
import UIKit

@MainActor @Observable
final class DisplayCoordinator {
    enum Mode { case clock, lighting, experiment }

    var mode: Mode = .clock
    var accessoryAvailable = false
    var cameraStatus = CameraSessionManager.Status.off
    var thermalState = ProcessInfo.processInfo.thermalState
    var hingeDescription = "Hinge data unavailable"
    var hasHinge = false
    var hingeIsOpen = false
    private(set) var experimentScreenID: ObjectIdentifier?

    let camera = CameraSessionManager()

    var thermallyLimited: Bool { thermalState == .serious || thermalState == .critical }
    var critical: Bool { thermalState == .critical }

    func startExperiment(on screen: UIScreen) {
        experimentScreenID = ObjectIdentifier(screen)
        mode = .experiment
    }

    func leaveExperiment() {
        experimentScreenID = nil
        mode = .clock
        accessoryAvailable = false
    }
}

@MainActor
final class PresentationPower {
    private var previousIdleState: Bool?
    private weak var screen: UIScreen?
    private var previousBrightness: CGFloat?
    private var appliedBrightness: CGFloat?

    func update(keepAwake: Bool, target: UIScreen?, brightness: CGFloat?) {
        if keepAwake {
            if previousIdleState == nil { previousIdleState = UIApplication.shared.isIdleTimerDisabled }
            UIApplication.shared.isIdleTimerDisabled = true
        } else if let previousIdleState {
            UIApplication.shared.isIdleTimerDisabled = previousIdleState
            self.previousIdleState = nil
        }

        if screen !== target || brightness == nil { restoreBrightness() }
        guard let target, let brightness else { return }
        if previousBrightness == nil { previousBrightness = target.brightness }
        screen = target
        target.brightness = brightness
        appliedBrightness = target.brightness
    }

    private func restoreBrightness() {
        if let screen, let previousBrightness, screen.brightness == appliedBrightness {
            screen.brightness = previousBrightness
        }
        screen = nil
        previousBrightness = nil
        appliedBrightness = nil
    }
}

struct SceneScreenReader: UIViewRepresentable {
    @Binding var screen: UIScreen?

    func makeUIView(context: Context) -> Reader { Reader() }

    func updateUIView(_ view: Reader, context: Context) {
        view.onScreenChange = { next in
            if screen !== next { screen = next }
        }
        view.reportScreen()
    }

    final class Reader: UIView {
        var onScreenChange: ((UIScreen?) -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            reportScreen()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            reportScreen()
        }

        func reportScreen() {
            Task { @MainActor [weak self] in
                guard let self else { return }
                onScreenChange?(window?.windowScene?.screen)
            }
        }
    }
}
