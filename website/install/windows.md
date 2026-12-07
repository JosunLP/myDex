# Windows

Supported: Windows 10 and 11, 64-bit (x64).

## Install with the MSI

1. Download `mydex-<version>-windows-x64.msi` from the release (without a signing certificate:
   `mydex-<version>-windows-x64-unsigned.msi`).
2. Double-click it and follow the short dialog.
3. Start myDex from the Start menu. It also appears under **Settings → Apps → Installed apps**.

Unattended installation (e.g. for scripts) – run it in an **administrator** terminal, the MSI
installs for all users of the machine:

```powershell
msiexec /i mydex-1.3.0-windows-x64.msi /qn
# unsigned release:
msiexec /i mydex-1.3.0-windows-x64-unsigned.msi /qn
```

## Install with WinGet

Each release contains `mydex-<version>-winget-manifest.zip` – a WinGet manifest that points to
exactly the MSI of that release, with its SHA-256 checksum. myDex is not in the public WinGet
repository, so install from the local manifest:

```powershell
# Once, in an administrator terminal: allow local manifests
winget settings --enable LocalManifestFiles

Expand-Archive mydex-1.3.0-winget-manifest.zip -DestinationPath mydex-winget
winget install --manifest .\mydex-winget\1.3.0
```

The package ID `JosunLP.myDex` and the MSI upgrade code stay the same across releases, so
WinGet and Windows recognise newer versions as upgrades of the same app.

## Update

Install the newer MSI (or the newer manifest with `winget install --manifest`). It replaces the
installed version; myDex appears only once in “Installed apps”. Your data is kept. Older
versions cannot be installed over newer ones.

## Uninstall

**Settings → Apps → Installed apps → myDex → Uninstall**, or `winget uninstall JosunLP.myDex`.
Program files and the Start menu entry are removed; your data in `%APPDATA%\myDex` stays
(see [Where your data lives](./#where-your-data-lives)).

## Without installation

`mydex-<version>-windows-x64.zip`: unpack anywhere and start `mydex_app.exe`.

## Signature

Signed releases are signed with the certificate in the repository secrets
`WINDOWS_CERTIFICATE_PFX_BASE64` and `WINDOWS_CERTIFICATE_PASSWORD`; executable and MSI are
signed and verified with `signtool`. Without them the files are named `…-unsigned` and
SmartScreen shows “Windows protected your PC” – choose **More info → Run anyway** if you trust
the source.
