import AVFoundation
import SwiftUI
import AppIntents
import MediaPlayer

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
    @State private var outerSettings = false
    @AppStorage("music.visible") private var showMusic = false
    private let flash = FlashController.shared
    @State private var expandedMusic = false
    @State private var musicDenied = false
    @State private var showingSettings = false
    @AppStorage("duoAmbientClock.automaticFoldMode") private var automaticFoldMode = false
    @AppStorage("duoAmbientClock.skipCameraExplanation") private var skipCameraExplanation = false
    @State private var cameraSetup: CameraSetup?
    @State private var rememberCameraApproval = false
    @State private var cameraApprovedThisLaunch = false
    @State private var offeredAutomaticSetup = false
    @State private var pausedUntilNextFold = false
    @State private var requestingCameraPermission = false

    private enum CameraSetup: String, Identifiable {
        case automatic, manual
        var id: Self { self }
    }
    @State private var cameraRetry = 0
    @State private var allowsInactiveHandoff = true
    @State private var showsControls = true
    @State private var controlsActivity = UUID()
    @State private var mainVolumeBounds: CGRect = .null
    @State private var accessoryVolumeBounds: CGRect = .null
    @State private var adjustment: Adjustment?
    @GestureState private var swiping = false

    private enum Target: String {
        case outer = "Outer clock brightness"
        case inner = "Inner clock brightness"
        case light = "Light intensity"
    }

    private struct Adjustment {
        let target: Target
        let outerSurface: Bool
        let start: Double
        var level: Double
        var feedback: BrightnessFeedback {
            BrightnessFeedback(onOuterSurface: outerSurface,
                label: target.rawValue + " " + level.formatted(.percent.precision(.fractionLength(0))))
        }
    }

    private func revealControls() {
        showsControls = true
        controlsActivity = UUID()
    }

    private func toggleControls() {
        if showsControls {
            showsControls = false
        } else { revealControls() }
    }

    private func clockLevel(outer: Bool) -> Double {
        if let adjustment, adjustment.target == (outer ? .outer : .inner) { return adjustment.level }
        return outer ? store.value.display.outerContentBrightness : store.value.display.innerContentBrightness
    }

    @State private var brightnessFeedback: BrightnessFeedback?

    private struct BrightnessFeedback: Identifiable {
        let id = UUID()
        let onOuterSurface: Bool
        let label: String
    }
    @Environment(\.scenePhase) private var scenePhase

    private var active: Bool { scenePhase == .active }
    private var showsExperimentLighting: Bool {
        guard display.mode == .experiment, display.viewSide != .outer,
              display.hingePose != .closed else { return false }
        return display.viewSide == .inner || display.accessoryAvailable
    }

    private var showsAmbientLighting: Bool {
        display.mode == .lighting || showsExperimentLighting
    }

    private var captureRequested: Bool {
        guard display.mode == .experiment, display.viewSide != .outer,
              display.hingePose != .closed, !showingSettings, cameraSetup == nil,
              !display.critical else { return false }
        if active { return true }

        // Keep an already-started session through brief foreground scene handoffs.
        guard scenePhase == .inactive, allowsInactiveHandoff else { return false }
        return display.cameraStatus == .starting || display.cameraStatus == .running
            || display.cameraStatus == .interrupted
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
        let presenting = (active || captureRequested) && !showingSettings && !display.critical
        let brightness = presenting && showsAmbientLighting && settings.adjustsScreenBrightness
            ? CGFloat(min(settings.screenBrightness, display.thermallyLimited ? 0.30 : 1))
            : nil
        return PowerRequest(awake: presenting && settings.keepAwake,
                            screenID: screen.map(ObjectIdentifier.init), brightness: brightness)
    }

    var body: some View {
        ZStack {
            switch display.mode {
            case .clock:
                ClockView(settings: store.value.clock, isActive: active,
                          book: display.hingePose == .folded && display.viewSide != .outer,
                          notification: FlashController.shared.mainEffects.fill)
            case .lighting:
                lighting
            case .experiment:
                if #available(iOS 27.1, *) { experiment }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        .background(SceneScreenReader(screen: $screen, side: $display.viewSide))
        .contentShape(Rectangle())
        .onTapGesture {
                if !FlashController.shared.dismissAlert() { toggleControls() }
            }
        .modifier(MusicStrip(volumeBounds: $mainVolumeBounds, revealOptions: revealControls, enabled: showMusic && !showingSettings && !showsAmbientLighting && active,
                             expanded: $expandedMusic, split: store.value.clock.layout == .split, reserveMenu: showsControls,
                             shiftsPosition: store.value.clock.shiftsPosition, appearance: store.value.clock.appearance,
                             notification: FlashController.shared.mainEffects.fill))
        .alert("Apple Music access needed", isPresented: $musicDenied) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Allow Media & Apple Music access in iOS Settings to use the player.")
        }
        .onChange(of: showsExperimentLighting && display.hingePose == .folded && display.accessoryAvailable, initial: true) { _, ready in
            FlashController.shared.tentReady = ready
            if !ready { outerSettings = false }
        }
        .simultaneousGesture(brightnessSwipe(onOuterSurface: display.viewSide == .outer))
        .overlay(alignment: .top) { brightnessReadout(onOuterSurface: display.viewSide == .outer) }
        .task(id: controlsActivity) {
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled else { return }
            showsControls = false
        }
        .onChange(of: swiping) { _, dragging in
            if !dragging { adjustment = nil }
        }
        .task(id: brightnessFeedback?.id) {
            guard let id = brightnessFeedback?.id else { return }
            try? await Task.sleep(for: .seconds(1.4))
            if !Task.isCancelled && brightnessFeedback?.id == id { brightnessFeedback = nil }
        }
        .accessibilityAction(named: Text(showsControls ? "Hide controls" : "Show controls")) {
            toggleControls()
        }
        .overlay(alignment: .bottomTrailing) {
            optionsOverlay(accessory: false)
        }
        .overlay {
            if !showsAmbientLighting { dimmingLayer(level: clockLevel(outer: display.viewSide == .outer)) }
        }
        .statusBarHidden()
        .overlay { perimeter }
        .overlay { if flash.testing { NotificationTestPanel(shiftsPosition: store.value.clock.shiftsPosition) } }
        .sheet(isPresented: $showingSettings) {
            SettingsView(store: store, display: display)
                .simultaneousGesture(TapGesture().onEnded { _ = FlashController.shared.dismissAlert() },
                                     including: !FlashController.shared.hasHeld ? .subviews : .all)
                .overlay { perimeter }
        }
        .sheet(item: $cameraSetup) { setup in
            cameraExplanation(for: setup)
        }
        .modifier(HingeObserver(display: display, stopWhenFlat: store.value.display.stopWhenFlat))
        .onChange(of: display.hingePose, initial: true) { _, pose in
            if pose != .folded { pausedUntilNextFold = false }
            updateAutomaticFoldMode()
        }
        .onChange(of: display.viewSide, initial: true) { _, side in
            FlashController.shared.mainIsOuter = side == .outer
            if side == .outer { display.accessoryAvailable = false }
            updateAutomaticFoldMode()
        }
        .onChange(of: active) { _, isActive in
            if isActive {
                allowsInactiveHandoff = true
                if display.cameraStatus == .interrupted || display.cameraStatus == .failed {
                    cameraRetry += 1
                }
            }
            updateAutomaticFoldMode()
        }
        .task(id: scenePhase) {
            if scenePhase == .background { flash.endTesting() }
            guard scenePhase == .inactive else { return }
            do {
                try await Task.sleep(for: .seconds(2))
                allowsInactiveHandoff = false
            } catch {
                // A new phase superseded this timeout.
            }
        }
        .onChange(of: showingSettings) { _, _ in updateAutomaticFoldMode() }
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
            if active && captureRequested { cameraRetry += 1 }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureSession.runtimeErrorNotification,
                                                         object: display.camera.session)) { notification in
            guard captureRequested else { return }
            let error = notification.userInfo?[AVCaptureSessionErrorKey] as? AVError
            if error?.code == .mediaServicesWereReset {
                if active {
                    cameraRetry += 1
                } else {
                    display.cameraStatus = .interrupted
                }
            } else {
                display.cameraStatus = .failed
            }
        }
    }

    private var lighting: some View {
        var settings = store.value.clock.appearance.lighting(store.value.lighting)
        if let adjustment, adjustment.target == .light { settings.intensity = adjustment.level }
        return AmbientLightingView(settings: settings, isActive: active && !showingSettings,
                            thermallyLimited: display.thermallyLimited)
            .overlay {
                ScreenGlow(sequence: FlashController.shared.mainEffects.fill,
                           intensity: FlashController.shared.intensity)
            }
    }

    @available(iOS 27.1, *)
    private var experiment: some View {
        ZStack {
            if showsExperimentLighting {
                lighting
            } else {
                ClockView(settings: store.value.clock, isActive: active, notification: FlashController.shared.mainEffects.fill)
            }
        }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .topLeading) {
                // Retain the same preview connection during both A/B configurations.
                CameraPreviewView(session: display.camera.session)
                    .frame(width: 100, height: 100)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .opacity(showsExperimentLighting && !expandedMusic && store.value.display.showsPreview && display.cameraStatus == .running ? 1 : 0)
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
                CameraCaptureAccessory(isEnabled: .constant(captureRequested)) {
                    OuterAccessoryLayout {
                        if outerSettings {
                            SettingsView(store: store, display: display, close: { outerSettings = false })
                                .preferredColorScheme(.dark)
                                .simultaneousGesture(TapGesture().onEnded { _ = FlashController.shared.dismissAlert() })
                        } else {
                        ClockView(settings: store.value.clock, isActive: active, notification: FlashController.shared.outer.fill)
                            .overlay {
                                Color.clear
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        if !FlashController.shared.dismissAlert() { toggleControls() }
                                    }
                                    .accessibilityHidden(true)
                            }
                            .modifier(MusicStrip(volumeBounds: $accessoryVolumeBounds, revealOptions: revealControls, enabled: showMusic && active, expanded: $expandedMusic, split: store.value.clock.layout == .split,
                                                 reserveMenu: showsControls, shiftsPosition: store.value.clock.shiftsPosition,
                                                 appearance: store.value.clock.appearance,
                                                 notification: FlashController.shared.outer.fill))
                            .simultaneousGesture(brightnessSwipe(onOuterSurface: true, accessory: true))
                            .overlay(alignment: .top) { brightnessReadout(onOuterSurface: true) }
                            .accessibilityAction(named: Text(showsControls ? "Hide controls" : "Show controls")) {
                                toggleControls()
                            }
                            .overlay(alignment: .bottomTrailing) {
                                optionsOverlay(accessory: true)
                            }
                            .overlay {
                                dimmingLayer(level: clockLevel(outer: true))
                            }
                        }
                    }
                    .overlay { FlashBorder(outer: true) }
                    .overlay { if flash.testing { NotificationTestPanel(shiftsPosition: store.value.clock.shiftsPosition) } }
                }
                .onAvailabilityChange { available in
                    display.accessoryAvailable = available
                    if !available { outerSettings = false }
                }
            }
    }

    private var perimeter: some View {
        FlashBorder(outer: display.viewSide == .outer)
    }

    private func optionsOverlay(accessory: Bool) -> some View {
        controls(outer: accessory)
            .fixedSize()
            .simultaneousGesture(TapGesture().onEnded { revealControls() })
            .padding(16)
            .opacity(showsControls ? 1 : 0)
            .allowsHitTesting(showsControls)
            .accessibilityHidden(!showsControls)
    }

    private func controls(outer: Bool) -> some View {
        Menu {
            Button("Test Notifications", systemImage: "lightbulb.max") {
                flash.testing = true
            }
            Button(showMusic ? "Hide Apple Music" : "Show Apple Music",
                   systemImage: showMusic ? "rectangle.slash" : "music.note") {
                if showMusic {
                    expandedMusic = false
                    showMusic = false
                } else {
                    Task { @MainActor in
                        let status = await MPMediaLibrary.requestAuthorization()
                        showMusic = status == .authorized
                        musicDenied = !showMusic
                    }
                }
            }
            Menu {
                if display.mode == .experiment {
                    Toggle(isOn: $store.value.display.showsPreview) { Label("Show Camera Preview", systemImage: "camera.viewfinder") }
                    Button("Exit Dual-Display Mode", systemImage: "xmark") {
                        pausedUntilNextFold = true
                        display.leaveExperiment()
                    }
                } else {
                    Button("Clock", systemImage: "clock") { display.mode = .clock }
                    Button("Ambient Lighting", systemImage: "lightbulb") { display.mode = .lighting }
                    if #available(iOS 27.1, *), display.hasHinge || display.viewSide != .unknown {
                        if automaticFoldMode {
                            Button("Disable Automatic Fold Mode", systemImage: "xmark") {
                                automaticFoldMode = false
                                display.leaveExperiment()
                            }
                        } else {
                            Button("Set Up Automatic Fold Mode", systemImage: "rectangle.on.rectangle") {
                                openCameraSetup(.automatic)
                            }
                        }
                    }
                    if #available(iOS 27.1, *), display.hingeIsOpen {
                        Button("Dual-Display Experiment", systemImage: "rectangle.on.rectangle") {
                            if skipCameraExplanation && AVCaptureDevice.authorizationStatus(for: .video) == .authorized {
                                display.startExperiment()
                            } else {
                                openCameraSetup(.manual)
                            }
                        }
                    }
                }
            } label: {
                Label("Display Mode", systemImage: "rectangle.on.rectangle")
            }
            if display.mode == .clock || display.mode == .experiment {
                Menu {
                    if store.value.clock.layout == .split {
                        Button("Full Clock", systemImage: "clock") { store.value.clock.layout = .full }
                        Toggle(isOn: $store.value.clock.showsDateInSplitView) { Label("Show Date Beside Calendar", systemImage: "calendar") }
                        Button("Swap Sides", systemImage: "arrow.left.arrow.right") {
                            store.value.clock.calendarSide = store.value.clock.calendarSide == .left ? .right : .left
                        }
                    } else {
                        Button("Split View", systemImage: "rectangle.split.2x1") { store.value.clock.layout = .split }
                    }
                } label: {
                    Label("Clock Layout", systemImage: "rectangle.split.2x1")
                }
            }
            Button("Settings", systemImage: "gearshape") {
                if outer { outerSettings = true } else { showingSettings = true }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.title3.weight(.semibold))
                .padding(12)
                .background(.black.opacity(0.72), in: Capsule())
                .foregroundStyle(.white)
                .accessibilityLabel("Options")
        }
    }

    private func dimmingLayer(level: Double) -> some View {
        Color.black.opacity(1 - level)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func brightnessReadout(onOuterSurface: Bool) -> some View {
        if let feedback = adjustment?.feedback ?? brightnessFeedback, feedback.onOuterSurface == onOuterSurface {
            Label(feedback.label, systemImage: "sun.max")
                .font(.caption.weight(.semibold)).monospacedDigit()
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(.black.opacity(0.8), in: Capsule())
                .foregroundStyle(.white)
                .padding(.top, 12)
                .allowsHitTesting(false)
        }
    }

    private func brightnessSwipe(onOuterSurface: Bool, accessory: Bool = false) -> some Gesture {
        DragGesture(minimumDistance: 5, coordinateSpace: .global)
            .updating($swiping) { _, down, _ in down = true }
            .onChanged { swipe in
                let slider = accessory ? accessoryVolumeBounds : mainVolumeBounds
                guard !flash.testing, !slider.contains(swipe.startLocation) else { return }
                let x = Double(swipe.translation.width)
                let y = Double(swipe.translation.height)
                if adjustment == nil {
                    let target: Target
                    let start: Double
                    if onOuterSurface && abs(y) > abs(x) * 1.2 {
                        target = .outer
                        start = store.value.display.outerContentBrightness
                    } else if abs(x) > abs(y) * 1.2 {
                        if onOuterSurface || showsAmbientLighting {
                            target = .light
                            start = store.value.lighting.intensity
                        } else {
                            target = .inner
                            start = store.value.display.innerContentBrightness
                        }
                    } else { return }
                    brightnessFeedback = nil
                    adjustment = Adjustment(target: target, outerSurface: onOuterSurface,
                                            start: start, level: start)
                }
                guard let drag = adjustment, drag.outerSurface == onOuterSurface else { return }
                let delta = (drag.target == .outer ? -y : x) / 400
                let rounded = ((drag.start + delta) * 100).rounded() / 100
                let level = min(1, max(drag.target == .light ? 0.05 : 0.10, rounded))
                if drag.level != level { adjustment?.level = level }
            }
            .onEnded { _ in
                guard let drag = adjustment, drag.outerSurface == onOuterSurface else { return }
                switch drag.target {
                case .outer: store.value.display.outerContentBrightness = drag.level
                case .inner: store.value.display.innerContentBrightness = drag.level
                case .light: store.value.lighting.intensity = drag.level
                }
                brightnessFeedback = drag.feedback
                adjustment = nil
            }
    }

    private func openCameraSetup(_ setup: CameraSetup) {
        rememberCameraApproval = skipCameraExplanation
        offeredAutomaticSetup = true
        cameraSetup = setup
    }

    private func cameraExplanation(for setup: CameraSetup) -> some View {
        NavigationStack {
            Form {
                Section {
                    Text("The front camera enables the outer clock. Camera frames stay on this device and are never recorded or saved.")
                    if setup == .automatic {
                        Text("After setup, partially fold your iPhone Duo to start the clock and ambient lighting.")
                    }
                    Toggle(isOn: $rememberCameraApproval) { Label("Don’t show again", systemImage: "eye.slash") }
                    if display.cameraStatus == .denied {
                        Text("Allow camera access in iOS Settings, then try again.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle(setup == .automatic ? "Automatic Fold Mode" : "Dual-Display Camera")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { cameraSetup = nil }
                        .disabled(requestingCameraPermission)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Continue", systemImage: "arrow.right") { Task { await approveCamera(for: setup) } }
                        .disabled(requestingCameraPermission)
                }
            }
            .interactiveDismissDisabled(requestingCameraPermission)
        }
    }

    private func approveCamera(for setup: CameraSetup) async {
        guard cameraSetup == setup, !requestingCameraPermission else { return }
        requestingCameraPermission = true
        defer { requestingCameraPermission = false }
        let authorized: Bool
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: authorized = true
        case .notDetermined: authorized = await AVCaptureDevice.requestAccess(for: .video)
        default: authorized = false
        }
        guard authorized else {
            display.cameraStatus = .denied
            return
        }
        skipCameraExplanation = rememberCameraApproval
        cameraApprovedThisLaunch = true
        display.cameraStatus = .off
        cameraSetup = nil
        if setup == .automatic {
            automaticFoldMode = true
            updateAutomaticFoldMode()
        } else if display.hingeIsOpen {
            display.startExperiment()
        }
    }

    private func updateAutomaticFoldMode() {
        guard automaticFoldMode, active, !showingSettings, cameraSetup == nil else { return }
        if display.hingePose == .closed {
            if display.mode == .experiment { display.leaveExperiment() }
            if !offeredAutomaticSetup && ((!cameraApprovedThisLaunch && !skipCameraExplanation)
                || AVCaptureDevice.authorizationStatus(for: .video) != .authorized) {
                openCameraSetup(.automatic)
            }
        } else if display.hingePose == .folded && display.viewSide != .outer
            && !pausedUntilNextFold && display.mode != .experiment {
            if (cameraApprovedThisLaunch || skipCameraExplanation)
                && AVCaptureDevice.authorizationStatus(for: .video) == .authorized {
                display.startExperiment()
            } else if !offeredAutomaticSetup {
                openCameraSetup(.automatic)
            }
        }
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
                let angle = hinge.angle.degrees
                let bent = angle.isFinite && angle > 5 && angle < 165
                switch hinge.status {
                case .closed: display.hingePose = .closed
                case .partiallyOpen: display.hingePose = .folded
                case .fullyOpen: display.hingePose = bent ? .folded : .flat
                default:
                    if bent { display.hingePose = .folded }
                }
                if display.hingePose == .closed {
                    display.accessoryAvailable = false
                }
                if stopWhenFlat && display.hingePose == .flat && display.mode == .experiment {
                    display.leaveExperiment()
                }
            }
        } else {
            content
        }
    }
}

