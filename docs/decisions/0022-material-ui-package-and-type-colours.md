# 0022 – Material as a package, pages in type colours

Status: accepted

## Context
From Flutter 3.50 on, Material and Cupertino are maintained as the packages `material_ui` and
`cupertino_ui`; the copies inside the SDK no longer receive changes. The design of the app was
neutral: every Pokémon page looked the same, and a long page held everything.

## Decision
- The app imports `material_ui` and `cupertino_ui` instead of the SDK libraries. Imports of both
  must not be mixed: their widgets have different types.
- A Pokémon's page and card take the colour of its first type (`tintedTheme`, `TintedTheme`).
  The text colour on a type colour is chosen by contrast, not by type (`typeStyle`).
- The Pokémon page has four tabs: Info, Moves, Gallery, Teams. A tab a user chose stays chosen
  when they go to the next Pokémon.
- Colour is never the only signal: types carry their name, marks a symbol.
- Type symbols are own drawings or icons of the Material font. No icons, layouts or graphics of
  other apps or of the games are copied.

## Consequences
- Widgets need the colour from their surroundings (`Theme.of`), never a fixed one.
- The accessibility tests cover every tab in light and dark mode, because the background varies.
