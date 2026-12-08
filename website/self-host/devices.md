# Connect devices

## First device

1. More → **Sync** (German: „Synchronisierung“).
2. Enter the **server address** (`https://sync.example.org`) and the **access key**.
3. Choose a **sync password** – at least 8 characters.
4. **Connect.** myDex uploads your data once and shows “Connected”.

## The sync password

The sync password encrypts everything before it leaves the device (PBKDF2 + AES-256-GCM,
[ADR 0014](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0014-sync-end-to-end-encryption.md)).

- Use **the same password on every device** of the account. A different one is refused with
  “The sync password does not match the one used on your other devices.”
- It is never stored or sent – only keys derived from it stay on the device.
- **It cannot be recovered.** If you lose it, start over with a new password. All devices keep
  their data and upload it when they connect again, so first bring them to the same state:
  1. Switch off **Sync automatically** on every device, so that none uploads anything on its own
     while you work through these steps. Tap **Sync now** on every device with changes not sent
     yet (e.g. a team deleted offline), then on **every** device once more so all receive them.
     Resolve any [conflict copies](./conflicts) – that is a change too. Repeat the round over
     all devices until every device in the same round shows **0 sent** in the last report and
     **Everything sent and received** with no error; if any device sent something, the others
     have not received it yet, so do another round. A single sync can stop early (e.g. when
     the app goes to the background); it then shows “Not everything synced yet” instead. Make
     no further edits until step 3 is done.
  2. On one device choose **Delete my data on the server**, then connect again with a new
     password.
  3. On **every other device** choose **Disconnect** and connect again with the same new
     password. Switch **Sync automatically** back on where you want it.

  **Disconnect** discards changes not sent yet. A device that could not sync before the wipe
  uploads its older copy when it connects again – e.g. a team deleted elsewhere comes back.

## Further devices

Same address, same access key, same sync password. Data from the server is merged with what the
device already has.

## Automatic or manual

| | Manual (default) | Sync automatically |
|---|---|---|
| Sends your changes | When you tap **Sync now** | A few seconds after a change, several changes bundled |
| Receives other devices' changes | When you tap **Sync now** | At start, when you return to the app and every minute while it is open |
| When the app is closed or in the background | Nothing | Nothing – it catches up when you open it |

Switch it in More → Sync → **Sync automatically** (German: „Automatisch abgleichen“). The page
shows the last successful sync, how many changes are waiting and any problem that needs you.
Changes made offline wait in an outbox – also across restarts – and are sent once the server is
reachable again.

If the server holds records this device cannot read – usually uploaded by a device still using an
old sync password – the page says how many instead of “Everything sent and received”. Reconnect
that other device with the current password, or start over as described under
[The sync password](#the-sync-password).

When the server is unreachable, automatic sync retries with growing pauses (15 seconds up to
5 minutes). When the access key or the sync password is rejected it **pauses** and asks you to
fix it; **Sync now** tries again.

The desktop sidebar shows the state at a glance: “Sync: automatic”, “Sync: manual”, “Syncing…”
or “Needs attention”.

## Disconnect

**Disconnect** stops syncing on this device; its data stays. **Delete my data on the server**
removes the account's data from the server and disconnects this device. Devices that stay
connected do **not** upload their unchanged data by themselves: disconnect each of them and
connect it again – that sends everything it has.
