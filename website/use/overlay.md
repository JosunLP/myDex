# Stream overlay

<Status kind="optional" />

Computers only (Windows, macOS, Linux). Off until you switch it on.

The overlay shows one of your teams as a browser source in OBS or another streaming app.

1. More → **Stream overlay** → switch it on and choose the team (or “most recently edited”).
2. Copy the address it shows (it starts with `http://127.0.0.1:`).
3. In OBS add a **Browser** source with that address.

The page runs only on this computer (`127.0.0.1`) – nothing is reachable from the network. When
you edit the team on this computer, the overlay updates within about two seconds (the editor
saves shortly after you stop typing, and the overlay checks for changes every second). An edit
on your phone first has to reach this computer via [sync](../self-host/) – with **Sync
automatically** within about a minute, as long as the app stays open on the phone until it has
sent the edit (a few seconds) and is open on this computer; otherwise after **Sync now** on both
devices – and then shows up within about two seconds. myDex cannot read the team from the game itself; you keep it up to date in Teams.

Layout, names and more can be adjusted with URL parameters, listed in
[ADR 0018](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0018-stream-overlay.md).
