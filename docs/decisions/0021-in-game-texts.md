# 0021 – Texts from the games: Pokédex entries and descriptions

Status: accepted (extends 0008 and 0011, replaces their exclusion of game texts)

## Context
The Pokémon page showed values but not the text a Pokédex is known for, and read-aloud skipped
it. Texts were left out because the rights inventory listed them as open. The project owner
asked for the entries on 2026-12-22, read aloud directly after name and category as in the games.

## Decision
- **Rights:** the texts belong to Nintendo / Game Freak / The Pokémon Company. They are used on
  the project owner's request, who also decided to keep them in the public repository and its
  releases. They are not covered by the MIT License and not quoted in the handbook. The rights inventory lists them
  separately.
- **Scope (catalog schema 7):** Pokédex entries per species and game, descriptions of moves and
  abilities per version group, category (“Mouse Pokémon”), and profile data (height, weight,
  gender ratio, egg groups, egg cycles, catch rate, base friendship, EV yield). Identical texts
  are stored once. Since schema 8 also item descriptions; empty and placeholder texts are dropped.
- **Which Pokédex entry:** the selected game's own, for an expansion its base game's, otherwise
  the **newest existing one**. The International Pokédex always uses the newest. An entry in the
  data language wins over a newer one that is not translated. The page names the source game and
  says when the selected game has no entry of its own; all entries can be expanded.
- **Which description:** the newest one that is not newer than the selected game, because it
  explains the rules of that game; before the first one, the earliest.
- **Forms:** most entries belong to a species; pages of other forms say so. Since schema 8 the
  entries the source has for single forms (English only) are shown on the page of that form.
- **Cleaning (`game_text.dart`):** the source keeps the line and page breaks of the game screens.
  The pipeline removes them, soft hyphens and Japanese reading aids. Whether a hyphen at a line
  break belongs to the word is decided by the vocabulary of all texts of that language. Nothing is
  reworded or translated. A text shared by many moves or abilities (“This move can't be used”) is
  a placeholder and dropped.
- **Read-aloud:** name and category, then the entry, then number, availability, types, abilities
  and evolutions. The voice speaks the app language, so an entry without a translation into it is
  shown but not read.
- **Current-only values:** the source has catch rate, friendship, egg cycles and EV yield without
  history. They appear only in the International Pokédex, never as a fact about an older game.

## Consequences
- The compressed catalog grows from about 5 MB to 13 MB.
- Schema 6 → 7: apps up to 1.3 reject newer catalog updates and keep their catalog.
- The pipeline and the tests fail if a species lacks a category, the tests also if one lacks an
  entry in a UI language.
- Some retro-game texts lost spaces in the source (“Umgebungzu”). Only safe cases are repaired;
  the newest entries are not affected in German.
