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
                NavigationLink {
                    faceSettings
                } label: {
                    Label("Clock Face & Theme", systemImage: "clock")
                }
                DisclosureGroup {
                    if !store.value.clock.appearance.analog {
                        Toggle(isOn: $store.value.clock.uses24Hour) { Label("24-hour time", systemImage: "24.circle") }
                        Toggle(isOn: $store.value.clock.showsSeconds) { Label("Show seconds", systemImage: "timer") }
                    }
                    if store.value.clock.layout != .split {
                        Toggle(isOn: $store.value.clock.showsDate) { Label("Show date", systemImage: "calendar") }
                    }
                    if store.value.clock.layout == .split ? store.value.clock.showsDateInSplitView : store.value.clock.showsDate {
                        Picker(selection: $store.value.clock.datePosition) {
                            ForEach(ClockDatePosition.allCases, id: \.self) { Label($0.rawValue, systemImage: "arrow.up.arrow.down").tag($0) }
                        } label: { Label("Date Position", systemImage: "arrow.up.arrow.down") }
                        Toggle(isOn: $store.value.clock.showsFullMonthName) { Label("Use Full Month Name", systemImage: "textformat") }
                    }
                    Toggle(isOn: $store.value.clock.showsBatteryIndicator) { Label("Show Battery Indicator", systemImage: "battery.75") }
                    if store.value.clock.showsBatteryIndicator {
                        Toggle(isOn: $store.value.clock.showsBatteryPercentage) { Label("Show Percentage Inside Icon", systemImage: "percent") }
                    }
                    if !store.value.clock.appearance.neon {
                        ColorPicker(selection: color($store.value.clock.color), supportsOpacity: false) { Label("Clock color", systemImage: "paintpalette") }
                    }
                    if !store.value.clock.appearance.analog {
                        Picker(selection: $store.value.clock.style) {
                            ForEach(ClockStyle.allCases, id: \.self) { Label($0.rawValue, systemImage: "textformat").tag($0) }
                        } label: { Label("Style", systemImage: "textformat") }
                    Picker(selection: $store.value.clock.weight) {
                        ForEach(ClockWeight.allCases, id: \.self) { Label($0.rawValue, systemImage: "bold").tag($0) }
                    } label: { Label("Weight", systemImage: "bold") }
                    labeledSlider("Clock Size", icon: "textformat.size", value: $store.value.clock.size, range: 48...180,
                                  readout: "\(Int(store.value.clock.size.rounded())) pt",
                                  detail: "Changes the size of the time on the outer display.")
                    Toggle(isOn: $store.value.clock.animatesDigits) { Label("Animate digits", systemImage: "number") }
                    }
                    Toggle(isOn: $store.value.clock.shiftsPosition) { Label("Shift clock and music controls periodically", systemImage: "arrow.up.and.down.and.arrow.left.and.right") }
                } label: { Label("Clock", systemImage: "clock") }

                NavigationLink {
                    calendarSettings
                } label: {
                    Label("Calendar", systemImage: "calendar")
                }

                DisclosureGroup {
                    Picker(selection: $store.value.lighting.mode) {
                        ForEach(LightingMode.allCases, id: \.self) { Label($0.rawValue, systemImage: "lightbulb.led").tag($0) }
                    } label: { Label("Mode", systemImage: "lightbulb.led") }
                    if !store.value.lighting.mode.isAnimated {
                        Toggle(isOn: $store.value.lighting.sweepsStaticLight) {
                            VStack(alignment: .leading, spacing: 4) {
                                Label("Static Light Sweep", systemImage: "wind")
                                Text("Moves a soft dim band across the lighting.")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    ColorPicker(selection: color($store.value.lighting.primary), supportsOpacity: false) { Label("Primary color", systemImage: "circle.fill") }
                    ColorPicker(selection: color($store.value.lighting.secondary), supportsOpacity: false) { Label("Secondary color", systemImage: "circle.lefthalf.filled") }
                    labeledSlider("Light Intensity", icon: "sun.max", value: $store.value.lighting.intensity, range: 0.05...1,
                                  readout: store.value.lighting.intensity.formatted(.percent.precision(.fractionLength(0))),
                                  detail: "Controls how bright the lighting colors appear.")
                    if store.value.lighting.mode.isAnimated {
                        let isFlash = store.value.lighting.mode == .alternatingFlash
                        labeledSlider(isFlash ? "Flash Speed" : "Animation Speed", icon: isFlash ? "bolt" : "speedometer",
                                      value: $store.value.lighting.speed, range: 0.15...2.5,
                                      readout: store.value.lighting.speed.formatted(.number.precision(.fractionLength(2))) + "×",
                                      detail: isFlash ? "Controls how quickly the two colors swap." : "Controls how quickly the lighting effect moves.")
                    }
                    if store.value.lighting.mode == .cycle || store.value.lighting.mode == .breathing {
                        labeledSlider("Transition Smoothness", icon: "waveform.path", value: $store.value.lighting.smoothness, range: 0...1,
                                      readout: store.value.lighting.smoothness.formatted(.percent.precision(.fractionLength(0))),
                                      detail: "Higher settings ease into each color or brightness change.")
                    }
                    Picker(selection: $store.value.lighting.direction) {
                        ForEach(GradientDirection.allCases, id: \.self) { Label($0.rawValue, systemImage: "arrow.up.right").tag($0) }
                    } label: { Label("Gradient direction", systemImage: "arrow.up.right") }
                } label: { Label("Lighting", systemImage: "lightbulb") }

                DisclosureGroup {
                    HStack { Image(systemName: "pencil").foregroundStyle(.tint); TextField("Preset name", text: $presetName) }
                    Button("Save Clock & Lighting", systemImage: "square.and.arrow.down") {
                        let name = presetName.trimmingCharacters(in: .whitespacesAndNewlines)
                        store.value.presets.append(LightingPreset(name: name, lighting: store.value.lighting, clock: store.value.clock))
                        presetName = ""
                    }
                    .disabled(presetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    ForEach(store.value.presets) { preset in
                        Button(preset.name, systemImage: "bookmark") { selectedPreset = preset }
                    }
                    .onDelete { store.value.presets.remove(atOffsets: $0) }
                } label: { Label("Presets", systemImage: "square.stack") }

                DisclosureGroup {
                    Toggle(isOn: $showMusic) { Label("Show Now Playing", systemImage: "play.circle") }
                        .onChange(of: showMusic) { _, enabled in
                            guard enabled else { return }
                            MPMediaLibrary.requestAuthorization { status in
                                Task { @MainActor in
                                    musicDenied = status != .authorized
                                    if musicDenied { showMusic = false }
                                }
                            }
                        }
                    Text(musicDenied ? "Allow Media & Apple Music access in iOS Settings." : "Controls Apple Music. For other apps, use Control Center. Tap artwork to replace the calendar with music. Use the arrows for full screen, or tap artwork again to restore the mini player.")
                        .font(.footnote)
                } label: { Label("Apple Music", systemImage: "music.note") }
                DisclosureGroup {
                    Toggle(isOn: $flash.enabled) { Label("Enable Notifications", systemImage: "bell.badge") }
                    if flash.enabled {
                        labeledSlider("Notification Intensity", icon: "sun.max", value: $flash.intensity, range: 0.05...1,
                                      readout: flash.intensity.formatted(.percent.precision(.fractionLength(0))),
                                      detail: "Adjusts notification lighting without changing screen brightness.")
                        Button("Enter Notification Test Mode", systemImage: "lightbulb.max") {
                            flash.testing = true
                            if let close { close() } else { dismiss() }
                        }
                        Text("Use Trigger Notification Light in Shortcuts to choose the color, effects and flash count.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                } label: { Label("Notification Lighting", systemImage: "bell") }

                DisclosureGroup {
                    Toggle(isOn: $store.value.display.keepAwake) { Label("Keep screen awake in foreground", systemImage: "eye") }
                    Toggle(isOn: $store.value.display.adjustsScreenBrightness) { Label("Adjust screen brightness in lighting mode", systemImage: "sun.min") }
                    if store.value.display.adjustsScreenBrightness {
                        labeledSlider("Screen Brightness", icon: "sun.max", value: $store.value.display.screenBrightness, range: 0.1...1,
                                      readout: store.value.display.screenBrightness.formatted(.percent.precision(.fractionLength(0))),
                                      detail: "Sets the display’s hardware brightness in lighting mode.")
                    }
                    Toggle(isOn: $store.value.display.showsPreview) { Label("Show camera preview", systemImage: "camera.viewfinder") }
                    if display.hasHinge {
                        Toggle(isOn: $store.value.display.stopWhenFlat) { Label("Exit experiment when fully opened", systemImage: "book") }
                    }
                    LabeledContent { Text(display.hingeDescription) } label: { Label("Hinge", systemImage: "book") }
                    LabeledContent { Text(display.viewSide.rawValue.capitalized) } label: { Label("Main display", systemImage: "display") }
                    LabeledContent { Text(display.cameraStatus.label) } label: { Label("Camera", systemImage: "camera") }
                    LabeledContent { Text(display.accessoryAvailable ? "System reports available" : "Unavailable") } label: { Label("Outer clock", systemImage: "clock") }

                    Text("Start the dual-display experiment from the display menu on iPhone Duo. The system controls when it can present the outer clock.")
                } label: { Label("Display & Camera", systemImage: "camera") }
                Section {
                    Button(role: .destructive) {
                        showingResetConfirmation = true
                    } label: { Label("Reset to Defaults", systemImage: "arrow.counterclockwise") }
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
                            Button("Cancel", systemImage: "xmark") { selectedPreset = nil }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Apply Preset", systemImage: "checkmark") {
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
                ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { if let close { close() } else { dismiss() } } }
            }
        }
    }

    private var faceSettings: some View {
        let face = $store.value.clock.appearance
        let style = store.value.clock.appearance
        return Form {
            Section {
                Picker(selection: face.analog) {
                    Label("Digital", systemImage: "deskclock").tag(false)
                    Label("Analog", systemImage: "clock").tag(true)
                } label: { Label("Face", systemImage: "clock") }
                .pickerStyle(.menu)
                Picker(selection: face.neon) {
                    Label("Classic", systemImage: "circle").tag(false)
                    Label("Neon", systemImage: "sparkles").tag(true)
                } label: { Label("Theme", systemImage: "circle.lefthalf.filled") }
                .pickerStyle(.menu)
            } header: { Label("Clock Face", systemImage: "clock") }
            if style.neon {
                Section {
                    Picker(selection: face.palette) {
                        ForEach(NeonPalette.allCases, id: \.self) { Label($0.rawValue, systemImage: "paintpalette").tag($0) }
                    } label: { Label("Palette", systemImage: "paintpalette") }
                    if style.palette == .custom {
                        ColorPicker(selection: color(face.customTop), supportsOpacity: false) { Label("Highlight", systemImage: "sun.max") }
                        ColorPicker(selection: color(face.customBase), supportsOpacity: false) { Label("Base", systemImage: "drop") }
                    }
                    labeledSlider("Neon Glow", icon: "sparkles", value: face.glow, range: 0...1,
                                  readout: style.glow.formatted(.percent.precision(.fractionLength(0))),
                                  detail: "Adjusts the halo around the clock and calendar accents.")
                    Toggle(isOn: face.matchLight) { Label("Match Inner Light", systemImage: "link") }
                    if style.matchLight {
                        Text("Uses a gradient from this palette. Turn off to restore your lighting mode.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    Toggle(isOn: face.tintPlayer) { Label("Tint Music Player", systemImage: "music.note") }
                } header: { Label(style.analog ? "Ion Dial" : "Blue Hour", systemImage: "sparkles") }
            }
            if style.analog {
                Section {
                    Picker(selection: face.motion) {
                        ForEach(SecondMotion.allCases, id: \.self) { Label($0.rawValue, systemImage: "timer").tag($0) }
                    } label: { Label("Second Hand", systemImage: "timer") }
                    Toggle(isOn: face.customHands) { Label("Custom Hand Colors", systemImage: "paintbrush") }
                    if style.customHands {
                        ColorPicker(selection: color(face.hour), supportsOpacity: false) { Label("Hour", systemImage: "clock") }
                        ColorPicker(selection: color(face.minute), supportsOpacity: false) { Label("Minute", systemImage: "clock.arrow.circlepath") }
                        if style.motion != .hidden {
                            ColorPicker(selection: color(face.second), supportsOpacity: false) { Label("Second", systemImage: "timer") }
                        }
                    }
                } header: { Label("Analog Hands", systemImage: "clock") }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            ClockView(settings: store.value.clock, isPreview: true)
                .frame(height: 155)
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .padding(.horizontal)
                .padding(.vertical, 6)
                .background(.regularMaterial)
                .allowsHitTesting(false)
        }
        .navigationTitle("Clock Face & Theme")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var calendarSettings: some View {
        Form {
            Section {
                Picker(selection: $store.value.clock.layout) {
                    ForEach(ClockLayout.allCases, id: \.self) { Label($0.rawValue, systemImage: $0 == .split ? "rectangle.split.2x1" : "clock").tag($0) }
                } label: { Label("Layout", systemImage: "rectangle.split.2x1") }
                .pickerStyle(.menu)
                if store.value.clock.layout == .split {
                    Picker(selection: $store.value.clock.calendarSide) {
                        Label("Left / Top", systemImage: "arrow.up.left").tag(CalendarSide.left)
                        Label("Right / Bottom", systemImage: "arrow.down.right").tag(CalendarSide.right)
                    } label: { Label("Calendar Position", systemImage: "arrow.left.arrow.right") }
                    .pickerStyle(.menu)
                    Toggle(isOn: $store.value.clock.showsDateInSplitView) { Label("Show Date Beside Calendar", systemImage: "calendar") }
                }
            } header: { Label("Layout", systemImage: "rectangle.split.2x1") }
            Section {
                Picker(selection: $calendar.range) {
                    ForEach(CalendarPreferences.RangeChoice.allCases, id: \.self) {
                        Label($0.rawValue, systemImage: "calendar").tag($0)
                    }
                } label: { Label("Calendar View", systemImage: "calendar") }
                .pickerStyle(.inline)
                .labelsHidden()
                if calendar.range == .next {
                    Text("Today and the following six days.").font(.footnote)
                } else {
                    Picker(selection: $calendar.monday) {
                        Label("Sunday", systemImage: "s.circle").tag(false)
                        Label("Monday", systemImage: "m.circle").tag(true)
                    } label: { Label("Week Starts", systemImage: "calendar.day.timeline.left") }
                    .pickerStyle(.menu)
                }
            } header: { Label("Calendar View", systemImage: "calendar") }
            Section {
                Toggle(isOn: $calendar.matchesClock) { Label("Match Clock Color", systemImage: "link") }
                if !calendar.matchesClock {
                    ColorPicker(selection: $calendar.tint, supportsOpacity: false) { Label("Calendar Color", systemImage: "paintpalette") }
                }
            } header: { Label("Color", systemImage: "paintpalette") }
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
                Label("Outer clock", systemImage: "clock").font(.caption.weight(.medium))
                ClockView(settings: scaledClock, isPreview: true)
                    .frame(maxWidth: .infinity)
                    .frame(height: 82)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            VStack(alignment: .leading, spacing: 6) {
                Label("Inner lighting", systemImage: "lightbulb").font(.caption.weight(.medium))
                AmbientLightingView(settings: clock.appearance.lighting(lighting), isActive: true,
                                    thermallyLimited: display.thermallyLimited)
                    .frame(maxWidth: .infinity)
                    .frame(height: 82)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private func labeledSlider(_ title: String, icon: String, value: Binding<Double>, range: ClosedRange<Double>,
                               readout: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabeledContent { Text(readout) } label: { Label(title, systemImage: icon) }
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
