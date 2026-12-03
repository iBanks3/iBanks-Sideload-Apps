# Duo Ambient Clock test checklist

All runtime tests are pending until executed. Record the build, iOS version, device model, pose, charger state, result and any system camera indicator.

## Simulator

- [ ] Build with Xcode 27.1 or newer. Run the app on an ordinary iPhone simulator and use Duo simulator poses for layout and hinge diagnostics.
- [ ] Confirm 12-hour and 24-hour times at midnight, noon and a minute boundary. Enable seconds, date, digit animation, and periodic shifting. Check portrait and landscape sizing.
- [ ] Switch between Clock and Ambient Lighting without a camera prompt. Apply all six lighting modes. Look for visible banding, jumps, clipping and poor legibility. Solid, warm and static gradient should remain still. Enable Reduce Motion.
- [ ] Check color, intensity, speed, direction and smoothness controls. Save, recall and delete a preset. Terminate and reopen the app to verify persistence.
- [ ] Background and resume the app. Change time zone. Open and dismiss settings. Confirm the time refreshes and the presentation remains usable.

## Physical iPhone Duo

- [ ] Open the Xcode project on a Mac with Xcode 27.1 or later. Connect and trust the iPhone Duo. In Signing & Capabilities, select your development team. Enable Developer Mode on the Duo if prompted. Choose the Duo as the run destination and press Run.
- [ ] Start on the inner display with the app full-screen. From the display menu, choose **Dual-Display Experiment**, then **Continue with Camera**. Grant permission. Set the device in its landscape tent position.
- [ ] **A:** With the preview visible, confirm the live front camera preview is visible over the inner lighting and read the clock on the outer screen. Confirm both outputs exist at the same time and that the outer clock updates across at least one minute boundary.
- [ ] **B:** Tap the video control to hide the preview. Confirm the iOS camera indicator and both display outputs remain active for at least one minute. Toggle back to A and repeat. A device recording taken with a second camera can document the two physical displays without collecting camera frames in the app.
- [ ] Repeat both trials in open portrait, open landscape in both directions, and intermediate folds. Verify closure shows the clock on the outer display and stops capture. Reopen and confirm the inner display returns to the chosen lighting without reselecting the experiment. Repeat five fast close/reopen cycles and watch for light appearing on the outer display or the inner screen remaining dark. Verify the optional fully-open exit rule. Collect hinge angle, preview rotation, and accessory availability for each pose.
- [ ] Start the experiment while holding the device in tent mode. Set it on a table and wait 15 seconds. Confirm the inner light stays on while the outer clock advances. Repeat with both landscape directions, with the camera preview visible and hidden, and with Solid Color and Breathing. Pick the device up and set it down again.
- [ ] Tap an empty area of either display to hide and show the shared controls. Tap the preview or gear button and check that its action does not also hide the controls.
- [ ] Enter split view, background the app, lock/unlock the screen, and simulate a call or camera interruption. Verify accessory loss and recovery, release of capture outside foreground presentation, and a usable fallback if capture cannot start.
- [ ] Deny or restrict camera access, then grant it in Settings and retry. Verify the error state and normal single-display operation.
- [ ] Verify actual brightness on the inner screen, app-managed brightness restoration on exit/background, and respect for a manual brightness change. Verify that the system idle timer resumes after leaving foreground presentation.
- [ ] Measure animated lighting and stationary capture with Instruments. Run on battery and charging for 30 minutes. Record temperature and battery drain. Observe animation and capture policy if the system enters elevated thermal states. Do not deliberately overheat the device.
- [ ] Re-sign an unsigned IPA using the intended sideloading tool. Install and repeat trials A/B before describing dual-display support as proven or releasing the IPA as stable.

## Automatic fold and clock layout

- [ ] On the closed outer display, choose **Set Up Automatic Fold Mode**. Continue through the explanation and iOS permission request. Partially fold the device and verify lighting and clock start without touching another control.
- [ ] Deny permission and confirm the camera stays off. Approve with **Don’t show again** selected, close and relaunch the app, and verify the explanation is skipped and a partial fold starts the mode. With the toggle off, verify the app explains camera access on the outer display on the next launch.
- [ ] Exit the mode while partially folded. Verify it stays off until the hinge changes away from partially folded and back. Disable automatic mode on the outer display and test the manual mode.
- [ ] Check that AM/PM is alongside the clock, the date is readable, and the 24-hour clock omits AM/PM. Check landscape, portrait, and seconds on the smaller screen.
