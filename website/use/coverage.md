---
aside: false
---

# Coverage per game

How much the catalog knows about each game. The numbers are written by the
[data pipeline](../develop/data-pipeline) together with the catalog, not by hand.

<CoverageTable />

## Reading the table

- **Pokémon and forms** – confirmed to exist in the game, including those only available by trade
  or transfer. For every other form it is confirmed that the game does not have it.
- **Learnset entries** – one entry is one way for one Pokémon to learn one move.
- **Encounters** – places in the wild, gifts and in-game trades.
- **Pokédex entries** – species with a text of this game. Without one, the app shows the newest
  text of another game and says so.
- **as base game** – an expansion that uses the data of its base game.
- **Data gap** – the source has nothing. It does **not** mean there is nothing in the game; see
  [Data gaps](./data-gaps).
