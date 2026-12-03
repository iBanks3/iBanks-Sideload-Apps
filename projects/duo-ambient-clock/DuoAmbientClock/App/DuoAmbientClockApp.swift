import AVFoundation
import SwiftUI

@main
struct DuoAmbientClockApp: App {
    var body: some Scene {
        WindowGroup {
            DeskView()
                .preferredColorScheme(.dark)
        }
    }
}

struct DeskView: View {
    @State private var store = SettingsStore()
    @State private var display = DisplayCoordinator()
    @State private var power = PresentationPower()
    @State private var screen: UIScreen?
    @State private var showingSettings = false
    @State private var showingCameraExplanation = false
    @State private var cameraRetry = 0
    @State private var showsControls = true
    @Environment(\.scenePhase) private var scenePhase

    private var active: Bool { scenePhase == .active }
    private var showsExperimentLighting: Bool {
        guard display.mode == .experiment, display.hingeIsOpen else { return false }
        // When the accessory is available, iOS confirms the main scene is on the inner display.
        // Screen identity is only a fallback while the camera accessory comes online.
        return display.accessoryAvailable || screen.map(ObjectIdentifier.init) == display.experimentScreenID
    }

    private var captureRequested: Bool {
        active && display.mode == .experiment && display.hingeIsOpen &&
            !showingSettings && !display.critical
    }

    private struct CameraRequest: Equatable {
        var enabled: Bool
        var retry: Int
    }

    private struct PowerRequest: Equatable {
        var awake: Bool
        var screenID: ObjectIdentifier?
        var brightness: CGFloat?
    }

    private var powerRequest: PowerRequest {
        let settings = store.value.display
        let presenting = active && !showingSettings && !display.critical
        let brightness = presenting && (display.mode == .lighting || showsExperimentLighting) && settings.adjustsScreenBrightness
            ? CGFloat(min(settings.screenBrightness, display.thermallyLimited ? 0.30 : 1))
            : nil
        return PowerRequest(awake: presenting && settings.keepAwake,
                            screenID: screen.map(ObjectIdentifier.init), brightness: brightness)
    }

