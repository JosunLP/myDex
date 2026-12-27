# The Pokémon page

Tap a Pokémon in the list to open its page. It takes the colour of the Pokémon's first type, and
everything sits behind four tabs. Tap through the sketch:

<AppMock caption="A sketch with the newest values of Charizard. The app shows the images of your game." />

## Above the tabs

- **Number, name and category**, the types, and the images of your game.
- The **speaker** reads the entry aloud: name and category, the entry, then number, types,
  abilities and evolutions.
- The **game selector** switches the page to another game without leaving it.
- Round buttons for **seen, caught, shiny and favourite**.
- Arrows for the previous and next Pokémon of the list; at the end of the page a shortcut names
  the next one.

## Info

### Pokédex entry

The text of the selected game; in the International Pokédex the newest one. If your game has no
text for the Pokémon, you see the **newest existing entry** with a note. The label always names
the game, and **Entries from all games** opens the others.

Entries belong to a species. Some other forms, such as Alolan Raichu, have an entry of their own
in the source, so far in English only. Otherwise a note says that the text may describe another
form.

### Base stats

**Base** shows the values of the species and their total. **Min.** and **Max.** show what they
become at level 50 and 100, with the least and the most favourable IVs, EVs and nature. Try it:

<StatCalculator />

The app uses the formula of the selected game. This sketch uses the one valid since Ruby and
Sapphire, for main-series games.

**Compare with …** opens the [comparison](./reference#compare-two-pokemon).

### Type matchups

Grouped by how much damage arrives: very weak (×4), weak, normal, resistant, very resistant and
immune – by the type chart of your game. **Open in the type calculator** lets you change the types.

### Training and breeding

| Section | Content |
|---|---|
| Size | Height and weight |
| Training | Experience and growth rate; catch rate with the chance for a normal Poké Ball at full HP; base friendship; EV yield |
| Breeding | Gender ratio, egg groups, egg cycles |

Catch rate, friendship, egg cycles and EV yield are known only with their **current** values.
They therefore appear only in the International Pokédex, never as a fact about an older game.

### Evolutions, forms and held items

- **Evolutions** with the conditions of your game, for example Magneton by location in older games
  and with a Thunder Stone in newer ones.
- **Forms** as coloured tiles. The page of a form explains how it comes about: an item, a move,
  Mega Evolution or the Gigantamax Factor.
- **Held items** with the chance that a wild one carries them. The source knows them only for
  [some games](./data-gaps#known-gaps).
- **Locations** and other ways to obtain the Pokémon in your game.

## Moves

What the Pokémon learns in your game, by level, machine, egg and tutor. Each row shows type,
damage class, power and accuracy **as in that game**. The page of a move adds:

- its description and how its values changed over the generations,
- **Effect in detail**: target, status effects with their chance, number of hits, recoil or
  healing, critical hits and stat changes,
- the machines that teach it and every Pokémon that learns it.

::: info Current mechanics
“Effect in detail” describes the newest games; the source has no history for it. Power, accuracy
and PP do follow your game.
:::

## Gallery

Normal and shiny images of the games, side by side.

## Teams

The teams the Pokémon is in. Add it to an existing team or start a new one – see
[Collection and teams](./collection-teams#teams).
