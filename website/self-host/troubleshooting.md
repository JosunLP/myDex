# Troubleshooting

| Message in the app | Cause | What to do |
|---|---|---|
| Only HTTPS connections are allowed | The address starts with `http://` and is not this device | Put HTTPS in front ([server](./server#_4-https-in-front)) |
| No myDex sync server at this address | Wrong address or path, or the proxy points elsewhere | `curl https://…/v1/health` must answer |
| The access key is not valid | Typo, or the key was rotated | Copy the key again, or `rotate-token` and enter the new one |
| The sync password does not match… | Another password than on your other devices | Use the same one; see [lost password](./devices#the-sync-password) |
| The server cannot be reached | Offline, server down, DNS | Changes are kept. With **Sync automatically** myDex retries by itself; otherwise tap **Sync now** once the connection is back |
| The server uses a different version | App and server versions differ | Update the server and all apps |

**Automatic sync is paused** after an error that needs you (key, password, address). Fix it and
tap **Sync now** – automatic sync continues after the next successful run.

**Changes waiting** stays above zero: the server is not reachable or rejected the request. The
outbox survives restarts; nothing is lost.

**A team appears twice, once marked “conflict”**: see [Conflict copies](./conflicts).

**The Android app has no Sync entry**: the standard edition has no internet permission. Install
the **myDex Sync** edition ([Android](../install/android)).

Server side: `journalctl -u mydex-sync` shows requests and errors. The server never logs
contents – it cannot read them.
