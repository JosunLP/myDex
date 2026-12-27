# Acceptance on GrapheneOS

Acceptance criterion from the architecture draft: works without Google Play Services, without
mandatory Google login, Play Integrity or push, without unnecessary permissions. The APK
permissions are checked automatically (CI, `tools/ci/check_apk_permissions.sh`); everything else
is accepted per release on a device and recorded here.

UI texts are quoted in English; the app follows the system language.

## Preparation
- Device with current GrapheneOS, **sandboxed Google Play not installed**.
- APKs from the draft release; compare checksums against `SHA256SUMS`.
- For read-aloud: install a TTS engine from F-Droid/Accrescent (e.g. RHVoice) – and test once
  without an engine.

## Steps – edition “myDex” (offline)
| # | Step | Expectation |
|---|---|---|
| 1 | Install via `adb install` or a file manager | Installs without a hint about missing services |
| 2 | App info → Permissions | No permissions; “Network” not present |
| 3 | First start in airplane mode | Red splash with the myDex mark, then the Dex on the “International Pokédex” |
| 4 | Search Pikachu, set the game to Red and to Scarlet | Types/stats change, no error |
| 4a | Search Clefairy in the International Pokédex, open it | Type Fairy, “Data as of …” shows the source game |
| 4b | On Pikachu tap a game under “Locations and how to obtain”, then “Undo” | Switches to the game with its locations, undo returns |
| 4c | Swipe sideways on a Pokémon page, then use the back gesture | Next Pokémon; predictive back shows the list behind |
| 4d | Home screen with themed icons on, long-press the icon | Monochrome myDex icon; round/adaptive shape without clipping |
| 4e | “More” → “Reduce motion” | Transitions and entrances switch off immediately |
| 4f | Set the game to Scarlet | Chips “Paldea”, “Kitakami”, “Blueberry”, “All in game”; Paldea selected, list starts with Sprigatito #001 |
| 4g | Open Pikachu in Scarlet, then the chip “All in game” in the Dex | Header shows “#0025 Paldea #074 Kitakami #021”; the list switches to national numbers (#0001 …) |
| 4h | Close and restart the app | Scarlet still shows “All in game”; X/Y and Colosseum show their own chips / none |
| 4i | Open Pikachu in the International Pokédex, then set the game to Red and to Colosseum | Category and Pokédex entry with the source game; Red shows its own text, Colosseum the newest one with a note |
| 4j | Look at the bottom navigation in German, also with large system text | Every label on one line |
| 4k | Open Charizard, tap through the four tabs, set the game to Red | Page in the type colour; moves and gallery load; stats of Red |
| 4l | Long-press a Pokémon in the list, filter “Favourites only”; open the book icon → type calculator | Heart appears and stays in every game; matchups follow the game |
| 5 | Mark Pikachu as caught, close the app, restart | The mark is kept |
| 6 | Create a team, pick Pokémon and moves | Validation and type analysis appear |
| 7 | Export a backup with a password (choose a location) and import it again | Preview, import succeeds, no storage permission requested |
| 8 | Read-aloud without a TTS engine | Button disabled with a hint |
| 9 | Read-aloud with RHVoice | Name, category and Pokédex entry are spoken first, then the facts; stop works |
| 10 | Set the language to French | UI and names in French |
| 11 | “More” | No “Sync” and no “Stream overlay” entry |
| 12 | Turn on TalkBack, use the Dex and a detail page | All controls labelled and reachable |

## Steps – edition “myDex Sync”
| # | Step | Expectation |
|---|---|---|
| 1 | Install next to “myDex” | Both apps installed side by side |
| 2 | App info → Permissions | Only “Network” |
| 3 | Connect to your own sync server (HTTPS) | “Connected and synced.” |
| 4 | Change a team, sync on a second device | The change arrives |
| 5 | Revoke the network permission in GrapheneOS, change a team | Error “The server cannot be reached”, change stays pending |
| 6 | Grant the permission again, “Sync now” | The change is sent |
| 7 | “More” → “Data status and coverage” → “Check” (with a catalog update on the server) | Catalog is updated or reported as up to date |
| 8 | Sync page: switch on “Sync automatically” here and on the second device; mark a Pokémon as caught on the second device, keep both apps open | The catch arrives within about a minute without tapping anything |
| 9 | Send the app to the background for two minutes, change something on the second device (automatic sync still on there, app open), open the app again | The change arrives right after returning, without tapping anything |
| 10 | “Sync now” | “Everything sent and received” under the last report |

## Log
| Version | Date | Device / GrapheneOS build | Result | Notes |
|---|---|---|---|---|
| | | | | |
