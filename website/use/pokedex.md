# International and regional Dex

myDex has two independent switches: **which data** you see (the International Pokédex or one
game) and, inside a game, **which list** you browse (one of the game's regional Pokédexes or
everything in the game).

<DexCompare />

## The International Pokédex

- Every Pokémon and form, sorted by national number.
- Values come from the **newest game that has them**. Types and base stats, abilities and the
  learnset are chosen separately, so they can come from different games; the page header names
  the game of the types and base stats.
- Evolutions use their newest conditions, moves the newest core-series learnset.
- Your collection here is the cross-game list (“International” in Collection).

Use it to look things up. When you play a specific game, switch to it – older games often
differ in types, stats and moves.

## A game

After choosing a game, every rule-dependent value follows that game: type chart, stats,
abilities, moves and their power, locations, evolution conditions and the team check.
Pokémon that are confirmed not to exist in the game are hidden; for Pokémon without research
data you see a [data gap](./data-gaps) instead.

## Pokédex entry and profile

Under the name myDex shows the Pokémon's category, below it the **Pokédex entry**: the text of
the selected game, in the International Pokédex the newest one. If your game has no text for the
Pokémon, you see the **newest existing entry** and a note about it. The label always names the
game the text comes from; **Entries from all games** opens the others.

- **Read aloud** (speaker next to the name) works like the Pokédex in the games: name and
  category, then the entry, then number, types, abilities and evolutions.
- Entries exist per species. For other forms, such as Alolan Raichu, a note says that the text
  may describe a different form.
- The **profile** lists height, weight, gender ratio and egg groups. Catch rate, friendship, egg
  cycles and EV yield are known only with their current values, so they appear only in the
  International Pokédex.
- Moves and abilities have their description on their own pages, also matching the game.

## Regional Pokédexes

A regional Pokédex is the game's own list with its own numbers – Pikachu is #0025 nationally
but #074 in Paldea. It changes **the list and the number**, never the values. The Pokémon page
shows both numbers.

- Several Pokédexes per game appear as chips (e.g. Central, Coastal and Mountain Kalos in X/Y).
- **All in game** shows every Pokémon you can have in the game, also via trade or transfer
  (for example HOME-only Pokémon), sorted by national number.
- The choice is remembered per game.

Background: [ADR 0016](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0016-international-pokedex.md),
[ADR 0017](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0017-regional-pokedexes.md)
and [ADR 0021](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0021-in-game-texts.md).
