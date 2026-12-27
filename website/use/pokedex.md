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

What the page of a single Pokémon shows is described in [The Pokémon page](./pokemon-page).

### Expansions

Expansions such as The Indigo Disk or Mega Dimension are games of their own in the picker, with
their own locations and machines where the source has them. Moves, learnsets and Pokédex entries
are those of the base game.

## Regional Pokédexes

A regional Pokédex is the game's own list with its own numbers – Pikachu is #0025 nationally
but #074 in Paldea. It changes **the list and the number**, never the values. The Pokémon page
shows both numbers.

- Several Pokédexes per game appear as chips (e.g. Central, Coastal and Mountain Kalos in X/Y).
- **All in game** shows every Pokémon you can have in the game, also via trade or transfer
  (for example HOME-only Pokémon), sorted by national number.
- The choice is remembered per game.

Background: [ADR 0016](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0016-international-pokedex.md)
and [ADR 0017](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0017-regional-pokedexes.md).
