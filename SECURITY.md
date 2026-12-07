# Security policy

## Reporting a vulnerability

Please report vulnerabilities **privately** through GitHub's private vulnerability reporting:
[Report a vulnerability](https://github.com/JosunLP/myDex/security/advisories/new). Only the
maintainer sees the report; you get an answer in the advisory thread, and the fix is coordinated
there before anything is published.

If that form is not available to you, open a public issue that only says you have a security
report and asks for a private channel – **without any details** – and the maintainer will reply
with one.

Please do not include real backups, sync passwords or access keys in a report; a description of
how to reproduce the problem is enough.

## Particularly relevant

- Sync server (`tools/sync_server`): authentication, account separation, input validation.
- Sync encryption and backups: PBKDF2-HMAC-SHA256, AES-256-GCM, import.
- Catalog installation and updates: checksums, integrity checks, Ed25519 signatures.
- Stream overlay: the local server on `127.0.0.1` (host check, methods, content).
- Desktop packages and their signing (`tools/packaging`, `.github/workflows/packages.yml`).

## Supported versions

Only the latest published release receives fixes. Release packages are verified with the
`SHA256SUMS` file of the release; see the [handbook](https://josunlp.github.io/myDex/install/).
