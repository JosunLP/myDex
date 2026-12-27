import 'package:mydex_domain/mydex_domain.dart';

import 'catalog_details.dart';
import 'catalog_snapshot.dart';
import 'national_dex.dart';

/// Answers detail queries for the International Pokédex (ADR 0016) and
/// passes everything else to the game data.
///
/// - Learnsets: the newest core-series learnset (with level-up moves),
///   otherwise the newest game with any learnset.
/// - Moves: the newest confirmed values.
/// - Locations: locations are game-specific; the International Pokédex
///   lists all of them, encounters are read per game
///   ([encounterVersionsOf], [encounterVersionsAt]).
class NationalCatalogDetails implements CatalogDetails {
  NationalCatalogDetails(this.inner, this.catalog);

  final CatalogDetails inner;
  final CatalogSnapshot catalog;

  static bool _isNationalGroup(VersionGroupId g) =>
      g == NationalDex.versionGroupId;

  Map<FormId, VersionGroupId>? _newestLearnsets;
  final _newestMoves = <MoveId, MoveGameProfile?>{};
  List<LocationId>? _allLocations;
  bool? _anyEncounters;

  @override
  CatalogSourceInfo get source => inner.source;

  /// Version group the International Pokédex takes the learnset of [form]
  /// from; `null` if no game has one.
  VersionGroupId? learnsetSource(FormId form) => newestLearnsetGroups()[form];

  @override
  Map<FormId, VersionGroupId> newestLearnsetGroups() =>
      _newestLearnsets ??= inner.newestLearnsetGroups();

  @override
  List<LearnsetEntry> learnset(FormId form, VersionGroupId group) {
    if (!_isNationalGroup(group)) return inner.learnset(form, group);
    final source = learnsetSource(form);
    return source == null ? const [] : inner.learnset(form, source);
  }

  @override
  MoveGameProfile? moveProfile(MoveId move, VersionGroupId group) {
    if (!_isNationalGroup(group)) return inner.moveProfile(move, group);
    return _newestMoves.putIfAbsent(move, () {
      // Newest confirmed values; gaps only when nothing is confirmed.
      final history = inner.moveHistory(move);
      for (final (_, profile) in history.reversed) {
        if (profile.availability == DataAvailability.confirmedAvailable) {
          return profile;
        }
      }
      return history.lastOrNull?.$2;
    });
  }

  @override
  List<(VersionGroupId, MoveGameProfile)> moveHistory(MoveId move) =>
      inner.moveHistory(move);

  @override
  List<MoveLearner> learnersOf(MoveId move, VersionGroupId group) {
    if (!_isNationalGroup(group)) return inner.learnersOf(move, group);
    final newest = newestLearnsetGroups();
    return [
      for (final MapEntry(key: g, value: learners) in learnersByGroup(
        move,
      ).entries)
        for (final l in learners)
          if (newest[l.form] == g) l,
    ];
  }

  @override
  Map<VersionGroupId, List<MoveLearner>> learnersByGroup(MoveId move) =>
      inner.learnersByGroup(move);

  @override
  List<Encounter> encountersOf(FormId form, GameVersionId version) =>
      NationalDex.isNational(version)
      ? const []
      : inner.encountersOf(form, version);

  @override
  List<Encounter> encountersAt(LocationId location, GameVersionId version) =>
      NationalDex.isNational(version)
      ? const []
      : inner.encountersAt(location, version);

  @override
  List<LocationId> locationsWithEncounters(GameVersionId version) {
    if (!NationalDex.isNational(version)) {
      return inner.locationsWithEncounters(version);
    }
    return _allLocations ??= {
      for (final v in catalog.versions) ...inner.locationsWithEncounters(v.id),
    }.toList();
  }

  @override
  bool hasEncounterData(GameVersionId version) {
    if (!NationalDex.isNational(version)) {
      return inner.hasEncounterData(version);
    }
    return _anyEncounters ??= catalog.versions.any(
      (v) => inner.hasEncounterData(v.id),
    );
  }

  @override
  List<GameVersionId> encounterVersionsOf(FormId form) =>
      _chronological(inner.encounterVersionsOf(form));

  @override
  List<GameVersionId> encounterVersionsAt(LocationId location) =>
      _versionsAt.putIfAbsent(
        location,
        () => _chronological(inner.encounterVersionsAt(location)),
      );

  /// Cached: the query scans the encounter table (keyed by form).
  final _versionsAt = <LocationId, List<GameVersionId>>{};

  /// In the order of the game picker (the snapshot's chronology).
  List<GameVersionId> _chronological(List<GameVersionId> versions) {
    final index = _versionIndex ??= {
      for (final (i, v) in catalog.versions.indexed) v.id: i,
    };
    return [...versions]
      ..sort((a, b) => (index[a] ?? -1).compareTo(index[b] ?? -1));
  }

  Map<GameVersionId, int>? _versionIndex;

  @override
  List<DexEntry> dexEntries(SpeciesId species) => inner.dexEntries(species);

  @override
  List<GameDescription> moveDescriptions(MoveId move) =>
      inner.moveDescriptions(move);

  @override
  List<GameDescription> abilityDescriptions(AbilityId ability) =>
      inner.abilityDescriptions(ability);

  @override
  List<GameDescription> itemDescriptions(ItemId item) =>
      inner.itemDescriptions(item);

  @override
  List<ItemPrice> itemPrices(ItemId item) => inner.itemPrices(item);

  @override
  List<HeldItem> heldItemsOf(FormId form, GameVersionId version) {
    if (!NationalDex.isNational(version)) {
      return inner.heldItemsOf(form, version);
    }
    final newest = inner.newestHeldItemVersion(form);
    return newest == null ? const [] : inner.heldItemsOf(form, newest);
  }

  @override
  GameVersionId? newestHeldItemVersion(FormId form) =>
      inner.newestHeldItemVersion(form);

  @override
  List<HeldItem> holdersOf(ItemId item, GameVersionId version) =>
      inner.holdersOf(item, version);

  @override
  bool hasHeldItemData(GameVersionId version) =>
      NationalDex.isNational(version) || inner.hasHeldItemData(version);

  @override
  List<(VersionGroupId, MoveId)> machineMoves(ItemId item) =>
      inner.machineMoves(item);

  @override
  MoveMechanics? moveMechanics(MoveId move) => inner.moveMechanics(move);

  @override
  List<FormTrigger> formTriggers(FormId form) => inner.formTriggers(form);

  @override
  List<FormTrigger> formsOfItem(ItemId item) => inner.formsOfItem(item);

  @override
  List<DexEntry> formDexEntries(FormId form) => inner.formDexEntries(form);

  @override
  List<EntityHit> searchEntities(String query, {int limit = 30}) =>
      inner.searchEntities(query, limit: limit);

  @override
  List<CoverageRow> coverage() => inner.coverage();

  @override
  void close() => inner.close();
}

/// Version group whose learnsets apply to [form] in [context]: the game
/// itself, or – in the International Pokédex – the form's source game, so
/// that moves inherited from pre-evolutions come from the same game.
/// `null` in the International Pokédex when the form has no learnset in any
/// game: a data gap, so nothing is inherited from other games either.
VersionGroupId? learnsetGroupOf(
  FormId form,
  GameContext context,
  CatalogDetails details,
) => NationalDex.isNational(context.versionId)
    ? details.newestLearnsetGroups()[form]
    : context.versionGroupId;
