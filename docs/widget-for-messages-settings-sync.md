# Device Sync — Widget for Messages Sideloaded 2.4.1 (131)

## Shortcuts only

Set up the Messages automation in Shortcuts on each device where you want to receive messages. Use **Settings → Setup & Sync → Setup Guide**. Each device can run independently. You can skip Tailscale, the Mac host and pairing, even if you use several devices.

## Why syncing requires Tailscale

[Install Tailscale](https://tailscale.com/download) on the Mac host and each participating device. Sign in to the same private network. Tailscale gives paired devices a private HTTPS route to your Mac, including when you are away from home. [Tailscale Serve](https://tailscale.com/docs/features/tailscale-serve) makes the local sync service reachable on that network. Keep the Mac awake, the app running and Tailscale connected. Shortcuts still supplies messages separately on each device.

Device Sync is optional and off by default. It shares each conversation's **Auto Delete**, **Show Notifications**, **Has Group Name**, and **Group Name** among paired iPhone, iPad, Apple Vision Pro, and Mac installations. It does not require CloudKit or iCloud entitlements.

**Sync Read Status** is optional on each device. Enable it in Settings → Setup & Sync → Device Sync on participating devices. New reads share the read time and hashed conversation identifiers through the paired host. All paired clients can receive this metadata. Only devices with the switch enabled apply it. Auto Delete applies on those devices. This does not change Apple Messages receipts. Matching uses local arrival times, so delayed delivery and clock differences can affect results.

**Sync Message Deletions** is optional per device. Enable it only where you want manual deletion and Clear All to apply. Paired replicas exchange keyed fingerprints and receipt/deletion times. Matching requires the same sender, conversation and content with arrival times within two minutes and no later than deletion. Repeated identical messages in this window can be ambiguous. The active sync history retains up to 1,500 identifiers for 30 days. Apple Messages is unchanged.

Message bodies, contact photos, Contact Groups, and global widget display preferences are not transferred by this feature. Device notification permission and message intake automations remain device-specific.

## First setup

1. Update the sideloaded apps in place. Keep the existing bundle IDs and App Groups; do not uninstall the existing app.
2. Connect the Mac and other devices to your Tailscale network.
3. On the Mac, open Settings → Setup & Sync → Device Sync. Check the Mac's existing conversation options before hosting: they become the starting values for matching conversations on the paired devices.
4. In Terminal, run `tailscale serve --bg --set-path=/wfm-settings http://127.0.0.1:8767`. If needed, the installed Mac app's executable can be used as the command: `/Applications/Tailscale.app/Contents/MacOS/Tailscale serve --bg --set-path=/wfm-settings http://127.0.0.1:8767`. Tailscale may ask you to enable HTTPS in its admin console. Use **Serve**, which is private to the tailnet.
5. Copy the HTTPS URL displayed by Tailscale, ending in `/wfm-settings`, into the Mac's Host on This Mac address field. For example: `https://your-mac.your-tailnet.ts.net/wfm-settings`. Press **Start Hosting**.
6. Press **Copy Pairing Code**. On each other device, open Settings → Setup & Sync → Device Sync, paste the code, and press **Connect**. Keep this code private; it contains a bearer credential.
7. Keep the Mac app running and the Mac awake. Add Widget for Messages Sideloaded to macOS Login Items if desired. The saved host starts again when the app launches; Tailscale Serve's `--bg` configuration persists separately.

No existing Tailscale root route needs to be replaced; the command adds the dedicated `/wfm-settings` path. If that path already serves another application, resolve that conflict before running it. Stop forwarding this path with `tailscale serve --https=443 --set-path=/wfm-settings off` when permanently retiring the host. Do not reset all Serve routes.

Reference: https://tailscale.com/docs/features/tailscale-serve

## Existing differences and offline use

Installing the update alone changes no options and does not enable sync. Hosting imports the Mac's current conversation choices. A newly paired device pulls the host's values before publishing its untouched defaults; conversations unique to that device contribute their current options. If pairing begins offline, its untouched starting values have version zero and yield to the host when it reconnects. Explicit later edits are versioned normally.

After pairing, changes are bidirectional. Auto Delete and Show Notifications have separate logical versions. The name and Has Group Name flag travel together. Different options edited offline merge independently; simultaneous changes to the same option resolve deterministically using the logical version and device ID. Device clock differences do not choose the network winner.

The persistent replica acts as an outbox, so retries and app restarts preserve edits. A different host has a separate replica namespace. Corrupt sync files are reported rather than silently cleared. Disabling sync preserves local conversation options and stops networking/hosting.

Open apps check approximately every 15 seconds. Activation and iOS/visionOS message ingestion also check; an unavailable host delays the network attempt by at most the configured request/resource timeouts, then local intake continues. Apple controls suspended-app execution; instant delivery to suspended/force-quit apps is not promised. The Mac `--receive-stdin` helper intentionally uses the latest locally cached options while the persistent menu-bar app owns network synchronization, avoiding multiple processes writing the replica or hosting simultaneously.

Conversation matching reuses the existing participant-derived SHA-256 identifiers and portable aliases. Supply consistent Sender and Recipients information in each device's automation, especially for groups. A rename cannot reliably identify an unrelated group with missing participants. This feature does not transfer messages to create missing local conversation rows; received settings are cached for future intake.

## Transport and persistence

The Mac backend listens only on `127.0.0.1:8767`. Tailscale Serve terminates HTTPS and restricts network access to the tailnet. Clients accept only HTTPS `.ts.net` addresses with the dedicated path, validate TLS normally, and refuse redirects. A random 256-bit pairing token is stored in Keychain; it is never placed in query parameters, process arguments, logs, or widget snapshots. Pairing codes should not be posted in bug reports.

The protocol carries hashed conversation IDs, conversation options and version information. Optional read and deletion sync add timestamps and keyed deletion fingerprints. Clients send their hardware model and pairing identifier to the Mac for the activity list. Requests and responses are limited to 1 MiB / 4,000 identities. The host acknowledges a merge after an atomic disk write. The new settings replica and host files are separate from `Messages.sqlite`; no message schema migration, storage path, URL scheme, Shortcuts parameter, or bundle ID changes are required.

## Testing device sync

- Install the update over each existing sideloaded app with App Groups preserved for app and extension.
- Before enabling sync, confirm existing messages and widgets still appear.
- Enable the Mac host, then pair one device with deliberately different existing options. Confirm matching conversations adopt the host values and unique conversations retain their options.
- Change each of the four settings in both directions; check the app and widget and receive a new message to check notification behavior.
- Disconnect two devices from Tailscale, change different options for the same conversation, reconnect, and check that both edits survive. Repeat with the same option and confirm all devices converge.
- Clear a group name, restart the host and a client, and confirm the cleared state persists. Include a group with consistent recipient data and a conversation that has not yet received a message on one device.
- Stop the host or Tailscale and verify message intake continues with cached options. Resume and verify catch-up. Test locked/background devices separately; timing depends on OS scheduling.

## Verification and release state

The standalone protocol/host-storage tests cover independent offline edits, deterministic same-field conflicts, idempotent retries, stale clients, portable aliases, cleared names, restart persistence, corrupt storage, unsafe pairing URLs, and the absence of message fields in the payload. Run `zsh Tests/run-settings-sync-tests.sh` from this directory.

Physical-device Tailscale connectivity, Keychain persistence under the user's signer, and signed-widget rendering need device verification.

Setup now includes group lookup and Full Disk Access instructions on Mac, plus optional Sync Read Status and Sync Message Deletions on all platforms. On macOS 27, after updating this app, remove the previous Full Disk Access entry and add the updated app again if you use automatic group naming.

Device Sync shows connection help and retry guidance. The Mac host shows updated devices by model and, for duplicate models, a short identifier after a successful sync. Active means a check-in within 60 seconds. Sleeping devices may appear offline. The host keeps this list in memory for up to one day or until restart. No personal device names or message text are needed for this list.
