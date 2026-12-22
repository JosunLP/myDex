# Data gaps

<Status kind="gap" /> myDex never pretends to know something it does not.

The catalog comes from a pinned snapshot of PokéAPI. For some games and Pokémon it has no
research data – for example no encounter data for a newer game yet. myDex therefore separates
five states instead of a simple yes or no:

| State | Meaning |
|---|---|
| Confirmed available | In the game, with data – shown as a fact |
| Confirmed unavailable | Confirmed absent – hidden in the game's Dex |
| Not applicable | The question does not arise in this game (e.g. a mechanic it does not have) |
| Unknown | The source says nothing about it – shown as a data gap |
| Not researched | Known to be missing in the source – shown as a data gap |

Only the first three are presented as facts; the last two are always marked **Data gap**
(German: „Datenlücke“).

A **data gap never means a Pokémon is missing** from the game. Locations show “no encounter
data” rather than “not catchable”, and team checks report “insufficient data” instead of
“invalid”.

## How complete is my game?

More → **Data and coverage** shows, for each game, how many Pokémon, moves, encounters and
Pokédex entries the catalog has. The same page shows the catalog revision and the source.

Rules and known gaps: [ADR 0005](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0005-availability-states.md)
and [ADR 0008](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0008-data-source-and-derivation-rules.md).
