# Questions and problems

## Data

::: details Why does my game show other values than a website?
Websites usually show today's values. myDex shows those of the game you selected. Clefairy, for
example, is Normal up to Generation 5. Switch to the International Pokédex for the newest values.
:::

::: details A Pokémon is missing in the list of my game
Check three things: is a filter active, is a regional Pokédex selected instead of **All in game**,
and does the Pokémon exist in the game at all? Search in the International Pokédex and open the
page; it says whether your game has the Pokémon.
:::

::: details Why are there no locations for Scarlet and Violet?
The source has none yet. That is a [data gap](./data-gaps), not a statement about the game.
:::

::: details The entry is not from my game
Your game has none for this Pokémon, or the source lacks it. myDex then shows the newest existing
one and names the game. Expansions use the entry of their base game.
:::

::: details Where is Pokopia?
The source does not have the game – see [Known gaps](./data-gaps#known-gaps).
:::

::: details I found a wrong value
Open an [issue](https://github.com/JosunLP/myDex/issues/new/choose) with the Pokémon, the game and
the correct value. Errors in the source are best fixed there too, so that everyone benefits.
:::

## App

::: details My marks have disappeared
Marks belong to a list. Check whether another game, or the International Pokédex, is selected.
**All games combined** in the Collection shows every catch. Only favourites apply everywhere.
:::

::: details Read aloud is greyed out
The system has no speech output. See [Read aloud](./accessibility#read-aloud).
:::

::: details The first start takes a moment
myDex unpacks the catalog and the images once after installing or updating. Later starts skip it.
:::

::: details How do I get newer data without a new app version?
Only through your own sync server with [signed catalog updates](../self-host/catalog-updates).
Otherwise new data comes with the next app version.
:::

## Privacy

::: details Does myDex go online?
The standard Android edition cannot: it has no internet permission. The sync edition and the
desktop versions connect only to the server **you** enter, and only when you switch sync on.
:::

::: details I forgot the password of my backup or sync
It cannot be recovered, by design. As long as one device still has your data, create a new backup
there. For sync, see [Troubleshooting](../self-host/troubleshooting).
:::
