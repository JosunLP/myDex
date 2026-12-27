# Data gaps

<Status kind="gap" />

myDex never pretends to know something it does not.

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

[Coverage per game](./coverage) lists every game. In the app, More → **Data and coverage** shows
the same numbers for the catalog you have installed, with its revision and source.

## Known gaps

What the source does not have yet, myDex cannot show. These are the larger ones:

| Topic | What is missing |
|---|---|
| Which Pokémon exist in a game | Nothing – answered for every form in every game |
| Locations | Brilliant Diamond/Shining Pearl, Legends: Arceus, Scarlet/Violet, Legends: Z-A, Champions |
| Held items | Recorded only for the games of Generation 3 to 7, not for Let's Go |
| Item prices | Recorded only for a handful of items, mostly Poké Balls |
| Pokédex entries | Colosseum, XD and Champions have none of their own |
| Entries of forms | Only some forms, and only in English |
| Event distributions | Dates and codes are not in the source |

::: details What about Pokémon Pokopia?
Pokopia is **not** in the app. PokéAPI, the source of the catalog, has no data for it: no
Pokémon list, no items, no images. myDex does not fill such a hole with guesses. Once the source
adds the game, it can be imported like any other.
:::

Rules and known gaps: [ADR 0005](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0005-availability-states.md)
and [ADR 0008](https://github.com/JosunLP/myDex/blob/main/docs/decisions/0008-data-source-and-derivation-rules.md).
