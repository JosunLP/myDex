# macOS

Supported: macOS 12 (Monterey) or newer, on Apple silicon and Intel – the app is a universal binary,
the DMG name says `universal`.

## Install

1. Download `mydex-<version>-macos-universal.dmg` (unsigned release:
   `mydex-<version>-macos-universal-unsigned.dmg`) and open it.
2. Drag **myDex** onto the **Applications** folder in the window.
3. Eject the DMG and start myDex from Launchpad or the Applications folder.

No installer, no admin password beyond what the Finder asks for when copying.

## Update

Open the newer DMG and drag myDex to Applications again; confirm **Replace**. Your collection,
teams, presets and sync connection are stored in the app container
(`~/Library/Containers/io.github.josunlp.mydexApp`) and are kept. The bundle ID
`io.github.josunlp.mydexApp` never changes, so macOS treats the new version as the same app.

## Uninstall

Move myDex from Applications to the Trash. To also remove your data, delete
`~/Library/Containers/io.github.josunlp.mydexApp`.

## Signature and notarization

A signed release is signed with a Developer ID certificate, notarized by Apple and stapled; the
release workflow verifies `codesign` and Gatekeeper (`spctl`) on the finished DMG. It needs these
repository secrets – all of them, or none:

| Secret | Content |
|---|---|
| `MACOS_CERTIFICATE_P12_BASE64` | Developer ID Application certificate (.p12, Base64) |
| `MACOS_CERTIFICATE_PASSWORD` | Its password |
| `MACOS_SIGNING_IDENTITY` | e.g. `Developer ID Application: Name (TEAMID)` |
| `APPLE_ID`, `APPLE_TEAM_ID`, `APPLE_APP_PASSWORD` | For `notarytool` (app-specific password) |

Without them the DMG is named `…-unsigned`. On first start macOS refuses to open it:

- **macOS 15 Sequoia and later:** try to open the app once and close the dialog. Then open
  **System Settings → Privacy & Security**, scroll down and choose **Open Anyway**.
  Right-click → **Open** no longer works there.
- **macOS 13 and 14:** right-click the app and choose **Open**, or use **Open Anyway** in
  **System Settings → Privacy & Security** as above.
- **macOS 12 Monterey:** right-click → **Open**, or **System Preferences → Security & Privacy →
  General → Open Anyway**.
