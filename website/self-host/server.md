# Run the server

The myDex sync server is one process with one SQLite file – no database server, no other
services. Every release contains `mydex-sync-server-<version>-linux-x64.tar.gz`.

## 1. Install

```sh
sudo mkdir -p /opt/mydex-sync
sudo tar -xzf mydex-sync-server-1.3.0-linux-x64.tar.gz -C /opt/mydex-sync --strip-components=1
/opt/mydex-sync/bin/sync_server --help
```

From source instead (needs the Flutter/Dart SDK, see [Contribute](../develop/)):

```sh
dart build cli --target tools/sync_server/bin/sync_server.dart -o build/sync_server
```

## 2. Create an account

```sh
sudo mkdir -p /var/lib/mydex
sudo /opt/mydex-sync/bin/sync_server create-account --db /var/lib/mydex/sync.sqlite --name me
```

The **access key** is printed only this once – keep it for the devices. One account is meant for
one person and all their devices. Further commands: `list-accounts`, `rotate-token --name me`
(new key, the old one stops working) and `delete-account --name me`.

## 3. Run it permanently

`/etc/systemd/system/mydex-sync.service`:

```ini
[Unit]
Description=myDex sync server
After=network.target

[Service]
ExecStart=/opt/mydex-sync/bin/sync_server serve --db /var/lib/mydex/sync.sqlite --port 8787
DynamicUser=yes
StateDirectory=mydex
Restart=on-failure

[Install]
WantedBy=multi-user.target
```

```sh
sudo systemctl enable --now mydex-sync
curl http://127.0.0.1:8787/v1/health
```

The server listens on `127.0.0.1` only.

## 4. HTTPS in front

Put a reverse proxy with a certificate in front, for example Caddy (certificates are automatic):

```text
sync.example.org {
    reverse_proxy 127.0.0.1:8787
}
```

Check from another machine: `curl https://sync.example.org/v1/health` answers with the
protocol version.

## Backups of the server

Back up `/var/lib/mydex/sync.sqlite`, e.g. as root (the service's state directory is not
readable for other users):

```sh
sudo sqlite3 /var/lib/mydex/sync.sqlite ".backup /root/mydex-sync-$(date +%F).sqlite"
```

The contents of the records are encrypted; without the sync password nobody – including you on
the server – can read them. What the server can read is the surrounding metadata: account
names, token hashes, the number of records, their revisions, deletion markers and modification
times, and per record an opaque identifier (a keyed hash – what kind of record it is and its
real ID are part of the encrypted content). One record per account is the exception: the
password check. It holds the key-derivation settings (PBKDF2, iteration count, salt) in plain
text and an encrypted check value – enough for a new device to verify the password, but not
the password or the key itself. Your devices hold the readable data, so a lost server only means connecting again.

Reference: [`tools/sync_server/README.md`](https://github.com/JosunLP/myDex/blob/main/tools/sync_server/README.md),
[ADR 0012](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0012-sync.md).
