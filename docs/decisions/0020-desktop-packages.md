# 0020 – Native desktop packages

Status: accepted

## Context
Desktop releases were plain archives (zip/tar.gz): no Start menu entry, no updates, Gatekeeper
and SmartScreen warnings without a way to sign (issues #18, #19, #20).

## Decision
- **Windows:** an MSI built with WiX Toolset 5 (per machine, Program Files, Start menu entry,
  "Installed apps" entry), a stable UpgradeCode for major upgrades N → N+1 and refused
  downgrades. A WinGet manifest (schema 1.6.0, package ID `JosunLP.myDex`) is generated from the
  built MSI – URL and SHA-256 always describe that artefact – for `winget install --manifest`.
  No public WinGet submission.
- **Linux:** a `.deb` (`/opt/mydex`, `/usr/bin/mydex`, desktop entry, icons and AppStream from
  `linux/packaging`, dependencies computed with `dpkg-shlibdeps`) and an AppImage from the same
  bundle, built on Ubuntu 22.04 (glibc 2.35) as the oldest supported system. A signed APT
  repository (suite `stable`, component `main`, `Signed-By`) is built by a script; hosting it is
  up to the owner.
- **macOS:** a DMG with `myDex.app` and an `/Applications` link; the universal binary is named
  as such. Signing with hardened runtime, notarization and stapling when all Apple secrets are
  set.
- **Signing is all or nothing per platform.** Partly configured secrets fail the build; without
  secrets packages are named `…-unsigned` and the release notes say so.
- **Personal data is never part of a package** – it lives in the user profile, so upgrades keep
  it and uninstalling does not delete it.
- **Tested by installing:** `.github/workflows/packages.yml` installs, starts, upgrades and
  removes the packages on fresh runners for every release and for pull requests touching
  packaging.

## Consequences
- The identities (UpgradeCode, package ID, bundle ID, app ID) must never change.
- An APT repository with history needs a place to live; the release attaches a signed snapshot.
