# 0018 – Stream overlay for OBS

Status: accepted

## Context
Streamers asked whether myDex can show "the current team" in OBS, like PokéLink. PokéLink reads
the team from an emulator's memory. myDex has no access to a game: Switch games cannot be read
at all, and the app is offline-first (ADR 0003, Android without internet permission). What the
app does have are teams (ADR 0009), which can already be synced from a phone to a computer
(ADR 0012, end-to-end encrypted).

## Decision
- **A local web server in the desktop app** (Linux, macOS, Windows), off by default and switched
  on under More → Stream overlay. OBS embeds its page as a browser source.
- **Only this computer:** it binds to `127.0.0.1`, answers only requests whose `Host` is
  `127.0.0.1:<port>` or `localhost:<port>` (no DNS rebinding from websites), accepts only
  `GET`/`HEAD` and serves exactly three things: the page, `team.json` and sprites from the media
  pack. The page loads nothing from the internet (strict Content Security Policy).
- **Content:** the chosen team or, by default, the most recently edited one; per member the
  nickname or name in the data language, level, types and the game's sprite (shiny if set).
  The content is computed on every request, so edits – including ones arriving via sync from a
  phone – appear on the next poll (once per second); the page only redraws when the content's
  revision changes.
- **Display options** as URL parameters (`layout`, `names`, `levels`, `types`, `empty`, `title`,
  `size`, `theme`); the settings page builds the URL for the most common ones.
- **Port** 47474 by default, configurable (1024–65535). macOS needs the
  `com.apple.security.network.server` entitlement for this.
- The sync server cannot render the overlay: it only holds encrypted records (ADR 0014).

## Consequences
- No live reading from the game: the team is maintained in myDex. The page says so.
- Phones do not run the server (OBS runs on a computer; the Android default edition has no
  network permission). Phone → computer goes through sync.
- The server is read-only and local; the privacy policy mentions it.
