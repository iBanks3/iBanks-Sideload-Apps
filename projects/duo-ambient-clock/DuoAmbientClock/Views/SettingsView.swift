import SwiftUI

struct SettingsView: View {
    @Bindable var store: SettingsStore
    let display: DisplayCoordinator
    @Environment(\.dismiss) private var dismiss
    @State private var presetName = ""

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

                Section("Favorite Lighting Presets") {
                    TextField("Preset name", text: $presetName)
                    Button("Save Current Lighting") {
                        let name = presetName.trimmingCharacters(in: .whitespacesAndNewlines)
                        store.value.presets.append(LightingPreset(name: name, lighting: store.value.lighting))
                        presetName = ""
                    }
                    .disabled(presetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    ForEach(store.value.presets) { preset in
                        Button(preset.name) { store.value.lighting = preset.lighting }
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
            .navigationTitle("Desk Clock Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func color(_ value: Binding<RGB>) -> Binding<Color> {
        Binding(get: { value.wrappedValue.color },
                set: { if let rgb = RGB($0) { value.wrappedValue = rgb } })
    }
}
