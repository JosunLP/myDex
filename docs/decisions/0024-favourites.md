# 0024 – Favourites

Status: accepted

## Context
Users want to mark Pokémon they like. Catches belong to a game (ADR 0004), a favourite does not.

## Decision
- A favourite is a field of the collection entry in the **global scope** (`favoriteKey`), so it is
  the same in every game and needs no new kind of record.
- Backup and sync carry it without a change of their format: the JSON key `favorite` is written
  only when it is set.

## Consequences
- App versions before 1.5 ignore the field. If such a version changes the **same** entry – seen or
  caught in the International list – and syncs, the favourite is lost. The release notes say so;
  a separate record type would have been skipped by older versions altogether.