enum DisplayAlert {
    case off, edge, edgeGlow, edgeHold, fill, fillGlow, fillHold
}

enum FlashTint: String, AppEnum, CaseIterable {
    case red, orange, yellow, green, blue, purple, pink, white
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Flash Color" }
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] {
        [.red: "Red", .orange: "Orange", .yellow: "Yellow", .green: "Green",
         .blue: "Blue", .purple: "Purple", .pink: "Pink", .white: "White"]
    }

    var color: Color {
        switch self {
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .blue: .blue
        case .purple: .purple
        case .pink: .pink
        case .white: .white
        }
    }
}

enum NotificationSurface: String, AppEnum {
    case off, perimeter, fullScreen
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Notification Area" }
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] {
        [.off: "Off", .perimeter: "Perimeter", .fullScreen: "Full Screen"]
    }

    func style(_ effect: NotificationEffect) -> DisplayAlert {
        switch (self, effect) {
        case (.off, _): .off
        case (.perimeter, .flash): .edge
        case (.perimeter, .glow): .edgeGlow
        case (.perimeter, .persistent): .edgeHold
        case (.fullScreen, .flash): .fill
        case (.fullScreen, .glow): .fillGlow
        case (.fullScreen, .persistent): .fillHold
        }
    }
}

enum NotificationEffect: String, AppEnum {
    case flash, glow, persistent
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Notification Effect" }
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] {
        [.flash: "Flash", .glow: "Glow", .persistent: "Persistent"]
    }
}

