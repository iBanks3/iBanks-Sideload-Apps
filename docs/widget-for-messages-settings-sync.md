# Widget for Messages Sideloaded 2.5 • Quick start

**Just want the widget?** Follow the first three steps on each device. You can stop there, even if you use several devices. You only need a Mac and Tailscale to keep your choices in sync.

## Get a working widget

1. **Open Settings → Setup & Sync → Setup Guide.** Enter your own iMessage number or email if you use group chats. This helps the app leave you out when opening a group. You can skip this.
2. **Set up Shortcuts on this device.** On version 27 or later, add **Widget for Messages** once, open it in Shortcuts, turn on **Enable Automation** and choose **Run Immediately** if asked. On older systems, follow the guide to create a Message automation. Keep Sender, Recipients and Content consistent across devices. **Open Group Conversation** is optional.
3. **Add the widget and test with a new incoming message.** Use **Check this device** at the end of the guide to check for a saved message and widget. An old message alone cannot confirm the automation still runs.

| Device | Where to add the widget |
| --- | --- |
| iPhone or iPad | Hold an empty Home Screen area, then choose **Edit → Add Widget**. |
| Apple Vision Pro | Open **Widgets**, choose **Add Widget**, place it using the window bar and choose **Done**. |
| Mac | Control-click the desktop and choose **Edit Widgets**. Pick the Mac widget to avoid opening iPhone Mirroring. |

Choose **Widget for Messages Sideloaded**. To change its appearance, open **Settings → Widget Options** in the app. Contacts enables names and photos. Notifications enables alerts. Both are optional.

- **App empty?** Check that the automation runs immediately on this device. On Mac, keep the app in Applications. If the shortcut requests permission to run scripts, review the script first. The Mac action passes the message directly to the installed app. Only enable **Shortcuts → Settings → Advanced → Allow Running Scripts** if you trust the shortcuts you run.
- **App has messages but the widget is empty?** Check the contact filter in Widget Options. On iPhone, iPad and Vision Pro, the signer must grant the same App Group to the app and widget. Remove and add just the widget if needed. Update the app in place with the same identifiers and signing setup. Deleting the app can erase the only copy of your local messages.

## Optional • Share settings across devices

