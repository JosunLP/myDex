# 0023 – Items, move mechanics and form triggers

Status: accepted (extends 0008 and 0021)

## Context
The catalog knew items only as names: for machines and evolution conditions. Moves had values and
a description but not what they do in numbers. Forms did not say how they come about.

## Decision
Catalog schema 8 adds:

| Table | Content | Per game |
|---|---|---|
| `item.category`, item descriptions | Pocket and text | text per version group |
| `item_price` | Purchase and selling price | yes |
| `held_item` | Items of wild Pokémon with their chance | per version |
| `move_mechanics` | Target, flags, status effect, hits, recoil, critical hits, stat changes | **no** |
| `form_trigger` | Item, move, ability or mechanic that causes a form | no |
| `form_dex_entry` | Pokédex entries of single forms | per version |

- Facts without history (`move_mechanics`) are labelled “as in the newest games”. Unlike the
  values in ADR 0021 they are shown in every game, because a move page without them would hide
  more than the label explains.
- Missing prices and held items are shown as “not recorded” or as a data gap, never as “not for
  sale” or “holds nothing”. Exception: the source records the game and lists nothing for this
  Pokémon.
- Effect texts written for PokéAPI stay excluded; their rights are not reviewed.

## Consequences
- Schema 7 → 8: apps up to 1.4 reject newer catalog updates and keep their catalog.
- The pack grows from about 13 MB to 17 MB.