struct TriggerNotificationLightIntent: AppIntent {
    static var title: LocalizedStringResource { "Trigger Notification Light" }
    static var description: IntentDescription {
        "Light visible displays while Duo Ambient Clock is active. Tap to clear persistent colors."
    }

    @Parameter(title: "Color", default: .blue) var color: FlashTint
    @Parameter(title: "Inner Display", default: .perimeter) var inner: NotificationSurface
    @Parameter(title: "Inner Effect", default: .glow) var innerEffect: NotificationEffect
    @Parameter(title: "Outer Display", default: .perimeter) var outer: NotificationSurface
    @Parameter(title: "Outer Effect", default: .glow) var outerEffect: NotificationEffect
    @Parameter(title: "Flash Count", default: 3, inclusiveRange: (1, 10)) var count: Int

    @MainActor
    func perform() async throws -> some IntentResult {
        FlashController.shared.trigger(color.color, innerStyle: inner.style(innerEffect),
                                       outerStyle: outer.style(outerEffect), count: count)
        return .result()
    }
}

@MainActor @Observable
final class FlashController {
    static let shared = FlashController()
    private let defaults = UserDefaults.standard
    var enabled = UserDefaults.standard.bool(forKey: "flash.enabled") {
        didSet {
            defaults.set(enabled, forKey: "flash.enabled")
            if !enabled { stop() }
        }
    }
    var intensity = UserDefaults.standard.object(forKey: "flash.intensity") as? Double ?? 0.65 {
        didSet { defaults.set(intensity, forKey: "flash.intensity") }
    }
    var mainIsOuter = false
    var mainEffects: DisplayEffects { mainIsOuter && !tentReady ? outer : inner }

