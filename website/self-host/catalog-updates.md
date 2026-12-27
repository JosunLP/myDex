# Catalog updates

<Status kind="optional" />

Editions with sync can receive a newer **catalog** (the Pokémon data)
from your sync server between app releases.

Each update is signed with Ed25519; the app checks it against the public key built into the
release and installs it only if the signature is valid. The server cannot slip in anything
unsigned. If no key is built in, catalog updates are off.

On the server: unpack `mydex-catalog-update-<version>.tar.gz` from a release into a directory and
start the server with `serve … --catalog-dir /var/lib/mydex/catalog`. In the app: More →
**Data and coverage** → **Check**.

Background and key handling: [ADR 0015](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0015-catalog-updates.md),
[Packages and releases](../develop/release).