Your Mac runs the server inside Widget for Messages Sideloaded. [Tailscale](https://tailscale.com/download) gives your devices a private connection to it, including away from home. There is no separate server app to install. Shortcuts still supplies the messages on each device.

### First, set up your Mac

1. Install Tailscale in **Applications**. Open it, sign in, approve its VPN configuration if prompted and check that it says **Connected**. Leave it connected.
2. Review your Mac's conversation options. These are the starting choices for matching conversations when another device joins.
3. In Widget for Messages Sideloaded, open **Settings → Setup & Sync → Device Sync** and choose **Set Up Private Sync**. The app starts its server, sets up a private address with [Tailscale Serve](https://tailscale.com/docs/features/tailscale-serve) and checks that the address reaches the server.
4. If prompted, choose **Approve Private HTTPS in Tailscale**. Sign in and approve Serve for your network, then return and try again. If you see **Repair Private Sync**, use that button. If you cannot approve Serve, contact the person who manages your Tailscale network. Keep public Funnel off.
5. When you see **Private address verified**, choose **Copy Pairing Code**. Keep it private. Anyone with the code and network access can sync your settings. Leave the Mac awake and the app running in the menu bar.

### Then connect each other device

1. Install Tailscale. Sign in to the same Tailscale network, allow the VPN configuration if prompted and connect.
2. Open **Settings → Setup & Sync → Device Sync** in this app. Paste the code and choose **Connect**. If you cannot paste between devices, transfer the code privately using a password manager.
3. Look for **Connected to Mac**. The Mac's **Device Activity** shows the model after a successful check-in. **Active** means within the past minute. A sleeping device may show as offline. The list starts over when the Mac app restarts.

### If the connection drops

Keep using the app. It saves changes locally. Reopen the Mac app if it quit. The server restarts automatically with its saved pairing. Paired apps retry while active and check again when you return. A suspended or closed app may need to be opened. **A normal restart does not require a new code.**

If **Sync paused** stays visible, tap it. Check that the Mac is awake, both devices show Connected in Tailscale and the Mac shows **Private address verified**. Choose **Retry Sync**. If the address check fails, choose **Repair Private Sync** on the Mac. Pair again if the code is rejected or the address changed. For automatic startup after sign-in, add the Mac app to **System Settings → General → Login Items & Extensions**.

## Optional • Use group names from Messages on Mac

For manual names, right-click a group and choose **Has Group Name**. This needs no disk permission.

For automatic names, the app needs to read protected Messages information to match a group to the correct thread. The lookup reads titles, participants, sender information, dates and message identifiers locally. It does not query message bodies or change the Messages database. You can keep Messages closed.

1. In **Settings → Data & Privacy**, turn on **Detect Group Names from Messages**. Choose **Open Full Disk Access Settings**. You can also open **System Settings → Privacy & Security → Full Disk Access** yourself.
2. After updating this app on macOS 27, select its old entry and click **−**. This removes the permission entry only. Click **+** and select the updated **Widget for Messages Sideloaded** in Applications.
3. If macOS offers **Choose Folder**, try that first. Press **Shift-Command-G**, type `~/Library/Messages`, press Return and choose that folder.
4. Quit and reopen Widget for Messages Sideloaded. Return to **Data & Privacy → Check Access & Group Names**. If it works, stop here.

<details>
<summary>If the folder option is unavailable or the check still fails</summary>

Manual names remain available. Full Disk Access gives an app much broader power than group lookup needs, including reading, changing, deleting and exporting protected data, viewing hidden or recently deleted photos and browsing as you. Review [Apple’s explanation](https://support.apple.com/en-us/149699) before deciding.

Only if you accept those risks, turn on this app in Full Disk Access. If shown, choose **Bypass System Protections**, review and acknowledge all three capabilities, then select **Turn On Full Disk Access**. Authenticate in System Settings and choose **Modify Settings** if prompted. Older versions may show **Allow**. Leave **System & App Protection Override** alone. Repeat step 4. To revoke access, turn off automatic names and remove the app's permission entry.

</details>

## What sync shares

Device Sync is off by default. Pairing shares conversation identifiers in hashed form, group names and their enabled state, Auto Delete and Show Notifications. The Mac receives each device's model and pairing identifier. Message bodies, contact photos, Contact Groups, widget appearance and system permissions stay on each device. This app does not use iCloud for Device Sync.

In **Device Sync → Read Status & Deletions**, turn on only the options you want on each participating device. Paired devices may receive the following records even if they do not apply them.

- **Sync Read Status** shares read times for matching conversations. Earlier entries are marked read and Auto Delete may apply. Choose **Resend Read Status** to catch up. Delayed deliveries or clock differences can affect matching.
- **Sync Message Deletions** shares keyed fingerprints and timing information for manual deletions, including Clear All. Existing deletion records may apply when enabled. Repeated identical messages within two minutes can be ambiguous. The history holds up to 1,500 identifiers for 30 days.

Neither option changes Apple Messages or its read receipts.

<details>
<summary>Advanced • Manual Serve setup and troubleshooting</summary>

If guided setup cannot locate your Tailscale installation, check your existing Serve routes first with `tailscale serve status`. If another service uses /wfm-settings, or public Funnel is enabled, stop and resolve the conflict. Never reset all routes to fix this app.

Under **Manual Setup**, copy the command into Terminal and press Return. For the standard installation it is

```sh
/Applications/Tailscale.app/Contents/MacOS/Tailscale serve --bg --set-path=/wfm-settings http://127.0.0.1:8767
```

For a command-line installation use `tailscale` in place of the application path. Follow Tailscale's approval link if prompted. Enter the private HTTPS address ending in `/wfm-settings` and choose **Start Hosting**. The app listens on loopback. The Serve path persists separately. When permanently retiring this host, disable sync and remove only the dedicated path with `tailscale serve --https=443 --set-path=/wfm-settings off`.

</details>

<details>
<summary>Advanced • Offline changes, storage and verification</summary>

Installing the update alone changes no options and does not enable sync. Hosting imports the Mac's current conversation choices. A newly paired device pulls the host's values before publishing its untouched defaults; conversations unique to that device contribute their current options. If pairing begins offline, its untouched starting values have version zero and yield to the host when it reconnects. Explicit later edits are versioned normally.

After pairing, changes are bidirectional. Auto Delete and Show Notifications have separate logical versions. The name and Has Group Name flag travel together. Different options edited offline merge independently; simultaneous changes to the same option resolve deterministically using the logical version and device ID. Device clock differences do not choose the network winner.

The persistent replica acts as an outbox, so retries and app restarts preserve edits. A different host has a separate replica namespace. Corrupt sync files are reported rather than silently cleared. Disabling sync preserves local conversation options and stops networking/hosting.

Open apps normally check about every 15 seconds, with four shorter five-second retry intervals after a failure. Activation and iOS/visionOS message ingestion also check; an unavailable host delays the network attempt by at most the configured request/resource timeouts, then local intake continues. Apple controls suspended-app execution; instant delivery to suspended/force-quit apps is not promised. The Mac `--receive-stdin` helper intentionally uses the latest locally cached options while the persistent menu-bar app owns network synchronization, avoiding multiple processes writing the replica or hosting simultaneously.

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

</details>