    func trigger(_ color: Color, innerStyle: DisplayAlert, outerStyle: DisplayAlert, count: Int) {
        guard enabled, UIApplication.shared.applicationState == .active else { return }
        if tentReady || !mainIsOuter {
            liveInner.start(innerStyle, color: color, count: count)
        }
        if tentReady || mainIsOuter {
            liveOuter.start(outerStyle, color: color, count: count)
        }
    }

    var tentReady = false {
        didSet { if oldValue != tentReady { stop() } }
    }
    private let liveInner = DisplayEffects()
    private let liveOuter = DisplayEffects()
    private let testInner = DisplayEffects()
    private let testOuter = DisplayEffects()
    var inner: DisplayEffects { testing ? testInner : liveInner }
    var outer: DisplayEffects { testing ? testOuter : liveOuter }
    var testing = false
    var test = TestConfiguration()

    func runTest() {
        guard testing else { return }
        if tentReady || !mainIsOuter {
            testInner.start(test.inner.style(test.innerEffect), color: test.tint.color, count: test.count)
        }
        if tentReady || mainIsOuter {
            testOuter.start(test.outer.style(test.outerEffect), color: test.tint.color, count: test.count)
        }
    }

    func clearTest() {
        testInner.stop()
        testOuter.stop()
    }

