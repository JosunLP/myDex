# Conflict copies

A **conflict copy** (German: „Konfliktkopie“) appears when two devices changed the same team or
filter preset before they synced with each other. myDex never silently overwrites one version
with the other.

## What happens

1. Device A and device B both edit the team “Rain team” while offline (or between syncs).
2. A syncs first – its version is now on the server.
3. B syncs and notices that the team changed on the server since B last saw it.
4. B keeps **both**: the server version under the original name and its own version as a copy
   marked **conflict**. The copy then syncs to all devices like any other team.

For **collection marks** there are no copies: each mark is small and independent, so the newer
change wins. **Deletions** are synced too: deleting a team on one device deletes it on the
others – unless another device changed it meanwhile; then the changed version is kept.

## What to do with a copy

Open both versions in Teams, keep what you want in one of them and delete the other. The
deletion syncs to your other devices. Nothing is lost until you delete it.

::: tip Avoid conflicts
Switch on **Sync automatically** on all devices. A conflict can happen whenever a device
changes a team before it has received the other device's change to it – offline, or within the
roughly one minute until the next automatic sync. Automatic sync makes that window short;
opening the app and waiting a moment before editing on a second device avoids it.
:::

Technical background: revisions, tombstones and conflict resolution in
[ADR 0012](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0012-sync.md).
