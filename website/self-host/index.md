# Sync two devices

<Status kind="optional" />

myDex is complete without sync. Sync is for keeping your own devices
in step – through a server **you** run.

This guide takes you from nothing to two synced devices. The result you can check: **you mark a
Pokémon as caught on one device, and the other device shows it by itself.**

## What you need

- A machine that is reachable from both devices – a small VPS, a home server or a Raspberry Pi
  (Linux x86-64 for the ready-made package; any platform with the Dart SDK otherwise).
- A domain name with HTTPS in front of the server (the app refuses unencrypted connections
  except to `localhost`).
- On Android the **myDex Sync** edition; the standard edition has no internet permission.

## What gets synced

| Synced | Not synced |
|---|---|
| Collection marks (seen, caught, shiny, favourite) | Settings (language, theme, selected game) |
| Teams | The catalog (every device ships with it) |
| Filter presets | Backups |

Everything is **encrypted on the device** with your sync password before it is sent (AES-256-GCM,
end-to-end). The server only sees opaque records, how many there are and when they change.

## The steps

1. [Run the server](./server) and create an account – you get an access key.
2. [Connect the first device](./devices) with server address, access key and a sync password.
3. Connect the second device with **the same** access key and sync password.
4. Switch on **Sync automatically** on both, or use **Sync now** when you like.
5. Check: mark a Pokémon as caught on device A.
   - **Automatic:** keep the app open in the foreground on device A until it has sent the change
     (a few seconds), and on device B – it shows the catch within about a minute.
   - **Manual:** tap **Sync now** on device A, then on device B.

If two devices change the same team at the same time, both versions are kept – read
[Conflict copies](./conflicts). When something does not work, see
[Troubleshooting](./troubleshooting).