    func endTesting() {
        clearTest()
        testing = false
    }
    var hasHeld: Bool { inner.hasHeld || outer.hasHeld }

    func dismissAlert() -> Bool {
        if testing { return true }
        guard hasHeld else { return false }
        stop()
        return true
    }

    func stop() {
        liveInner.stop()
        liveOuter.stop()
        clearTest()
    }

    func pauseFlashes() {
        liveInner.pauseFlashes()
        liveOuter.pauseFlashes()
        clearTest()
    }

    func reset() {
        enabled = false
        intensity = 0.65
    }
}

@MainActor
final class DisplayEffects {
    let border = AlertSequence()
    let fill = AlertSequence()
    var hasHeld: Bool { !border.held.isEmpty || !fill.held.isEmpty }

    func start(_ style: DisplayAlert, color: Color, count: Int) {
        guard style != .off else { return }
        let full = style == .fill || style == .fillGlow || style == .fillHold
        let persistent = style == .edgeHold || style == .fillHold
        let glow = style == .edgeGlow || style == .fillGlow
        let sequence = full ? fill : border
        sequence.start(color, persistent: persistent, count: count, glow: glow)
    }

    func stop() {
        border.stop()
        fill.stop()
    }

    func pauseFlashes() {
        border.pauseFlashes()
        fill.pauseFlashes()
    }
}

@MainActor @Observable
final class AlertSequence {
    private(set) var held: [Color] = []
    private var temporary: [Color] = []
    private(set) var gradual = false
    private var lit = false
    var colors: [Color] {
        lit ? held + temporary.filter { !held.contains($0) } : held
    }

    private var sequence: Task<Void, Never>?

    func pauseFlashes() {
        sequence?.cancel()
        clearTemporary()
    }

    func stop() {
        sequence?.cancel()
        sequence = nil
        held.removeAll()
        clearTemporary()
    }

    private func clearTemporary() {
        lit = false
        temporary.removeAll()
    }

    func start(_ color: Color, persistent: Bool, count: Int, glow: Bool) {
        gradual = glow
        if persistent {
            if !held.contains(color) { held.append(color) }
            return
        }
        sequence?.cancel()
        if !temporary.contains(color) { temporary.append(color) }
        let repetitions = min(10, max(1, count))
        sequence = Task {
            guard !Task.isCancelled else { return }
            defer { if !Task.isCancelled { clearTemporary() } }
            for _ in 0..<repetitions {
                guard !Task.isCancelled, UIApplication.shared.applicationState == .active else { return }
                lit = true
                do {
                    try await Task.sleep(for: .milliseconds(glow ? 950 : 350))
                    lit = false
                    try await Task.sleep(for: .milliseconds(glow ? 950 : 450))
                } catch { return }
            }
        }
    }

}
 
struct ScreenGlow: View {
    let sequence: AlertSequence
    let intensity: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let colors = sequence.colors
        ZStack {
            if let first = colors.first {
                LinearGradient(colors: colors.count == 1 ? [first, first] : colors,
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    .overlay(Color.black.opacity(1 - intensity))
                    .transition(.opacity)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .animation(reduceMotion ? nil : .easeInOut(duration: sequence.gradual ? 0.8 : 0.13), value: colors)
    }
}

struct FlashBorder: View {
    @ViewBuilder
    private func outline(_ gradient: AngularGradient) -> some View {
        if #available(iOS 26, *), outer {
            ConcentricRectangle()
                .stroke(gradient, lineWidth: 9)
                .padding(4.5)
        } else {
            RoundedRectangle(cornerRadius: 48, style: .continuous)
                .strokeBorder(gradient, lineWidth: 9)
        }
    }

    let outer: Bool
    private let flash = FlashController.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let sequence = (outer ? flash.outer : flash.inner).border
        let colors = sequence.colors
        let stops = colors + [colors.first ?? .clear]
        ZStack {
            if !colors.isEmpty {
                let border = outline(AngularGradient(colors: stops, center: .center))
                border.blur(radius: 10).opacity(flash.intensity)
                border.opacity(flash.intensity)
            }
        }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(reduceMotion ? nil : .easeInOut(duration: sequence.gradual ? 0.8 : 0.13), value: colors)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
                flash.pauseFlashes()
            }
    }
}

