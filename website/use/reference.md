# Reference and comparison

The **book icon** in the Dex opens everything you can look up without starting from a Pokémon.
All pages follow the selected game.

<Cards :items="[
  { icon: 'chart', title: 'Compare Pokémon', text: 'Base stats, types and abilities side by side.', link: '/use/reference#compare-two-pokemon' },
  { icon: 'shield', title: 'Type calculator', text: 'Strengths and weaknesses of every combination.', link: '/use/reference#type-calculator' },
  { icon: 'bag', title: 'Items', text: 'Descriptions, holders, evolutions and machines.', link: '/use/reference#items' },
  { icon: 'book', title: 'Moves and abilities', text: 'Values per game and who has them.', link: '/use/reference#moves-and-abilities' },
  { icon: 'filter', title: 'Natures', text: 'Which stat rises, which one falls.', link: '/use/reference#natures' },
]" />

## Compare two Pokémon

Choose two Pokémon, or start with **Compare with …** at the base stats of a Pokémon. myDex puts
base stats, types and abilities next to each other and marks the higher value. The game selector
applies to both, so you can check whether an old favourite still wins today.

## Type calculator

**Defence** answers what hurts a combination of one or two types and lists the Pokémon with
exactly these types. **Attack** answers what a move of one type is good against.

The chart changed twice: Steel and Dark arrived with Gold and Silver, Fairy with X and Y. Try the
difference with *Ghost*, *Psychic* or *Steel*:

<TypeCalculator />

## Items

Every item of the catalog with its description from your game. Depending on the item the page adds:

- wild Pokémon that **hold it**, with the chance,
- **evolutions** and **forms** it triggers,
- the **move** a machine teaches in each game,
- recorded **prices**. The source knows them only for a few items; a missing game means “not
  recorded”.

## Moves and abilities

Both lists are searchable in every language. The page of a move shows its values in your game,
its history and who learns it; the page of an ability shows its description and who has it, with
hidden abilities marked.

## Natures

A nature raises one stat by 10 % and lowers another by 10 %; five natures change nothing. Filter
by the stat you want to raise. Natures exist since Ruby and Sapphire.
