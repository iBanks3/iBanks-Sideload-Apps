# iBanks sideloading source

This is the single public hosting repository. It has separate device catalogs in the same repository, because each catalog entry points to one platform's IPA. The private apps are served separately from the Mac mini; their iPhone/iPad and visionOS catalog files are generated from one private release manifest.

On iPhone or iPad, add this source URL to FlareStore or another AltStore Classic compatible sideloading app:

`https://raw.githubusercontent.com/iBanks3/iBanks-Sideload-Apps/main/source.json`

On Apple Vision Pro, add this source URL:

`https://raw.githubusercontent.com/iBanks3/iBanks-Sideload-Apps/main/visionos-source.json`

The iPhone/iPad catalog lists **Widget for Messages Sideloaded 2.5 (build 132)**, **Shortcuts Time Machine 1.0.2 (build 54)**, **Automation Control 2.16 (build 18)**, and [Duo Ambient Clock 0.1.0 preview (build 1)](https://github.com/iBanks3/iBanks-Sideload-Apps/releases/tag/duo-ambient-clock-0.1.0-b1). Duo simultaneous-display behavior is pending physical-device testing. The Vision Pro catalog lists **Widget for Messages Sideloaded 2.5 (build 132)**. See the [Widget for Messages guide](https://ibanks.craft.me/Es3CS1kds2eyE6), [Shortcuts Time Machine guide](https://ibanks.craft.me/fyLKg0ThsOoT5z), and [Automation Control guide](https://ibanks.craft.me/6kbyyNVhWXjawv) for app details. Read [Sideloading and data protection](SIDELOADING.md) before replacing an existing installation; it links the [sideloading tools comparison](https://ibanks.craft.me/tsVhkxyAO5ZyQM).

Widget for Messages 2.2 adds a separate 4- or 6-digit app PIN and optional biometrics in Settings → App Lock. Widgets and Shortcuts remain available and may reveal messages. The app also supports optional private [Device Sync setup](docs/widget-for-messages-settings-sync.md) for conversation options. Message content remains on each device. Physical-device sync verification is pending.

These IPAs are unsigned. Your sideloading app signs the package for your device. Preserve the app's bundle ID when updating, and back up app data before changing signing identity or uninstalling an existing installation. The repository stores app packages and version history; it does not store your messages, shortcuts, or app data.

## Publishing updates

1. Build an unsigned device IPA with a new `CFBundleVersion` and the same intended `CFBundleIdentifier`.
2. Inspect its `Info.plist`, validate the ZIP archive, and test the signed build on a device before calling it stable.
3. Publish the IPA as a GitHub Release asset under a permanent, version-specific tag.
4. Add a new entry **at the start** of that app's `versions` array in the appropriate catalog (`source.json` for iPhone/iPad or `visionos-source.json` for Vision Pro), with the exact version, build, date, byte size, URL, minimum OS version, and user-facing release notes.
5. Check the public IPA URL and source JSON from an unsigned request, then test the source in FlareStore.

Download the [Widget for Messages Sideloaded Mac build 132 ZIP](https://github.com/iBanks3/iBanks-Sideload-Apps/releases/download/widget-for-messages-2.5-b132/Widget-for-Messages-Sideloaded-macOS-132.zip) and read the [installation and release notes](https://github.com/iBanks3/iBanks-Sideload-Apps/releases/tag/widget-for-messages-2.5-b132). Version 2.5 adds guided private setup, connection checks and automatic reconnect after Mac app restarts. Use Shortcuts independently on each device without Tailscale. Optional Device Sync requires Tailscale for private access to your Mac host. On macOS 27, refresh the permission entry after updating if you use automatic group detection. Try Choose Folder first if available.