private struct OutputVolumeSlider: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView {
        let slider = MPVolumeView(frame: .zero)
        slider.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return slider
    }
    func updateUIView(_ uiView: MPVolumeView, context: Context) {}
}

struct MusicStrip: ViewModifier {
    @Binding var volumeBounds: CGRect
    @State private var showingVolume = false
    @GestureState private var touchingVolume = false
    let revealOptions: () -> Void
    let enabled: Bool
    @Binding var expanded: Bool
    let split: Bool
    @State private var fullScreen = false
    private var inCalendar: Bool { enabled && expanded && split && !fullScreen && item != nil }
    private var largeControls: Bool { expanded && (!split || fullScreen) }
    let reserveMenu: Bool
    let shiftsPosition: Bool
    let appearance: FaceAppearance
    let notification: AlertSequence
    private struct Track: Equatable {
        let id: MPMediaEntityPersistentID
        let title: String?
        let artist: String?
        let playbackDuration: TimeInterval
    }
    @State private var position: TimeInterval = 0
    @State private var shuffled = false
    @State private var repeatMode: MPMusicRepeatMode = .none
    @State private var item: Track?
    @State private var playing = false
    @State private var artwork: UIImage?
    private var player: MPMusicPlayerController { .systemMusicPlayer }

    @MainActor
    private func refresh() {
        guard enabled, UIApplication.shared.applicationState == .active,
              MPMediaLibrary.authorizationStatus() == .authorized else { return }
        let state = player.playbackState
        guard state == .playing || state == .paused,
              let current = player.nowPlayingItem else {
            if item != nil { disconnect() }
            return
        }
        let duration = current.playbackDuration
        let track = Track(id: current.persistentID, title: current.title, artist: current.artist,
                          playbackDuration: duration.isFinite && duration > 0 ? duration : 0)
        let elapsed = player.currentPlaybackTime
        position = elapsed.isFinite && elapsed >= 0 ? elapsed : 0
        playing = state == .playing
        let mode = player.shuffleMode
        shuffled = mode == .songs || mode == .albums
        repeatMode = player.repeatMode
        if item != track || artwork == nil {
            let art = current.artwork
            artwork = art?.image(at: CGSize(width: 1200, height: 1200))
            item = track
        }
    }

    @MainActor
    private func connect() async {
        guard enabled, MPMediaLibrary.authorizationStatus() == .authorized else { return }
        // Serialize Music reads outside view rendering and playback notification callbacks.
        do {
            try await Task.sleep(for: .seconds(1))
            while !Task.isCancelled {
                refresh()
                try await Task.sleep(for: .seconds(item == nil ? 3 : 1))
            }
        } catch { return }
    }

    private func disconnect() {
        showingVolume = false
        volumeBounds = .null
        item = nil
        artwork = nil
        expanded = false
    }

