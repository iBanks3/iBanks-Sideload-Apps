# Duo Ambient Clock technical feasibility

| Feature | Verified in Apple’s documentation | Prototype and remaining verification |
| --- | --- | --- |
| SDK and OS | Apple identifies Xcode 27.1 and the iOS 27.1 SDK as the first toolchain with Duo development support. iPhone Duo ships with iOS 27.1. | Build with Xcode 27.1 or newer. The project targets iOS 18 for single-display use and gates the experimental path at iOS 27.1. The GitHub Actions Xcode 27.1 runner found both SwiftUI declarations in the installed public SDK interfaces, then compiled for Simulator and iPhone. The Linux workspace has no local Apple SDK. |
| Scene accessory | Attach `sceneAccessory` to the camera UI and supply a `CameraCaptureAccessory`. Apple shows both the default initializer and the `isEnabled` binding initializer. The content is generic SwiftUI `View` content, and `onAvailabilityChange` reports eligibility. | The accessory contains an independent clock view. Eligibility and presentation are distinct. Confirm the actual outer clock visually on Duo. |
| Presentation conditions | Apple describes an open Duo, a foreground app filling the inner display, and an active camera session. The system decides whether and where presentation occurs. | Start manually from the display menu. Check landscape tent, open portrait, open landscape, and partial folds. Apple’s published guidance does not provide an accessory orientation/hinge-angle matrix. |
| Hinge | SwiftUI `onHingeChange` and UIKit `UIHingeInteraction` report a discrete state and angle. Apple specifically recommends arrangement APIs for layout. | Show the live hinge reading, show the outer clock when closed, resume the selected inner lighting when reopened, and optionally exit the experiment when fully opened. A partial hinge angle alone does not establish that the device is standing in a tent pose. Automatic tent activation remains undefined. |
| Camera | Front-facing AVFoundation discovery can select Duo’s virtual front camera, which switches physical cameras as the device opens or closes. `startRunning()` is synchronous and belongs off the main thread. | The input and preview run without file, photo, audio or video data outputs. The preview surface stays connected in both trials. Verify the chosen camera, preview orientation, active capture and interruptions on hardware. |
| Preview visibility | Apple’s accessory documentation specifies active capture. Its sample registers the accessory on the visible camera UI. It does not specify whether visible preview pixels are required. | Trial A shows a 100 × 100 point preview. B hides it while keeping the same session and preview connection. Detaching the preview layer entirely is a separate experiment and is not implemented. |
| Permissions and entitlements | AVFoundation requires the camera usage description and consent. Apple’s accessory example documents no special entitlement. | `NSCameraUsageDescription` is included. The target requests no microphone permission, capabilities or background capture entitlement. Camera use is opt-in and scoped to the active experiment. |
| App Review | Apple’s App Review Guidelines cover intended use of public APIs and camera privacy. The accessory is presented as supplementary UI for camera experiences. | App Store approval for persistent camera use solely to support a desk clock is unverified. The public API alone does not establish approval. |
| Power | Use the current window scene’s screen for brightness and UIApplication’s idle timer for foreground presentation. | Revert app-managed brightness when leaving lighting or becoming inactive if the current value still matches the app’s last value. Verify hardware behavior, including screen changes. Serious thermal state pauses lighting animation and reduces intensity. Critical thermal state also stops capture and releases the idle timer. |

## Official Apple sources

- [CameraCaptureAccessory](https://developer.apple.com/documentation/swiftui/cameracaptureaccessory)
- [Leverage multiple displays and scenes on iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111464/)
- [Build a great camera experience for iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111465/)
- [Preparing your app for Duo](https://developer.apple.com/iphone-duo/prepare/)
- [Xcode 27.1 development support](https://developer.apple.com/news/?id=kkphp5qo)
- [Designing for iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)
- [DeviceHingeContext](https://developer.apple.com/documentation/swiftui/devicehingecontext)
- [AVCaptureSession.startRunning](https://developer.apple.com/documentation/avfoundation/avcapturesession/startrunning())
- [Requesting authorization to capture and save media](https://developer.apple.com/documentation/avfoundation/requesting-authorization-to-capture-and-save-media)
- [UIScreen brightness](https://developer.apple.com/documentation/uikit/uiscreen/brightness)
- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)

## Local SDK inspection on macOS

```sh
xcodebuild -version
xcodebuild -showsdks
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
rg -n -B 4 'struct CameraCaptureAccessory|func onHingeChange|func sceneAccessory' \
  "$sdk/System/Library/Frameworks/SwiftUI.framework/Modules" \
  "$sdk/System/Library/Frameworks/SwiftUICore.framework/Modules"
rg -n 'startRunning|isInterrupted' "$sdk/System/Library/Frameworks/AVFoundation.framework/Headers/AVCaptureSession.h"
```
