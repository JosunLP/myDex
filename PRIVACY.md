# Privacy

myDex is an unofficial fan project and works without an account and without internet access.

## What data does the app process?
- **Catalog** (Pokémon, moves, locations …): shipped with the app and read locally.
- **Your data** (collection, teams, filter presets, settings): stored only on your device, in
  the app's private directory.
- **No** analytics, crash reports, ads, trackers or device identifiers. The app sends nothing
  unless you set it up: only the optional features below. Automatic sync is off for new
  connections until you switch it on; connections set up with version 1.2 or earlier keep
  syncing automatically until you switch it off.

## When does data leave the device?
Only when you trigger it yourself:
- **Backup:** you choose the location and, optionally, a password (AES-256-GCM).
- **Sync (optional):** collection, teams and filter presets are sent via HTTPS to a server whose
  address you enter – usually your own. Before that they are encrypted on the device with your
  sync passphrase (AES-256-GCM, end-to-end); the server only sees encrypted records, their
  number and modification times. “Delete my data on the server” removes them there. When you
  connect a device, it uploads its existing data once right away. After that, without
  “Sync automatically” data is only exchanged when you tap “Sync now”; with it, while the app is
  open, shortly after your changes and about once a minute to fetch changes from your other
  devices. When the app goes to the background, a sync that is running stops after its current
  request; nothing is sent while it stays there. On Android,
  sync is only available in the “myDex Sync” edition; the default edition has no internet
  permission.
- **Catalog updates (optional):** editions with sync can download a signed catalog update from
  the same server. Only the request itself is visible to the server.
- **Stream overlay (optional, computers only):** when you switch it on, the app serves a page
  with the chosen team on `127.0.0.1`. Only programs on the same computer (such as OBS) can
  reach it; nothing is sent anywhere.
- **Read-aloud:** uses your device's text-to-speech. Whether it sends text to third parties
  depends on the installed engine (RHVoice and eSpeak NG work locally).

## Permissions
- Android “myDex”: none. Android “myDex Sync”: internet only.
- macOS: network access (only for the optional sync), a local server (only for the optional
  stream overlay on `127.0.0.1`), user-selected files.

## Deletion
On Android and iOS, uninstalling the app or clearing its data removes everything from the
device. On computers your data lives in your user profile and is kept when you update or
uninstall myDex (so an update never loses it); delete the folder listed in the
[handbook](https://josunlp.github.io/myDex/install/#where-your-data-lives) to remove it.
Backups you saved yourself (e.g. in Downloads or a cloud folder) are separate files: neither
uninstalling nor clearing app data removes them, so delete them yourself if you no longer want
them.

## This website
The handbook on GitHub Pages is a static site without cookies or analytics of its own; GitHub's
privacy statement applies to the hosting.