    private func cover(size: CGFloat) -> some View {
        Button {
            fullScreen = false
            expanded.toggle()
        } label: {
            Group {
                if let artwork {
                    Image(uiImage: artwork).resizable().scaledToFill()
                } else {
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.4))
                        .frame(width: size, height: size)
                        .background(.thinMaterial)
                }
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: min(24, max(12, size * 0.15))))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(expanded ? "Return to clock and mini player" : (split ? "Show music instead of calendar" : "Expand music player"))
    }

    private func timeLabel(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0, seconds < Double(Int32.max) else { return "–:––" }
        let value = Int(seconds)
        return String(format: "%d:%02d", value / 60, value % 60)
    }

    @ViewBuilder
    private func progress(_ item: Track, detailed: Bool) -> some View {
        let duration = item.playbackDuration
        if duration.isFinite && duration > 0 && duration < Double(Int32.max) {
            Group {
                let valid = position.isFinite && position >= 0
                let elapsed = valid ? min(position, duration) : 0
                HStack(spacing: 10) {
                    if detailed {
                        Text(valid ? timeLabel(elapsed) : "–:––")
                        ProgressView(value: elapsed, total: duration)
                            .tint(appearance.neon ? appearance.colors.top.color : .white)
                    }
                    Text(valid ? "−" + timeLabel(ceil(duration - elapsed)) : "–:––")
                        .fixedSize()
                        .accessibilityLabel("Time remaining")
                        .accessibilityValue(valid ? timeLabel(ceil(duration - elapsed)) : "Unavailable")
                }
                .font(.footnote.monospacedDigit())
            }
        }
    }

    private func track(_ item: Track) -> some View {
        HStack(alignment: .center, spacing: 10) {
            cover(size: 54)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title ?? "Apple Music").font(.subheadline.bold())
                Text(item.artist ?? "").font(.caption).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            progress(item, detailed: false)
        }
    }

    private var playbackButtons: some View {
        let width: CGFloat = largeControls ? 336 : 264
        return HStack(spacing: 0) {
            if showingVolume {
                OutputVolumeSlider()
                    .frame(minWidth: 0, maxWidth: .infinity)
                    .frame(height: 36)
                    .padding(.leading, 16)
                    .simultaneousGesture(DragGesture(minimumDistance: 0)
                        .updating($touchingVolume) { _, touching, _ in touching = true })
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                        volumeBounds = $0.insetBy(dx: -8, dy: -8)
                    }
                    .onDisappear { volumeBounds = .null }
            } else {
                transportButtons
            }
            transport(showingVolume ? "Hide volume" : "Volume",
                      showingVolume ? "xmark" : "speaker.wave.2.fill") {
                showingVolume.toggle()
            }
            .frame(width: showingVolume ? (largeControls ? 56 : 44) : nil)
        }
        .frame(minWidth: 0, idealWidth: width, maxWidth: width)
        .frame(height: largeControls ? 56 : 44)
        .task(id: showingVolume && !touchingVolume) {
            guard showingVolume, !touchingVolume else { return }
            do { try await Task.sleep(for: .seconds(8)) } catch { return }
            showingVolume = false
        }
    }

    private var transportButtons: some View {
        Group {
            transport("Shuffle", "shuffle", selected: shuffled) {
                player.shuffleMode = shuffled ? .off : .songs
                shuffled = player.shuffleMode == .songs || player.shuffleMode == .albums
            }
            .accessibilityValue(shuffled ? "On" : "Off")
            transport("Previous", "backward.fill") { player.skipToPreviousItem() }
            transport(playing ? "Pause" : "Play", playing ? "pause.fill" : "play.fill") {
                if playing { player.pause() } else { player.play() }
            }
            transport("Next", "forward.fill") { player.skipToNextItem() }
            transport("Repeat", repeatMode == .one ? "repeat.1" : "repeat",
                      selected: repeatMode == .all || repeatMode == .one) {
                switch repeatMode {
                case .all: player.repeatMode = .one
                case .one: player.repeatMode = .none
                default: player.repeatMode = .all
                }
                repeatMode = player.repeatMode
            }
            .accessibilityValue(repeatMode == .one ? "One" : repeatMode == .all ? "All" : "Off")
        }
    }

    @ViewBuilder
    private func panel(_ item: Track) -> some View {
        let content = ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                track(item).frame(minWidth: 205, idealWidth: 225, maxWidth: .infinity)
                playbackButtons.fixedSize(horizontal: true, vertical: false)
            }
            VStack(spacing: 2) {
                track(item)
                playbackButtons
            }
        }
        .padding(.leading, 5)
        .padding(.trailing, 9)
        .padding(.vertical, 5)
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular, in: shape)
                .overlay {
                    if appearance.neon && appearance.tintPlayer {
                        shape.strokeBorder(appearance.colors.top.color.opacity(0.38), lineWidth: 1)
                            .shadow(color: appearance.colors.base.color.opacity(appearance.glow), radius: 4)
                            .allowsHitTesting(false)
                    }
                }
        } else {
            content.background(.thinMaterial, in: shape)
        }
    }

    private func expandButton(_ isFull: Bool) -> some View {
        Button {
            showingVolume = false
            fullScreen = !isFull
        } label: {
            Image(systemName: isFull ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(.black.opacity(0.56), in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isFull ? "Return to split player" : "Full screen player")
    }

    private func splitPlayer(_ item: Track, size: CGSize) -> some View {
        let compact = size.height < 235
        let side = compact ? min(118, size.width * 0.4, max(44, size.height - 74))
                           : max(44, min(size.width, size.height - 122))
        let layout = compact ? AnyLayout(HStackLayout(spacing: 10)) : AnyLayout(VStackLayout(spacing: 5))
        return VStack(spacing: 5) {
            layout {
                cover(size: side)
                    .overlay(alignment: .bottomTrailing) {
                        if !compact { expandButton(false) }
                    }
                VStack(alignment: compact ? .leading : .center, spacing: 1) {
                    Text(item.title ?? "Apple Music").font(.headline)
                    Text(item.artist ?? "").font(.subheadline).foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: compact ? .leading : .center)
                if compact { expandButton(false) }
            }
            progress(item, detailed: true)
                .frame(maxWidth: 390)
            playbackButtons
                .background(.thinMaterial, in: Capsule())
        }
        .frame(width: size.width, height: size.height)
        .simultaneousGesture(TapGesture().onEnded { _ = FlashController.shared.dismissAlert() })
    }

    private func fullPlayer(_ item: Track, offset: CGSize) -> some View {
        GeometryReader { proxy in
            let wide = proxy.size.width > proxy.size.height && proxy.size.width >= 500
            let layout = wide ? AnyLayout(HStackLayout(spacing: 18)) : AnyLayout(VStackLayout(spacing: 14))
            let side = max(44, wide
                ? min(proxy.size.height - 28, proxy.size.width * 0.49, proxy.size.width - 350)
                : min(proxy.size.width - 40, proxy.size.height - 216))
            layout {
                cover(size: side)
                    .overlay(alignment: .bottomTrailing) {
                        if split { expandButton(true) }
                    }
                VStack(spacing: 14) {
                    VStack(spacing: 4) {
                        Text(item.title ?? "Apple Music")
                            .font(.title2.bold()).lineLimit(2)
                        Text(item.artist ?? "").foregroundStyle(.secondary).lineLimit(1)
                    }
                    .multilineTextAlignment(.center)
                    progress(item, detailed: true)
                    playbackButtons
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.thinMaterial, in: Capsule())
                }
                .frame(maxWidth: 410)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .offset(offset)
        }
        .background {
            ScreenGlow(sequence: notification, intensity: FlashController.shared.intensity * 0.44)
        }
        .background(Color.black.ignoresSafeArea())
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded {
            if !showingVolume && !FlashController.shared.dismissAlert() { revealOptions() }
        })
    }

    func body(content: Content) -> some View {
        content
            .environment(\.musicInCalendar, inCalendar)
            .accessibilityHidden(largeControls && enabled && item != nil)
            .overlayPreferenceValue(CalendarSlot.self) { anchor in
                if inCalendar, let anchor, let item {
                    GeometryReader { geometry in
                        let slot = geometry[anchor]
                        splitPlayer(item, size: slot.size)
                            .position(x: slot.midX, y: slot.midY)
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if enabled, let item, !expanded {
                    TimelineView(.everyMinute) { context in
                        panel(item)
                            .offset(shiftsPosition ? displayOffset(at: context.date) : .zero)
                    }
                    .frame(maxWidth: 600)
                    .padding(.trailing, reserveMenu ? 60 : 0)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 6)
                }
            }
            .overlay {
                if enabled, let item, largeControls {
                    TimelineView(.everyMinute) { context in
                        fullPlayer(item, offset: shiftsPosition ? displayOffset(at: context.date) : .zero)
                    }
                }
            }
            .onChange(of: expanded) { _, open in
                showingVolume = false
                if !open { fullScreen = false }
            }
            .task(id: enabled) {
                if enabled { await connect() }
            }
            .onChange(of: enabled) { _, visible in
                if !visible { disconnect() }
            }
            .onDisappear {
                if enabled { disconnect() }
            }
    }

    private func transport(_ label: String, _ symbol: String, selected: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: largeControls ? 24 : 17, weight: .semibold))
                .foregroundStyle(selected ? Color.black : Color.white)
                .frame(width: largeControls ? 44 : 32, height: largeControls ? 44 : 32)
                .background(selected ? Color.white : Color.clear, in: Circle())
                .frame(minWidth: 0, maxWidth: .infinity)
                .frame(height: largeControls ? 56 : 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }
}

