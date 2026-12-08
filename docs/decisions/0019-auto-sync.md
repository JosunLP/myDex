# 0019 – Optional automatic sync while the app is active

Status: accepted

## Context
Sync (ADR 0012, 0014) sent local changes a few seconds after they were made, but a device that
was only open – nobody editing – never received changes from other devices until someone
tapped "Sync now". Users with a phone and a computer (and the stream overlay, ADR 0018) expect
the other device to follow by itself (issue #21).

## Decision
- **A scheduler, not a second transport.** `AutoSyncScheduler` (`packages/sync`) only decides
  *when* the existing `SyncClient.sync` runs. Outbox, revisions, tombstones, conflict copies and
  encryption stay exactly as they are.
- **Separately switchable, off by default** for new connections ("Sync automatically"). The
  setting is stored with the connection (`SyncConfig.autoSync`). Connections made with ≤ 1.2
  keep sending automatically after changes as before. Their setting defaults to on, so they also
  get the start, foreground and 60-second triggers below; their request timing changes, what
  they send does not.
  "Sync now" always works, also when automatic sync is off or paused.
- **Triggers:** a local change (5 s debounce, further changes in that window are bundled), app
  start, return to the foreground, and a poll every 60 s while the app is active – also with an
  empty outbox. No polling in the background (`hidden`/`paused`); a lost window focus on
  desktops (`inactive`) is not "background".
- **One run at a time:** triggers during a run are remembered and served by one follow-up run;
  manual and automatic triggers share the running run.
- **Failures:** temporary ones (network, server) back off – 15 s doubling up to 5 min – and local
  changes do not shorten the wait. Errors the user must fix (access key, sync password, address,
  protocol) pause automatic runs until a successful run (e.g. "Sync now") or re-enabling.
- **Connectivity:** there is no network-state plugin (it would add a permission and a
  dependency, and the Android "offline" flavor must stay without internet permission); a
  restored connection is noticed by the next retry, at most 5 minutes later, or at once on
  returning to the app. The scheduler has `connectivityRestored()` for a later signal source.
- **Status:** the sync page shows last successful sync, waiting changes, errors with the pause
  or the next retry; the desktop sidebar and the More page show the state in words.

## Consequences
- Tests drive the scheduler with simulated time (`fake_async`); an app test checks that an idle
  device receives another device's catch after the interval.
- Nothing runs while the app is closed or in the background on mobile (out of scope of #21).
- Polling causes one small request per minute per open device; the server cost is negligible.
