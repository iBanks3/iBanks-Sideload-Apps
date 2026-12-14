import SwiftUI
import MediaPlayer

struct SettingsView: View {
    @Bindable var store: SettingsStore
    let display: DisplayCoordinator
    var close: (() -> Void)? = nil
    @AppStorage("music.visible") private var showMusic = false
    @State private var musicDenied = false
    @Environment(\.dismiss) private var dismiss
    @State private var presetName = ""
    @State private var selectedPreset: LightingPreset?
    @State private var showingResetConfirmation = false

    @Bindable private var calendar = CalendarPreferences.shared
    @Bindable private var flash = FlashController.shared

    var body: some View {
        NavigationStack {
            Form {
                DisclosureGroup("Clock") {
                    Toggle("24-hour time", isOn: $store.value.clock.uses24Hour)
                    Toggle("Show seconds", isOn: $store.value.clock.showsSeconds)
                    if store.value.clock.layout != .split {
                        Toggle("Show date", isOn: $store.value.clock.showsDate)
                    }
                    if store.value.clock.layout == .split ? store.value.clock.showsDateInSplitView : store.value.clock.showsDate {
                        Picker("Date Position", selection: $store.value.clock.datePosition) {
                            ForEach(ClockDatePosition.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        Toggle("Use Full Month Name", isOn: $store.value.clock.showsFullMonthName)
                    }
                    Toggle("Show Battery Indicator", isOn: $store.value.clock.showsBatteryIndicator)
                    if store.value.clock.showsBatteryIndicator {
                        Toggle("Show Percentage Inside Icon", isOn: $store.value.clock.showsBatteryPercentage)
                    }
                    ColorPicker("Clock color", selection: color($store.value.clock.color), supportsOpacity: false)
                    Picker("Style", selection: $store.value.clock.style) {
                        ForEach(ClockStyle.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Picker("Weight", selection: $store.value.clock.weight) {
                        ForEach(ClockWeight.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    labeledSlider("Clock Size", value: $store.value.clock.size, range: 48...180,
                                  readout: "\(Int(store.value.clock.size.rounded())) pt",
                                  detail: "Changes the size of the time on the outer display.")
                    Toggle("Animate digits", isOn: $store.value.clock.animatesDigits)
                    Toggle("Shift clock position periodically", isOn: $store.value.clock.shiftsPosition)
                }

                NavigationLink {
                    calendarSettings
                } label: {
                    Label("Calendar", systemImage: "calendar")
                }

                DisclosureGroup("Lighting") {
                    Picker("Mode", selection: $store.value.lighting.mode) {
                        ForEach(LightingMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    if !store.value.lighting.mode.isAnimated {
                        Toggle(isOn: $store.value.lighting.sweepsStaticLight) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Static Light Sweep")
                                Text("Moves a soft dim band across the lighting.")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    ColorPicker("Primary color", selection: color($store.value.lighting.primary), supportsOpacity: false)
                    ColorPicker("Secondary color", selection: color($store.value.lighting.secondary), supportsOpacity: false)
                    labeledSlider("Light Intensity", value: $store.value.lighting.intensity, range: 0.05...1,
                                  readout: store.value.lighting.intensity.formatted(.percent.precision(.fractionLength(0))),
                                  detail: "Controls how bright the lighting colors appear.")
                    if store.value.lighting.mode.isAnimated {
                        let isFlash = store.value.lighting.mode == .alternatingFlash
                        labeledSlider(isFlash ? "Flash Speed" : "Animation Speed",
                                      value: $store.value.lighting.speed, range: 0.15...2.5,
                                      readout: store.value.lighting.speed.formatted(.number.precision(.fractionLength(2))) + "×",
                                      detail: isFlash ? "Controls how quickly the two colors swap." : "Controls how quickly the lighting effect moves.")
                    }
                    if store.value.lighting.mode == .cycle || store.value.lighting.mode == .breathing {
                        labeledSlider("Transition Smoothness", value: $store.value.lighting.smoothness, range: 0...1,
                                      readout: store.value.lighting.smoothness.formatted(.percent.precision(.fractionLength(0))),
                                      detail: "Higher settings ease into each color or brightness change.")
                    }
                    Picker("Gradient direction", selection: $store.value.lighting.direction) {
                        ForEach(GradientDirection.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                }

                DisclosureGroup("Presets") {
                    TextField("Preset name", text: $presetName)
                    Button("Save Clock & Lighting") {
                        let name = presetName.trimmingCharacters(in: .whitespacesAndNewlines)
                        store.value.presets.append(LightingPreset(name: name, lighting: store.value.lighting, clock: store.value.clock))
                        presetName = ""
                    }
                    .disabled(presetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    ForEach(store.value.presets) { preset in
                        Button(preset.name) { selectedPreset = preset }
                    }
                    .onDelete { store.value.presets.remove(atOffsets: $0) }
                }

                DisclosureGroup("Apple Music") {
                    Toggle("Show Now Playing", isOn: $showMusic)
                        .onChange(of: showMusic) { _, enabled in
                            guard enabled else { return }
                            MPMediaLibrary.requestAuthorization { status in
                                Task { @MainActor in
                                    musicDenied = status != .authorized
                                    if musicDenied { showMusic = false }
                                }
                            }
                        }
                    Text(musicDenied ? "Allow Media & Apple Music access in iOS Settings." : "Start a track in Music to show controls below the clock.")
                        .font(.footnote)
                }
                DisclosureGroup("Notification Flash") {
                    Toggle("Enable Flash", isOn: $flash.enabled)
                    if flash.enabled {
                        ColorPicker("Default Color", selection: $flash.tint, supportsOpacity: false)
                        Text("Tent Mode").font(.headline)
                        Picker("Inner Display", selection: $flash.innerStyle) {
                            ForEach(DisplayAlert.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.menu)
                        Picker("Outer Display", selection: $flash.outerStyle) {
                            ForEach(DisplayAlert.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.menu)
                        Text("Glow fades in and out. Persistent colors blend until you tap either display.")
                            .font(.footnote).foregroundStyle(.secondary)
                        Stepper("Flashes: \(flash.count)", value: $flash.count, in: 1...10)
                        Text("Single Display").font(.headline)
                        Toggle("Persistent Until Tapped", isOn: $flash.persistent)
                        Picker("Perimeter Display", selection: $flash.target) {
                            ForEach(FlashTarget.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        Button("Test Flash") { Task { @MainActor in flash.start() } }
                        Text("Test Flash uses the active layout. In Shortcuts, leave Persistent blank to use each display’s selected effect.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }

                DisclosureGroup("Display & Camera") {
                    Toggle("Keep screen awake in foreground", isOn: $store.value.display.keepAwake)
                    Toggle("Adjust screen brightness in lighting mode", isOn: $store.value.display.adjustsScreenBrightness)
                    if store.value.display.adjustsScreenBrightness {
                        labeledSlider("Screen Brightness", value: $store.value.display.screenBrightness, range: 0.1...1,
                                      readout: store.value.display.screenBrightness.formatted(.percent.precision(.fractionLength(0))),
                                      detail: "Sets the display’s hardware brightness in lighting mode.")
                    }
                    Toggle("Show camera preview", isOn: $store.value.display.showsPreview)
                    if display.hasHinge {
                        Toggle("Exit experiment when fully opened", isOn: $store.value.display.stopWhenFlat)
                    }
                    LabeledContent("Hinge", value: display.hingeDescription)
                    LabeledContent("Main display", value: display.viewSide.rawValue.capitalized)
                    LabeledContent("Camera", value: display.cameraStatus.label)
                    LabeledContent("Outer clock", value: display.accessoryAvailable ? "System reports available" : "Unavailable")

                    Text("Start the dual-display experiment from the display menu on iPhone Duo. The system controls when it can present the outer clock.")
                }
                Section {
                    Button("Reset to Defaults", role: .destructive) {
                        showingResetConfirmation = true
                    }
                }
            }
            .alert("Reset to Defaults?", isPresented: $showingResetConfirmation) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) {
                    var defaults = Settings()
                    defaults.presets = store.value.presets
                    store.value = defaults
                    showMusic = false
                    flash.reset()
                    calendar.reset()
                }
            } message: {
                Text("Restore the default clock, lighting, flash, and display settings. Your saved presets will stay available.")
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                displayPreview(clock: store.value.clock, lighting: store.value.lighting)
                    .padding()
                    .background(.regularMaterial)
            }
            .sheet(item: $selectedPreset) { preset in
                NavigationStack {
                    VStack(alignment: .leading, spacing: 16) {
                        displayPreview(clock: preset.clock ?? store.value.clock, lighting: preset.lighting)
                        if preset.clock == nil {
                            Text("This preset restores lighting. Your current clock settings will stay in place.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding()
                    .navigationTitle(preset.name)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { selectedPreset = nil }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Apply Preset") {
                                var updated = store.value
                                updated.lighting = preset.lighting
                                if let clock = preset.clock { updated.clock = clock }
                                store.value = updated
                                selectedPreset = nil
                            }
                        }
                    }
                }
            }
            .navigationTitle("Desk Clock Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { if let close { close() } else { dismiss() } } }
            }
        }
    }

    private var calendarSettings: some View {
        Form {
            Section("Layout") {
                Picker("Layout", selection: $store.value.clock.layout) {
                    ForEach(ClockLayout.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                if store.value.clock.layout == .split {
                    Picker("Calendar Position", selection: $store.value.clock.calendarSide) {
                        Text("Left / Top").tag(CalendarSide.left)
                        Text("Right / Bottom").tag(CalendarSide.right)
                    }
                    .pickerStyle(.segmented)
                    Toggle("Show Date Beside Calendar", isOn: $store.value.clock.showsDateInSplitView)
                }
            }
            Section("Calendar View") {
                Picker("Calendar View", selection: $calendar.range) {
                    ForEach(CalendarPreferences.RangeChoice.allCases, id: \.self) {
                        Text($0.rawValue).tag($0)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                if calendar.range == .next {
                    Text("Today and the following six days.").font(.footnote)
                } else {
                    Text("Week Starts").font(.subheadline)
                    Picker("Week Starts", selection: $calendar.monday) {
                        Text("Sunday").tag(false)
                        Text("Monday").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
            }
            Section("Color") {
                Toggle("Match Clock Color", isOn: $calendar.matchesClock)
                if !calendar.matchesClock {
                    ColorPicker("Calendar Color", selection: $calendar.tint, supportsOpacity: false)
                }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            displayPreview(clock: store.value.clock, lighting: store.value.lighting)
                .padding()
                .background(.regularMaterial)
                .allowsHitTesting(false)
        }
        .navigationTitle("Calendar")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func displayPreview(clock: ClockSettings, lighting: LightingSettings) -> some View {
        var scaledClock = clock
        scaledClock.size *= 0.34
        return HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Outer clock").font(.caption.weight(.medium))
                ClockView(settings: scaledClock, isPreview: true)
                    .frame(maxWidth: .infinity)
                    .frame(height: 82)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Inner lighting").font(.caption.weight(.medium))
                AmbientLightingView(settings: lighting, isActive: true,
                                    thermallyLimited: display.thermallyLimited)
                    .frame(maxWidth: .infinity)
                    .frame(height: 82)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private func labeledSlider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>,
                               readout: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabeledContent(title, value: readout)
                .accessibilityHidden(true)
            Slider(value: value, in: range) { Text(title) }
                .accessibilityValue(readout)
                .accessibilityHint(detail)
            Text(detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func color(_ value: Binding<RGB>) -> Binding<Color> {
        Binding(get: { value.wrappedValue.color },
                set: { if let rgb = RGB($0) { value.wrappedValue = rgb } })
    }
}
