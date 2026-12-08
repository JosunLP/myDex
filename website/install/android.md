# Android

Two editions are attached to each release:

| File | Edition | Permissions |
|---|---|---|
| `mydex-<version>-android.apk` | **myDex** – offline | None, not even internet |
| `mydex-sync-<version>-android.apk` | **myDex Sync** – with optional [sync](../self-host/) | Internet only |

Both work without Google services, including on GrapheneOS. Install the APK directly or let
[Obtainium](https://github.com/ImranR98/Obtainium) follow the GitHub releases.

The signing certificate of each release is listed in `android-certificates.txt`; updates must
be signed with the same key, otherwise Android refuses them.
