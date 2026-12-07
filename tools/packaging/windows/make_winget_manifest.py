#!/usr/bin/env python3
"""Writes the WinGet manifests (schema 1.6.0) for one myDex release.

    python3 tools/packaging/windows/make_winget_manifest.py \
        --version 1.3.0 --msi dist/mydex-1.3.0-windows-x64.msi \
        --product-code "$(pwsh tools/packaging/windows/msi_product_code.ps1 -Msi ...)" \
        --url https://github.com/JosunLP/myDex/releases/download/v1.3.0/mydex-1.3.0-windows-x64.msi \
        --out dist/winget

The SHA-256 is computed from the MSI that was actually built, so URL and
checksum always describe the same artefact. Package ID and UpgradeCode are
stable across releases; the ProductCode changes with every build and lets
WinGet find the installed package again (upgrade, uninstall). For a private release, install with
`winget install --manifest <out>/<version>` (see the handbook).
"""
import argparse
import hashlib
import pathlib
import re

PACKAGE_ID = "JosunLP.myDex"
UPGRADE_CODE = "{B7E9B203-2EE0-46FE-8A64-0D4BD7EC4BC4}"
SCHEMA = "1.6.0"
HEADER = "# yaml-language-server: $schema=https://aka.ms/winget-manifest.{kind}.%s.schema.json\n" % SCHEMA


def sha256(path: pathlib.Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest().upper()


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--version", required=True)
    p.add_argument("--msi", required=True, type=pathlib.Path)
    p.add_argument("--url", required=True)
    p.add_argument("--product-code", required=True)
    p.add_argument("--arch", default="x64")
    p.add_argument("--out", required=True, type=pathlib.Path)
    a = p.parse_args()
    if not re.fullmatch(r"\d+\.\d+\.\d+", a.version):
        raise SystemExit(f"version must be X.Y.Z, got {a.version!r}")
    if not re.fullmatch(r"\{[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}\}", a.product_code):
        raise SystemExit(f"product code must be {{GUID}} in upper case, got {a.product_code!r}")
    if not re.match(r"^https?://", a.url):
        raise SystemExit("url must be http(s)")
    digest = sha256(a.msi)
    out = a.out / a.version
    out.mkdir(parents=True, exist_ok=True)

    (out / f"{PACKAGE_ID}.yaml").write_text(
        HEADER.format(kind="version")
        + f"PackageIdentifier: {PACKAGE_ID}\n"
        f"PackageVersion: {a.version}\n"
        "DefaultLocale: en-US\n"
        "ManifestType: version\n"
        f"ManifestVersion: {SCHEMA}\n",
        encoding="utf-8",
    )
    (out / f"{PACKAGE_ID}.installer.yaml").write_text(
        HEADER.format(kind="installer")
        + f"PackageIdentifier: {PACKAGE_ID}\n"
        f"PackageVersion: {a.version}\n"
        "InstallerType: msi\n"
        "Scope: machine\n"
        "UpgradeBehavior: install\n"
        "InstallModes:\n  - interactive\n  - silent\n  - silentWithProgress\n"
        "AppsAndFeaturesEntries:\n"
        f"  - DisplayName: myDex\n    Publisher: The myDex authors\n"
        f"    ProductCode: '{a.product_code}'\n    UpgradeCode: '{UPGRADE_CODE}'\n"
        "Installers:\n"
        f"  - Architecture: {a.arch}\n"
        f"    InstallerUrl: {a.url}\n"
        f"    InstallerSha256: {digest}\n"
        f"    ProductCode: '{a.product_code}'\n"
        "ManifestType: installer\n"
        f"ManifestVersion: {SCHEMA}\n",
        encoding="utf-8",
    )
    (out / f"{PACKAGE_ID}.locale.en-US.yaml").write_text(
        HEADER.format(kind="defaultLocale")
        + f"PackageIdentifier: {PACKAGE_ID}\n"
        f"PackageVersion: {a.version}\n"
        "PackageLocale: en-US\n"
        "Publisher: The myDex authors\n"
        "PublisherUrl: https://github.com/JosunLP\n"
        "PackageName: myDex\n"
        "PackageUrl: https://github.com/JosunLP/myDex\n"
        "License: MIT (code); data and images per source (data/license_inventory)\n"
        "LicenseUrl: https://github.com/JosunLP/myDex/blob/main/LICENSE\n"
        "ShortDescription: Offline Pokémon encyclopedia for every game.\n"
        "Description: >-\n"
        "  Fast, private Pokémon encyclopedia that works completely offline. Unofficial fan\n"
        "  project, not affiliated with Nintendo, Game Freak or The Pokémon Company.\n"
        "Moniker: mydex\n"
        "Tags:\n  - pokedex\n  - offline\n"
        "ManifestType: defaultLocale\n"
        f"ManifestVersion: {SCHEMA}\n",
        encoding="utf-8",
    )
    print(out)


if __name__ == "__main__":
    main()