struct TestConfiguration {
    var tint = FlashTint.blue
    var inner = NotificationSurface.fullScreen
    var outer = NotificationSurface.perimeter
    var innerEffect = NotificationEffect.glow
    var outerEffect = NotificationEffect.flash
    var count = 3

    mutating func swapDisplays() {
        (inner, outer) = (outer, inner)
        (innerEffect, outerEffect) = (outerEffect, innerEffect)
    }
}

struct NotificationTestPanel: View {
    let shiftsPosition: Bool
    @Bindable private var flash = FlashController.shared

    private func options(_ name: String, surface: Binding<NotificationSurface>,
                         effect: Binding<NotificationEffect>) -> some View {
        Menu {
            Picker(selection: surface) {
                Label("Off", systemImage: "circle.slash").tag(NotificationSurface.off)
                Label("Perimeter", systemImage: "rectangle").tag(NotificationSurface.perimeter)
                Label("Full Screen", systemImage: "rectangle.fill").tag(NotificationSurface.fullScreen)
            } label: { Label("Area", systemImage: "rectangle") }
            Picker(selection: effect) {
                Label("Flash", systemImage: "bolt").tag(NotificationEffect.flash)
                Label("Glow", systemImage: "sun.max").tag(NotificationEffect.glow)
                Label("Persistent", systemImage: "infinity").tag(NotificationEffect.persistent)
            } label: { Label("Effect", systemImage: "sparkles") }
        } label: {
            VStack(spacing: 2) {
                Label(name, systemImage: name == "Inner" ? "book" : "iphone").font(.caption.bold())
                let area = surface.wrappedValue == .fullScreen ? "Full" : "Edge"
                Text(surface.wrappedValue == .off ? "Off" : area + " · " + effect.wrappedValue.rawValue.capitalized)
                    .font(.caption2)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.clear.contentShape(Rectangle())
                .onTapGesture { flash.runTest() }
                .accessibilityLabel("Run test notification")
                .accessibilityAddTraits(.isButton)
            VStack(spacing: 0) {
                HStack {
                    Menu {
                        Picker(selection: $flash.test.tint) {
                            ForEach(FlashTint.allCases, id: \.self) { tint in
                                Label(tint.rawValue.capitalized, systemImage: "circle.fill").foregroundStyle(tint.color).tag(tint)
                            }
                        } label: { Label("Color", systemImage: "paintpalette") }
                    } label: {
                        Circle().fill(flash.test.tint.color).frame(width: 23, height: 23)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Color, " + flash.test.tint.rawValue)
                    options("Inner", surface: $flash.test.inner, effect: $flash.test.innerEffect)
                    Button {
                        flash.clearTest()
                        flash.test.swapDisplays()
                    } label: {
                        Image(systemName: "arrow.left.arrow.right").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Swap display effects")
                    options("Outer", surface: $flash.test.outer, effect: $flash.test.outerEffect)
                }
                HStack {
                    Menu {
                        Picker(selection: $flash.test.count) {
                            ForEach(1...10, id: \.self) { Label(String($0), systemImage: "number").tag($0) }
                        } label: { Label("Flash Count", systemImage: "number") }
                    } label: { Text("\(flash.test.count)×").frame(width: 44, height: 44) }
                    Button("Tap to Test", systemImage: "hand.tap") { flash.runTest() }
                    Spacer()
                    Button("Clear", systemImage: "eraser") { flash.clearTest() }.labelStyle(.iconOnly)
                    Button("Done", systemImage: "checkmark") { flash.endTesting() }.bold().padding(.leading, 6)
                }
                .font(.subheadline)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: 460)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
            .tint(.primary)
            .padding(14)
            .modifier(TestPanelShift(enabled: shiftsPosition))
        }
    }
}

private struct TestPanelShift: ViewModifier {
    let enabled: Bool
    func body(content: Content) -> some View {
        TimelineView(.everyMinute) { tick in
            content.offset(enabled ? displayOffset(at: tick.date) : .zero)
        }
    }
}
