# 0017 – Regional Pokédexes per game

Status: accepted (extends 0004 and 0008)

## Context
Until now the Dex of a game listed every form that is not confirmed unavailable there, sorted
and numbered by national number. Users noticed that this is not the Pokédex of the game: it
also contains Pokémon that only come into the game via HOME (80 in Sword/Shield, 337 in
Brilliant Diamond/Shining Pearl, 69 in Scarlet/Violet), and it uses the wrong order and numbers
(Pikachu is #074 in Paldea, not #025). Games with several Pokédexes (X/Y: Central, Coastal and
Mountain Kalos; Sun/Moon: Alola and the islands; Scarlet/Violet: Paldea, Kitakami, Blueberry)
could not be shown at all.

## Decision
- **Catalog (schema 6):** the pipeline takes `pokedexes`, `pokedex_prose`,
  `pokedex_version_groups` and `pokemon_dex_numbers` from the source and stores
  `pokedex`, `pokedex_version_group` (order per game) and `pokedex_entry` (species → number).
  The national Pokédex is not stored; it is the International Pokédex (ADR 0016).
- **Order per game:** the source order. Expansions list their own Pokédex first, then those of
  the base game – but never one of a later expansion (the Teal Mask has no Blueberry Pokédex,
  the Isle of Armor no Crown Tundra Pokédex).
- **Names:** Pokédexes that only differ from their region by edition ("Original Johto",
  "Updated Hoenn", "Extended Sinnoh", "Let's Go Kanto") take the localized region name, since a
  game only ever has one of them. Island Pokédexes lose the edition word ("Melemele"). All
  others keep their source names (e.g. "Kalos-Küste", "Blaubeer-Akademie").
- **App:** in a game the Dex shows its first regional Pokédex by default, in its order and with
  three-digit regional numbers. Chips switch between the game's Pokédexes and "All in game"
  (the previous list by national number). The choice is remembered per game
  (`AppSettings.dexScopes`). The Pokémon page shows the national number and the regional
  numbers of the selected game. Games without a regional Pokédex (Colosseum, XD) and the
  International Pokédex show no chips.
- Species of a regional Pokédex are listed with all their forms that are not confirmed
  unavailable, as before; the pipeline warns if a species of a game's Pokédex has no such form.

## Consequences
- Catalog schema 5 → 6: the bundled pack of the new app replaces the old one. Signed catalog
  updates built from now on have schema 6; apps up to 1.1 reject them by their schema check and
  keep their catalog.
- Collection progress, team pickers and the global checklist keep using every Pokémon of the
  game; only the Dex list follows the chosen Pokédex.
- Pokédex entries (flavour texts) were out of scope here; they came with ADR 0021.
