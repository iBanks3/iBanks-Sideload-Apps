# Duo Ambient Clock

Duo Ambient Clock is a SwiftUI desk clock and ambient light for iPhone. Its optional iPhone Duo experiment attempts to present the clock on the outer display while the main scene supplies ambient light. The outer display is controlled by iOS. Simultaneous operation and the hidden-preview configuration require verification on physical hardware.

## Build and run

Open `DuoAmbientClock.xcodeproj` with Xcode 27.1 or later and run the **DuoAmbientClock** scheme. Single-display mode targets iOS 18.0 or later. Select a signing team before running on a physical device.

```sh
xcodebuild -project DuoAmbientClock.xcodeproj -scheme DuoAmbientClock \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

The display menu switches between Clock and Ambient Lighting. On a device that reports a hinge, use **Dual-Display Experiment** to opt in to camera capture. The video control switches between the visible and hidden preview trials without changing the camera input. Tap the X to return to the clock. Camera frames are used only by the local preview layer.

- [Technical feasibility](Documentation/TechnicalFeasibility.md)
- [Simulator and device test checklist](Documentation/Testing.md)
