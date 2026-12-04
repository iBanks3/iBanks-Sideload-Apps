import SwiftUI

struct SettingsView: View {
    @Bindable var store: SettingsStore
    let display: DisplayCoordinator
    @Environment(\.dismiss) private var dismiss
    @State private var presetName = ""
    @State private var selectedPreset: LightingPreset?

    var body: some View {
        NavigationStack {
            Form {
                Section("Clock") {
                    Toggle("24-hour time", isOn: $store.value.clock.uses24Hour)
                    Toggle("Show seconds", isOn: $store.value.clock.showsSeconds)
                    Toggle("Show date", isOn: $store.value.clock.showsDate)
                    ColorPicker("Clock color", selection: color($store.value.clock.color), supportsOpacity: false)
                    Picker("Style", selection: $store.value.clock.style) {
                        ForEach(ClockStyle.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Picker("Weight", selection: $store.value.clock.weight) {
                        ForEach(ClockWeight.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Slider(value: $store.value.clock.size, in: 48...180) { Text("Clock size") }
                    Toggle("Animate digits", isOn: $store.value.clock.animatesDigits)
                    Toggle("Shift clock position periodically", isOn: $store.value.clock.shiftsPosition)
                }

                Section("Lighting") {
                    Picker("Mode", selection: $store.value.lighting.mode) {
                        ForEach(LightingMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    ColorPicker("Primary color", selection: color($store.value.lighting.primary), supportsOpacity: false)
                    ColorPicker("Secondary color", selection: color($store.value.lighting.secondary), supportsOpacity: false)
                    Slider(value: $store.value.lighting.intensity, in: 0.05...1) { Text("Light intensity") }
                    Slider(value: $store.value.lighting.speed, in: 0.15...2.5) { Text("Animation speed") }
                    Slider(value: $store.value.lighting.smoothness) { Text("Transition smoothness") }
                    Picker("Gradient direction", selection: $store.value.lighting.direction) {
                        ForEach(GradientDirection.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                }

                Section("Presets") {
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

                Section {
                    Toggle("Keep screen awake in foreground", isOn: $store.value.display.keepAwake)
                    Toggle("Adjust screen brightness in lighting mode", isOn: $store.value.display.adjustsScreenBrightness)
                    if store.value.display.adjustsScreenBrightness {
                        Slider(value: $store.value.display.screenBrightness, in: 0.1...1) { Text("Screen brightness") }
                    }
                    Toggle("Show camera preview", isOn: $store.value.display.showsPreview)
                    if display.hasHinge {
                        Toggle("Exit experiment when fully opened", isOn: $store.value.display.stopWhenFlat)
                    }
                    LabeledContent("Hinge", value: display.hingeDescription)
                    LabeledContent("Main display", value: display.viewSide.rawValue.capitalized)
                    LabeledContent("Camera", value: display.cameraStatus.label)
                    LabeledContent("Outer clock", value: display.accessoryAvailable ? "System reports available" : "Unavailable")
                } header: {
                    Text("Display")
                } footer: {
                    Text("Start the dual-display experiment from the display menu on iPhone Duo. The system controls when it can present the outer clock.")
                }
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
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func displayPreview(clock: ClockSettings, lighting: LightingSettings) -> some View {
        var scaledClock = clock
        scaledClock.size *= 0.34
        return HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Outer clock").font(.caption.weight(.medium))
                ClockView(settings: scaledClock)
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

    private func color(_ value: Binding<RGB>) -> Binding<Color> {
        Binding(get: { value.wrappedValue.color },
                set: { if let rgb = RGB($0) { value.wrappedValue = rgb } })
    }
}
