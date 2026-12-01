import 'package:meta/meta.dart';

import 'ids.dart';
import 'localized_text.dart';

/// A regional Pokédex of a game with its own numbering (ADR 0017), e.g. the
/// Paldea Pokédex in Scarlet/Violet or Central Kalos in X/Y.
@immutable
class RegionalPokedex {
  RegionalPokedex({
    required this.id,
    required this.name,
    required Map<SpeciesId, int> numbers,
  }) : numbers = Map.unmodifiable(numbers);

  final PokedexId id;
  final LocalizedText name;

  /// Regional number per species. Numbers start at 0 or 1 depending on the
  /// game (Victini is #000 in Black/White).
  final Map<SpeciesId, int> numbers;

  int? numberOf(SpeciesId species) => numbers[species];

  bool contains(SpeciesId species) => numbers.containsKey(species);

  int get size => numbers.length;
}
