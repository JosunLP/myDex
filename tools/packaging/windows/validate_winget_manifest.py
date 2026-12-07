#!/usr/bin/env python3
"""Validates WinGet manifests against Microsoft's JSON schemas.

    python3 tools/packaging/windows/validate_winget_manifest.py <manifest-dir> <schema-dir>

<schema-dir> holds manifest.{version,installer,defaultLocale}.1.6.0.json from
https://github.com/microsoft/winget-cli/tree/master/schemas/JSON/manifests/v1.6.0
(CI downloads them). On Windows, `winget validate --manifest <dir>` checks
the same and more; CI runs both.
"""
import json
import pathlib
import sys

import jsonschema
import yaml

kinds = {"version": "version", "installer": "installer", "defaultLocale": "defaultLocale"}


def main() -> None:
    manifests, schemas = map(pathlib.Path, sys.argv[1:3])
    seen = set()
    for path in sorted(manifests.glob("*.yaml")):
        doc = yaml.safe_load(path.read_text(encoding="utf-8"))
        kind = doc["ManifestType"]
        schema = json.loads((schemas / f"manifest.{kinds[kind]}.1.6.0.json").read_text())
        jsonschema.validate(doc, schema)
        seen.add(kind)
        print(f"valid: {path.name}")
    missing = set(kinds) - seen
    if missing:
        raise SystemExit(f"missing manifests: {sorted(missing)}")


if __name__ == "__main__":
    main()