    var body: some View {
        ZStack {
            switch display.mode {
            case .clock:
                ClockView(settings: store.value.clock, isActive: active)
            case .lighting:
                lighting
            case .experiment:
                if #available(iOS 27.1, *) { experiment }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        .background(SceneScreenReader(screen: $screen))
        .contentShape(Rectangle())
        .onTapGesture { showsControls.toggle() }
        .accessibilityAction(named: Text(showsControls ? "Hide controls" : "Show controls")) {
            showsControls.toggle()
        }
        .overlay(alignment: .bottomTrailing) {
            if showsControls { controls.padding(16) }
        }
        .statusBarHidden()
        .sheet(isPresented: $showingSettings) {
            SettingsView(store: store, display: display)
        }
        .confirmationDialog("Enable the dual-display experiment?", isPresented: $showingCameraExplanation,
                            titleVisibility: .visible) {
            Button("Continue with Camera") {
                guard display.hingeIsOpen, let screen else { return }
                display.startExperiment(on: screen)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Apple’s outer-display accessory needs an active camera session. The front camera is used locally and frames are never recorded, saved, sent, or analyzed.")
        }
        .modifier(HingeObserver(display: display, stopWhenFlat: store.value.display.stopWhenFlat))
        .onChange(of: powerRequest, initial: true) { _, request in
            power.update(keepAwake: request.awake, target: screen, brightness: request.brightness)
        }
        .onDisappear {
            power.update(keepAwake: false, target: nil, brightness: nil)
            let camera = display.camera
            Task { _ = await camera.setRunning(false) }
        }
        .task(id: CameraRequest(enabled: captureRequested, retry: cameraRetry)) {
            await updateCamera(enabled: captureRequested)
        }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
            display.thermalState = ProcessInfo.processInfo.thermalState
        }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureSession.wasInterruptedNotification,
                                                         object: display.camera.session)) { _ in
            if captureRequested { display.cameraStatus = .interrupted }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureSession.interruptionEndedNotification,
                                                         object: display.camera.session)) { _ in
            if captureRequested { cameraRetry += 1 }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureSession.runtimeErrorNotification,
                                                         object: display.camera.session)) { notification in
            guard captureRequested else { return }
            let error = notification.userInfo?[AVCaptureSessionErrorKey] as? AVError
            if error?.code == .mediaServicesWereReset {
                cameraRetry += 1
            } else {
                display.cameraStatus = .failed
            }
        }
    }

    private var lighting: some View {
        AmbientLightingView(settings: store.value.lighting, isActive: active && !showingSettings,
                            thermallyLimited: display.thermallyLimited)
    }

    @available(iOS 27.1, *)
    private var experiment: some View {
        ZStack {
            if showsExperimentLighting {
                lighting
            } else {
                ClockView(settings: store.value.clock, isActive: active)
            }
        }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .topLeading) {
                // Retain the same preview connection during both A/B configurations.
                CameraPreviewView(session: display.camera.session)
                    .frame(width: 100, height: 100)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .opacity(showsExperimentLighting && store.value.display.showsPreview && display.cameraStatus == .running ? 1 : 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .padding(16)
            }
            .overlay(alignment: .bottomLeading) {
                if showsControls && showsExperimentLighting && (display.cameraStatus != .running || !display.accessoryAvailable) {
                    Text(display.critical ? "Camera paused due to temperature"
                         : display.cameraStatus == .running ? "Outer clock unavailable" : display.cameraStatus.label)
                        .font(.caption)
                        .padding(8)
                        .background(.black.opacity(0.75), in: Capsule())
                        .padding(.leading, 16)
                        .padding(.bottom, 65)
                }
            }
            .sceneAccessory {
                CameraCaptureAccessory(isEnabled: .constant(captureRequested && display.cameraStatus == .running)) {
                    ClockView(settings: store.value.clock, isActive: active)
                        .contentShape(Rectangle())
                        .onTapGesture { showsControls.toggle() }
                        .accessibilityAction(named: Text(showsControls ? "Hide controls" : "Show controls")) {
                            showsControls.toggle()
                        }
                        .overlay(alignment: .bottomTrailing) {
                            if showsControls { controls.padding(16) }
                        }
                }
                .onAvailabilityChange { available in
                    display.accessoryAvailable = available
                }
            }
    }

    private var controls: some View {
        HStack(spacing: 12) {
            if display.mode == .experiment {
                Button { store.value.display.showsPreview.toggle() } label: {
                    Image(systemName: store.value.display.showsPreview ? "video.fill" : "video.slash")
                }
                .accessibilityLabel(store.value.display.showsPreview ? "Hide camera preview" : "Show camera preview")
                Button("Exit", systemImage: "xmark") { display.leaveExperiment() }
            } else {
                Menu {
                    Button("Clock", systemImage: "clock") { display.mode = .clock }
                    Button("Ambient Lighting", systemImage: "lightbulb") { display.mode = .lighting }
                    if #available(iOS 27.1, *), display.hingeIsOpen, screen != nil {
                        Button("Dual-Display Experiment", systemImage: "rectangle.on.rectangle") {
                            showingCameraExplanation = true
                        }
                    }
                } label: {
                    Image(systemName: "rectangle.on.rectangle").accessibilityLabel("Display mode")
                }
            }
            Button { showingSettings = true } label: { Image(systemName: "gearshape") }
                .accessibilityLabel("Settings")
        }
        .labelStyle(.iconOnly)
        .font(.title3)
        .padding(12)
        .background(.black.opacity(0.72), in: Capsule())
        .foregroundStyle(.white)
    }

    private func updateCamera(enabled: Bool) async {
        guard !Task.isCancelled else { return }
        if enabled {
            display.cameraStatus = .starting
            let authorized: Bool
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized: authorized = true
            case .notDetermined: authorized = await AVCaptureDevice.requestAccess(for: .video)
            default: authorized = false
            }
            guard !Task.isCancelled, captureRequested else { return }
            guard authorized else {
                display.cameraStatus = .denied
                return
            }
        }
        let status = await display.camera.setRunning(enabled)
        guard !Task.isCancelled, captureRequested == enabled else { return }
        display.cameraStatus = status
    }
}

private struct HingeObserver: ViewModifier {
    var display: DisplayCoordinator
    var stopWhenFlat: Bool

    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content.onHingeChange { _, context in
                guard let hinge = context.hinge else {
                    display.hasHinge = false
                    display.hingeDescription = "Hinge data unavailable"
                    return
                }
                display.hasHinge = true
                display.hingeDescription = "\(hinge.status) · \(Int(hinge.angle.degrees.rounded()))°"
                display.hingeIsOpen = hinge.status == .partiallyOpen || hinge.status == .fullyOpen
                if !display.hingeIsOpen {
                    display.accessoryAvailable = false
                }
                if stopWhenFlat && hinge.status == .fullyOpen && display.mode == .experiment {
                    display.leaveExperiment()
                }
            }
        } else {
            content
        }
    }
}
