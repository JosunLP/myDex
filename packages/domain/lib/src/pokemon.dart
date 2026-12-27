import 'package:meta/meta.dart';

import 'availability.dart';
import 'ids.dart';
import 'localized_text.dart';
import 'pokemon_type.dart';
import 'stats.dart';

/// Basic species with its national number.
@immutable
class Species {
  const Species({
    required this.id,
    required this.nationalNumber,
    required this.name,
    this.aliases = const [],
    this.hatchable = false,
    this.generation = 0,
    this.mythical = false,
    this.legendary = false,
    this.genus = const LocalizedText({}),
    this.genderRate,
    this.captureRate,
    this.baseFriendship,
    this.hatchCycles,
    this.experience,
    this.eggGroups = const [],
  });

  factory Species.fromJson(Map<String, Object?> j) => Species(
    id: SpeciesId(j['id']! as String),
    nationalNumber: j['national']! as int,
    name: LocalizedText.fromJson(j['name']! as Map<String, Object?>),
    aliases: [...?(j['aliases'] as List<Object?>?)?.cast<String>()],
  );

  final SpeciesId id;
  final int nationalNumber;
  final LocalizedText name;

  /// Alternative spellings for search.
  final List<String> aliases;

  /// Whether its evolution family can lay eggs (babies like Pichu included;
  /// not for families made only of "undiscovered" or Ditto).
  final bool hatchable;

  /// Generation of introduction (0 = unknown).
  final int generation;

  /// Mythical Pokémon (e.g. Mew, Celebi): usually only obtainable through
  /// event distributions.
  final bool mythical;
  final bool legendary;

  /// Category as shown in the Pokédex (e.g. "Mouse Pokémon"); empty if the
  /// source has none.
  final LocalizedText genus;

  /// Chance of being female in eighths, [genderless] without a gender;
  /// `null` = unknown.
  final int? genderRate;
  static const genderless = -1;

  /// Current values; the source has no history of them.
  final int? captureRate;
  final int? baseFriendship;

  /// Egg cycles until hatching.
  final int? hatchCycles;

  /// Experience points needed for level 100.
  final int? experience;
  final List<LocalizedText> eggGroups;
}

@immutable
class Ability {
  const Ability({required this.id, required this.name});

  factory Ability.fromJson(Map<String, Object?> j) => Ability(
    id: AbilityId(j['id']! as String),
    name: LocalizedText.fromJson(j['name']! as Map<String, Object?>),
  );

  final AbilityId id;
  final LocalizedText name;
}

@immutable
class AbilitySlot {
  const AbilitySlot(this.abilityId, {this.hidden = false});

  factory AbilitySlot.fromJson(Map<String, Object?> j) => AbilitySlot(
    AbilityId(j['id']! as String),
    hidden: (j['hidden'] as bool?) ?? false,
  );

  final AbilityId abilityId;
  final bool hidden;
}

/// Properties of a form within a version group.
@immutable
class FormGameProfile {
  const FormGameProfile({
    required this.availability,
    this.types = const [],
    this.baseStats,
    this.abilities = const [],
  });

  factory FormGameProfile.fromJson(Map<String, Object?> j) => FormGameProfile(
    availability: DataAvailability.parse(j['availability']! as String),
    types: [
      for (final t in (j['types'] as List<Object?>?) ?? const <Object?>[])
        PokemonType.parse(t! as String),
    ],
    baseStats: j['stats'] == null
        ? null
        : BaseStats.fromJson(j['stats']! as Map<String, Object?>),
    abilities: [
      for (final a in (j['abilities'] as List<Object?>?) ?? const <Object?>[])
        AbilitySlot.fromJson(a! as Map<String, Object?>),
    ],
  );

  /// Whether the form exists in this version group.
  final DataAvailability availability;
  final List<PokemonType> types;
  final BaseStats? baseStats;
  final List<AbilitySlot> abilities;

  static const notResearched = FormGameProfile(
    availability: DataAvailability.notResearched,
  );
}

/// Concrete, mechanically relevant appearance of a species.
@immutable
class PokemonForm {
  const PokemonForm({
    required this.id,
    required this.speciesId,
    required this.isDefault,
    required this.profiles,
    this.name,
    this.aliases = const [],
    this.height,
    this.weight,
    this.evYield = const {},
  });

  factory PokemonForm.fromJson(Map<String, Object?> j) => PokemonForm(
    id: FormId(j['id']! as String),
    speciesId: SpeciesId(j['species']! as String),
    isDefault: (j['default'] as bool?) ?? false,
    name: j['name'] == null
        ? null
        : LocalizedText.fromJson(j['name']! as Map<String, Object?>),
    aliases: [...?(j['aliases'] as List<Object?>?)?.cast<String>()],
    profiles: {
      for (final e in (j['profiles']! as Map<String, Object?>).entries)
        VersionGroupId(e.key): FormGameProfile.fromJson(
          e.value! as Map<String, Object?>,
        ),
    },
  );

  final FormId id;
  final SpeciesId speciesId;
  final bool isDefault;

  /// Own display name (e.g. "Alolan Raichu"); otherwise the species name.
  final LocalizedText? name;
  final List<String> aliases;
  final Map<VersionGroupId, FormGameProfile> profiles;

  /// Height in decimetres; `null` if the source has no value.
  final int? height;

  /// Weight in hectograms; `null` if the source has no value or the game
  /// shows none (Gigantamax forms).
  final int? weight;

  /// Effort values gained by defeating this form (current values).
  final Map<Stat, int> evYield;

  /// A missing profile is a data gap – not "unavailable".
  FormGameProfile profileFor(VersionGroupId group) =>
      profiles[group] ?? FormGameProfile.notResearched;
}

/// What turns a Pokémon into a form, e.g. a held Mega Stone.
@immutable
class FormTrigger {
  const FormTrigger(this.form, this.kind, {this.item, this.ability, this.move});

  final FormId form;

  /// Source key: `held-item`, `consumed-item`, `key-item`, `ability`,
  /// `gigantamax-factor` or `move`.
  final String kind;
  final ItemId? item;
  final AbilityId? ability;
  final MoveId? move;
}
