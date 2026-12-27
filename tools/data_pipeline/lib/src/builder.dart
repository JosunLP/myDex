import 'dart:convert';
import 'dart:io';

import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_catalog_store/mydex_catalog_store.dart';
import 'package:mydex_domain/mydex_domain.dart';
import 'package:sqlite3/sqlite3.dart';

import 'csv.dart';
import 'game_text.dart';
import 'source.dart';

/// Source language ID → language code in the catalog.
const languageCodes = {
  1: 'ja-Hrkt',
  11: 'ja',
  3: 'ko',
  4: 'zh-Hant',
  12: 'zh-Hans',
  5: 'fr',
  6: 'de',
  7: 'es',
  8: 'it',
  9: 'en',
  13: 'pt',
};

/// Damage class IDs of the source.
const _damageClasses = {
  1: DamageClass.status,
  2: DamageClass.physical,
  3: DamageClass.special,
};

/// Up to Gen 3 the type determined the damage class.
const _physicalTypesGen1to3 = {
  PokemonType.normal,
  PokemonType.fighting,
  PokemonType.flying,
  PokemonType.poison,
  PokemonType.ground,
  PokemonType.rock,
  PokemonType.bug,
  PokemonType.ghost,
  PokemonType.steel,
};

class BuildOptions {
  const BuildOptions({
    required this.revision,
    this.speciesFilter,
    this.rosters = const {},
  });

  final String revision;

  /// Only these species (national numbers) – for small test catalogs.
  final Set<int>? speciesFilter;

  /// Version group → forms (source IDs) in the sprite set extracted from the
  /// game (ADR 0008, rule 5).
  final Map<String, Set<int>> rosters;
}

class BuildReport {
  final problems = <String>[];
  final _warnings = <String>{};
  List<String> get warnings => _warnings.toList();
  void warn(String w) => _warnings.add(w);
  final counts = <String, int>{};

  @override
  String toString() => [
    for (final e in counts.entries) '${e.key}: ${e.value}',
    'Warnings: ${warnings.length}',
    for (final w in warnings.take(30)) '  ⚠ $w',
    if (warnings.length > 30) '  … ${warnings.length - 30} more',
    'Problems: ${problems.length}',
    for (final p in problems.take(50)) '  ✗ $p',
  ].join('\n');
}

class _Group {
  _Group(this.rid, this.id, this.generation, this.order, this.ruleset);
  final int rid;
  final String id;
  final int generation;
  final int order;
  final _Ruleset ruleset;
  final regions = <int>{};
  bool hasData = false;
}

class _Ruleset {
  const _Ruleset(
    this.id,
    this.generation,
    this.era,
    this.formula, {
    required this.abilities,
    required this.heldItems,
    required this.natures,
    this.breeding = false,
  });
  final String id;
  final int generation;
  final TypeChartEra era;
  final StatFormula formula;
  final bool abilities;
  final bool heldItems;
  final bool natures;
  final bool breeding;
  bool get unifiedSpecial => generation == 1;
}

_Ruleset _rulesetFor(String group, int gen) {
  // Known special rules of individual games.
  if (group == 'lets-go-pikachu-lets-go-eevee') {
    return const _Ruleset(
      'lgpe',
      7,
      TypeChartEra.gen6plus,
      StatFormula.modern,
      abilities: false,
      heldItems: false,
      natures: true,
    );
  }
  if (group == 'legends-arceus') {
    return const _Ruleset(
      'pla',
      8,
      TypeChartEra.gen6plus,
      StatFormula.modern,
      abilities: false,
      heldItems: false,
      natures: true,
    );
  }
  final era = gen == 1
      ? TypeChartEra.gen1
      : (gen <= 5 ? TypeChartEra.gen2to5 : TypeChartEra.gen6plus);
  // Games without a day care/breeding get their own ruleset.
  final noBreeding = switch (group) {
    'colosseum' || 'xd' => 'orre',
    'legends-za' || 'mega-dimension' => 'lza',
    'champions' => 'champions',
    _ => null,
  };
  return _Ruleset(
    noBreeding ?? 'gen$gen',
    gen,
    era,
    gen <= 2 ? StatFormula.gen1to2 : StatFormula.modern,
    abilities: gen >= 3,
    heldItems: gen >= 2,
    natures: gen >= 3,
    breeding: noBreeding == null && gen >= 2,
  );
}

/// Builds the catalog from the source tables.
class CatalogBuilder {
  CatalogBuilder(this.t, this.options);

  final SourceTables t;
  final BuildOptions options;
  final report = BuildReport();

  late final Database _db;
  final _groups = <int, _Group>{}; // source VG ID → group
  final _typeKeys = <int, PokemonType>{};
  final _speciesGen = <int, int>{};
  final _speciesIdent = <int, String>{};
  final _formSpecies = <int, int>{};
  final _formIdent = <int, String>{};
  final _formIntroducedOrder = <int, int>{};
  final _defaultForm = <int, int>{}; // species → default form
  final _pokemonFormToPokemon = <int, int>{};
  final _moveGen = <int, int>{};
  final _abilityGen = <int, int>{};
  final _availability = <(int, int), DataAvailability>{}; // (form, VG)
  final _learnsetForms = <int, Set<int>>{}; // VG → forms with learnsets
  final _usedMoves = <int, Set<int>>{}; // VG → moves
  final _items = <int, String>{};

  /// Items whose source texts lost the Pokémon name they are about.
  final _itemsWithoutText = <int>{};
  final _locations = <int, (String, int)>{}; // ID → (identifier, region)
  final _encounterForms = <int, Set<int>>{}; // VG → forms with encounters
  final _encounterEntries = <int, int>{}; // VG → count
  final _dexTexts = <int, int>{}; // VG → species with a Pokédex entry
  final _texts = <String, int>{}; // in-game text → row
  final _regions = <int, String>{};
  final _speciesMythical = <int>{};
  final _formBattleOnly = <int>{};

  BuildReport build(File out) {
    if (out.existsSync()) out.deleteSync();
    _db = sqlite3.open(out.path);
    try {
      _db.execute(
        'PRAGMA journal_mode = OFF; PRAGMA synchronous = OFF; PRAGMA page_size = 4096;',
      );
      _db.execute('BEGIN');
      for (final sql in catalogSchemaSql) {
        _db.execute(sql);
      }
      _meta();
      _games();
      _species();
      _forms();
      _abilities();
      _items_();
      _moves();
      _learnsets();
      _locationsTable();
      _encounters();
      _formProfiles();
      _moveProfiles();
      _machines();
      _evolutions();
      _pokedexes();
      _dexEntries();
      _formDexEntries();
      _heldItems();
      _itemPrices();
      _formTriggers();
      _moveMechanics();
      _descriptions(
        'move',
        'move_flavor_text',
        'move_id',
        only: _moveGen.keys.toSet(),
      );
      _descriptions(
        'ability',
        'ability_flavor_text',
        'ability_id',
        only: _abilityGen.keys.toSet(),
      );
      _descriptions(
        'item',
        'item_flavor_text',
        'item_id',
        only: _items.keys.toSet()..removeAll(_itemsWithoutText),
        // Materials and berries legitimately share one text.
        placeholderThreshold: 1 << 30,
        onlyChanges: true,
      );
      _coverage();
      _searchIndex();
      _db.execute('COMMIT');
      _db.execute('VACUUM');
    } finally {
      _db.close();
    }
    if (report.problems.isEmpty) {
      final snapshot = loadCatalogSnapshot(out.path);
      report.problems.addAll(validateCatalog(snapshot));
    }
    return report;
  }

  bool _speciesIncluded(int species) =>
      options.speciesFilter == null || options.speciesFilter!.contains(species);

  void _insert(String table, List<Object?> values) {
    final placeholders = List.filled(values.length, '?').join(',');
    _db.execute('INSERT INTO $table VALUES ($placeholders)', values);
  }

  void _names(
    String kind,
    String table,
    String idColumn, {
    String nameColumn = 'name',
    Set<int>? only,
  }) {
    final stmt = _db.prepare('INSERT OR REPLACE INTO name VALUES (?, ?, ?, ?)');
    final rows =
        t[table]
            .where(
              (r) =>
                  languageCodes.containsKey(int.parse(r['local_language_id']!)),
            )
            .toList()
          ..sort((a, b) {
            final c = int.parse(
              a[idColumn]!,
            ).compareTo(int.parse(b[idColumn]!));
            return c != 0
                ? c
                : int.parse(
                    a['local_language_id']!,
                  ).compareTo(int.parse(b['local_language_id']!));
          });
    for (final r in rows) {
      final ref = r.integer(idColumn);
      final text = r[nameColumn] ?? '';
      if (text.isEmpty || (only != null && !only.contains(ref))) continue;
      stmt.execute([
        kind,
        ref,
        languageCodes[r.integer('local_language_id')],
        text,
      ]);
    }
    stmt.close();
  }

  void _meta() {
    for (final e in {
      'schemaVersion': '$catalogSchemaVersion',
      'revision': options.revision,
      'source': 'PokéAPI',
      'sourceRepository': pokeApiRepository,
      'sourceRevision': pokeApiCommit,
      'languages': languageCodes.values.join(','),
      'subset': options.speciesFilter == null ? 'false' : 'true',
    }.entries) {
      _insert('meta', [e.key, e.value]);
    }
  }

  void _games() {
    for (final r in t['types']) {
      final id = r.integer('id');
      // Only the 18 battle types; special types like "stellar" (Tera) are left out.
      final type = PokemonType.values
          .where((t) => t.key == r['identifier'])
          .firstOrNull;
      if (id < 10000 && type != null) _typeKeys[id] = type;
    }
    for (final r in t['regions']) {
      _regions[r.integer('id')] = r['identifier']!;
    }
    final rulesets = <String, _Ruleset>{};
    for (final r
        in t['version_groups']
          ..sort((a, b) => a.integer('order').compareTo(b.integer('order')))) {
      final ruleset = _rulesetFor(r['identifier']!, r.integer('generation_id'));
      rulesets[ruleset.id] = ruleset;
      _groups[r.integer('id')] = _Group(
        r.integer('id'),
        r['identifier']!,
        r.integer('generation_id'),
        r.integer('order'),
        ruleset,
      );
    }
    for (final r in t['version_group_regions']) {
      _groups[r.integer('version_group_id')]?.regions.add(
        r.integer('region_id'),
      );
    }
    for (final rs
        in rulesets.values.toList()..sort((a, b) => a.id.compareTo(b.id))) {
      _insert('ruleset', [
        rs.id,
        rs.generation,
        rs.era.key,
        rs.formula.key,
        6,
        rs.abilities ? 1 : 0,
        rs.heldItems ? 1 : 0,
        rs.natures ? 1 : 0,
        rs.unifiedSpecial ? 1 : 0,
        rs.breeding ? 1 : 0,
      ]);
    }
    // Version groups get has_data in _coverage; only created here.
    final versions = [...t['versions']]
      ..sort((a, b) {
        final g = _groups[a.integer('version_group_id')]!.order.compareTo(
          _groups[b.integer('version_group_id')]!.order,
        );
        return g != 0 ? g : a.integer('id').compareTo(b.integer('id'));
      });
    final groupRid = {for (final g in _groups.values) g.id: g.rid};
    for (final v in versions) {
      _insert('version', [
        v.integer('id'),
        v['identifier'],
        v.integer('version_group_id'),
        _baseVersion(v, versions, groupRid),
      ]);
    }
    _names('version', 'version_names', 'version_id');
    // Names of the version groups: version names joined with " / ".
    final versionNames = <int, Map<String, String>>{};
    for (final r in t['version_names']) {
      final lang = languageCodes[r.integer('local_language_id')];
      if (lang != null) {
        versionNames.putIfAbsent(r.integer('version_id'), () => {})[lang] =
            r['name']!;
      }
    }
    for (final g in _groups.values) {
      final members = versions
          .where((v) => v.integer('version_group_id') == g.rid)
          .map((v) => v.integer('id'));
      for (final lang in languageCodes.values) {
        final parts = [for (final m in members) ?versionNames[m]?[lang]];
        if (parts.length == members.length && parts.isNotEmpty) {
          _insert('name', ['version_group', g.rid, lang, parts.join(' / ')]);
        }
      }
    }
  }

  /// The base game's edition of an expansion: `sword` for
  /// `the-isle-of-armor-sword`, or the only one (Legends: Z-A).
  int? _baseVersion(
    Map<String, String> version,
    List<Map<String, String>> versions,
    Map<String, int> groupRid,
  ) {
    final group = _groups[version.integer('version_group_id')]!;
    final base = _expansionBase[group.id];
    if (base == null) return null;
    final editions = [
      for (final v in versions)
        if (v.integer('version_group_id') == groupRid[base]) v,
    ];
    final match = editions.length == 1
        ? editions.single
        : editions
              .where(
                (v) => version['identifier']!.endsWith('-${v['identifier']}'),
              )
              .firstOrNull;
    if (match == null) {
      report.problems.add('Version ${version['identifier']}: no base version');
    }
    return match?.integer('id');
  }

  void _species() {
    final eggGroups = {
      for (final r in t['egg_groups']) r.integer('id'): r['identifier']!,
    };
    final groupsOf = <int, Set<String>>{};
    for (final r in t['pokemon_egg_groups']) {
      groupsOf
          .putIfAbsent(r.integer('species_id'), () => {})
          .add(eggGroups[r.integer('egg_group_id')]!);
    }
    final familyBreeds = <int?, bool>{};
    for (final r in t['pokemon_species']) {
      final groups = groupsOf[r.integer('id')] ?? const <String>{};
      final breeds = groups.any((g) => g != 'no-eggs' && g != 'ditto');
      final chain = r.optInt('evolution_chain_id');
      familyBreeds[chain] = (familyBreeds[chain] ?? false) || breeds;
    }
    final experience = {
      for (final r in t['experience'])
        if (r['level'] == '100')
          r.integer('growth_rate_id'): r.integer('experience'),
    };
    for (final r in t['pokemon_species']) {
      final id = r.integer('id');
      _speciesGen[id] = r.integer('generation_id');
      _speciesIdent[id] = r['identifier']!;
      if (r.flag('is_mythical')) _speciesMythical.add(id);
      if (!_speciesIncluded(id)) continue;
      // Hatchable if a member of the evolution family can lay eggs (babies
      // like Pichu are "undiscovered" themselves but hatch from eggs).
      final hatchable = familyBreeds[r.optInt('evolution_chain_id')] ?? false;
      _insert('species', [
        id,
        r['identifier'],
        id,
        r.integer('generation_id'),
        hatchable ? 1 : 0,
        // Mythical Pokémon are usually only available via events.
        r.flag('is_mythical') ? 1 : 0,
        r.flag('is_legendary') ? 1 : 0,
        r.optInt('gender_rate'),
        r.optInt('capture_rate'),
        r.optInt('base_happiness'),
        r.optInt('hatch_counter'),
        experience[r.optInt('growth_rate_id')],
      ]);
    }
    final included = {
      for (final r in t['pokemon_species'])
        if (_speciesIncluded(r.integer('id'))) r.integer('id'),
    };
    _names(
      'species',
      'pokemon_species_names',
      'pokemon_species_id',
      only: included,
    );
    _names(
      'genus',
      'pokemon_species_names',
      'pokemon_species_id',
      nameColumn: 'genus',
      only: included,
    );
    for (final id in eggGroups.keys.toList()..sort()) {
      _insert('egg_group', [id, eggGroups[id]]);
    }
    _names('egg_group', 'egg_group_prose', 'egg_group_id');
    final memberships =
        [
          for (final r in t['pokemon_egg_groups'])
            if (included.contains(r.integer('species_id')))
              (r.integer('species_id'), r.integer('egg_group_id')),
        ]..sort((a, b) {
          final s = a.$1.compareTo(b.$1);
          return s != 0 ? s : a.$2.compareTo(b.$2);
        });
    for (final (species, group) in memberships) {
      _insert('species_egg_group', [species, group]);
    }
  }

  void _forms() {
    final defaultPokemonForm = <int, Map<String, String>>{};
    for (final f in t['pokemon_forms']) {
      _pokemonFormToPokemon[f.integer('id')] = f.integer('pokemon_id');
      if (f.flag('is_default')) defaultPokemonForm[f.integer('pokemon_id')] = f;
    }
    final ownNames = <int, Map<String, String>>{};
    final formToPokemon = {
      for (final e in defaultPokemonForm.entries) e.value.integer('id'): e.key,
    };
    for (final r in t['pokemon_form_names']) {
      final pokemon = formToPokemon[r.integer('pokemon_form_id')];
      final lang = languageCodes[r.integer('local_language_id')];
      final name = r['pokemon_name'] ?? '';
      if (pokemon != null && lang != null && name.isNotEmpty) {
        ownNames.putIfAbsent(pokemon, () => {})[lang] = name;
      }
    }
    final effort = <int, Map<int, int>>{};
    for (final r in t['pokemon_stats']) {
      effort.putIfAbsent(
        r.integer('pokemon_id'),
        () => {},
      )[r.integer('stat_id')] = r.optInt('effort') ?? 0;
    }
    final pokemon = [...t['pokemon']]
      ..sort((a, b) {
        final s = a.integer('species_id').compareTo(b.integer('species_id'));
        if (s != 0) return s;
        if (a.flag('is_default') != b.flag('is_default')) {
          return a.flag('is_default') ? -1 : 1;
        }
        return a.integer('id').compareTo(b.integer('id'));
      });
    var sort = 0;
    for (final r in pokemon) {
      final id = r.integer('id');
      final species = r.integer('species_id');
      _formSpecies[id] = species;
      _formIdent[id] = r['identifier']!;
      final pf = defaultPokemonForm[id];
      final introduced = pf?.optInt('introduced_in_version_group_id');
      _formIntroducedOrder[id] = introduced == null
          ? 0
          : _groups[introduced]!.order;
      if (r.flag('is_default')) _defaultForm[species] = id;
      if (pf?.flag('is_battle_only') ?? false) _formBattleOnly.add(id);
      if (!_speciesIncluded(species)) continue;
      final names = ownNames[id];
      _insert('form', [
        id,
        r['identifier'],
        species,
        r.flag('is_default') ? 1 : 0,
        names == null ? 0 : 1,
        (pf?.flag('is_battle_only') ?? false) ? 1 : 0,
        sort++,
        _measure(r.optInt('height')),
        // The games show no weight for Gigantamax forms; the source fills in
        // a round number.
        r['identifier']!.endsWith('-gmax')
            ? null
            : _measure(r.optInt('weight')),
        for (var stat = 1; stat <= 6; stat++) effort[id]?[stat] ?? 0,
      ]);
      for (final e in (names ?? const <String, String>{}).entries) {
        _insert('name', ['form', id, e.key, e.value]);
      }
    }
  }

  /// 0 means "no value" in the source.
  static int? _measure(int? value) =>
      value == null || value <= 0 ? null : value;

  void _abilities() {
    final ids = <int>{};
    for (final r in t['abilities']) {
      if (!r.flag('is_main_series')) continue;
      final id = r.integer('id');
      ids.add(id);
      _abilityGen[id] = r.integer('generation_id');
      _insert('ability', [id, r['identifier'], r.integer('generation_id')]);
    }
    _names('ability', 'ability_names', 'ability_id', only: ids);
  }

  void _items_() {
    final pockets = {
      for (final r in t['item_pockets']) r.integer('id'): r['identifier']!,
    };
    final categoryPocket = {
      for (final r in t['item_categories'])
        r.integer('id'): pockets[r.integer('pocket_id')],
    };
    final categories = {
      for (final r in t['item_categories']) r.integer('id'): r['identifier']!,
    };
    final generations = <int, int>{};
    for (final r in t['item_game_indices']) {
      final id = r.integer('item_id');
      generations[id] =
          (generations[id] ?? 0) | (1 << r.integer('generation_id'));
    }
    final seen = <String>{};
    for (final r in [
      ...t['items'],
    ]..sort((a, b) => a.integer('id').compareTo(b.integer('id')))) {
      var ident = r['identifier']!;
      if (!seen.add(ident)) {
        // The source contains duplicate identifiers; the stable ID gets the source ID.
        report.warn('Duplicate item identifier $ident (source ID ${r['id']})');
        ident = '$ident--${r['id']}';
      }
      _items[r.integer('id')] = ident;
      if (categories[r.optInt('category_id')] == 'dynamax-crystals') {
        _itemsWithoutText.add(r.integer('id'));
      }
      _insert('item', [
        r.integer('id'),
        ident,
        categoryPocket[r.optInt('category_id')],
        generations[r.integer('id')] ?? 0,
        categories[r.optInt('category_id')],
      ]);
    }
    _names('item', 'item_names', 'item_id');
    const statKeys = {
      2: 'attack',
      3: 'defense',
      4: 'specialAttack',
      5: 'specialDefense',
      6: 'speed',
    };
    for (final r in [
      ...t['natures'],
    ]..sort((a, b) => a.integer('id').compareTo(b.integer('id')))) {
      final up = r.integer('increased_stat_id');
      final down = r.integer('decreased_stat_id');
      // Neutral natures raise and lower the same stat – i.e. none.
      _insert('nature', [
        r.integer('id'),
        r['identifier'],
        up == down ? null : statKeys[up],
        up == down ? null : statKeys[down],
      ]);
    }
    _names('nature', 'nature_names', 'nature_id');
  }

  void _moves() {
    final ids = <int>{};
    for (final r in t['moves']) {
      final id = r.integer('id');
      if (id >= 10000) {
        continue; // shadow moves (Colosseum/XD) are handled separately
      }
      ids.add(id);
      _moveGen[id] = r.integer('generation_id');
      _insert('move', [id, r['identifier'], r.integer('generation_id')]);
    }
    _names('move', 'move_names', 'move_id', only: ids);
  }

  void _learnsets() {
    final methodKeys = {
      for (final r in t['pokemon_move_methods'])
        r.integer('id'): r['identifier']!,
    };
    final stmt = _db.prepare(
      'INSERT OR IGNORE INTO learnset VALUES (?, ?, ?, ?, ?, ?)',
    );
    final rows = t['pokemon_moves'];
    for (final r in rows) {
      final form = r.integer('pokemon_id');
      final move = r.integer('move_id');
      final group = r.integer('version_group_id');
      final species = _formSpecies[form];
      if (species == null ||
          !_moveGen.containsKey(move) ||
          !_groups.containsKey(group)) {
        continue;
      }
      _learnsetForms.putIfAbsent(group, () => {}).add(form);
      _usedMoves.putIfAbsent(group, () => {}).add(move);
      if (!_speciesIncluded(species)) continue;
      final method = r.integer('pokemon_move_method_id');
      final code = method <= 4 ? method : 100 + method;
      stmt.execute([
        form,
        group,
        code,
        move,
        method == LearnMethodCode.levelUp ? (r.optInt('level') ?? 0) : 0,
        method <= 4 ? null : methodKeys[method],
      ]);
    }
    stmt.close();
    for (final r in t['machines']) {
      final move = r.integer('move_id');
      if (_moveGen.containsKey(move)) {
        _usedMoves
            .putIfAbsent(r.integer('version_group_id'), () => {})
            .add(move);
      }
    }
  }

  /// Value from "past" rows: valid up to and including their generation.
  static T? _past<T>(Iterable<(int, T)> rows, int generation) {
    (int, T)? best;
    for (final row in rows) {
      if (row.$1 >= generation && (best == null || row.$1 < best.$1)) {
        best = row;
      }
    }
    return best?.$2;
  }

  /// Version groups whose learnset data was extracted from the game and is
  /// complete: every species in the game – including those only transferable
  /// via HOME – has entries there. Mythical Pokémon are partly missing (e.g.
  /// Darkrai in Brilliant Diamond/Shining Pearl) and are excluded (ADR 0008).
  static const _completeRosterGroups = {
    'lets-go-pikachu-lets-go-eevee',
    'sword-shield',
    'brilliant-diamond-shining-pearl',
    'legends-arceus',
    'scarlet-violet',
  };

  /// Version groups whose roster is exactly their regional Pokédex.
  static const _dexRosterGroups = {'champions', 'legends-za'};

  /// Expansions contain the base game: what is confirmed there also holds
  /// with the expansion.
  static const _expansionBase = {
    'the-isle-of-armor': 'sword-shield',
    'the-crown-tundra': 'sword-shield',
    'the-teal-mask': 'scarlet-violet',
    'the-indigo-disk': 'scarlet-violet',
    'mega-dimension': 'legends-za',
  };

  /// Rulesets with Mega Evolution (including Primal forms).
  static const _megaRulesets = {'gen6', 'gen7', 'lgpe', 'champions', 'lza'};

  /// Version groups with Gigantamax.
  static const _gmaxGroups = {
    'sword-shield',
    'the-isle-of-armor',
    'the-crown-tundra',
  };

  /// Forms that only exist in certain version groups.
  static const _exclusiveForms = <bool Function(String), Set<String>>{
    _isCosplayPikachu: {'omega-ruby-alpha-sapphire'},
    _isPartnerForm: {'lets-go-pikachu-lets-go-eevee'},
    _isTotemForm: {'sun-moon', 'ultra-sun-ultra-moon'},
  };

  /// Forms the third-generation games lack although the form is older than the
  /// game: each game knows one Deoxys form, Speed only exists in Emerald.
  static const _absentForms = {
    'firered-leafgreen': {'deoxys-speed'},
    'colosseum': {'deoxys-speed'},
    'xd': {'deoxys-speed'},
  };

  static bool _isCosplayPikachu(String id) => const {
    'pikachu-cosplay',
    'pikachu-rock-star',
    'pikachu-belle',
    'pikachu-pop-star',
    'pikachu-phd',
    'pikachu-libre',
  }.contains(id);

  static bool _isPartnerForm(String id) =>
      id == 'pikachu-starter' || id == 'eevee-starter';

  static bool _isTotemForm(String id) => id.contains('-totem');

  /// Availability per (form, version group) according to ADR 0008.
  Map<(int, int), DataAvailability> _derivedAvailability(
    List<int> forms,
    List<_Group> groups,
  ) {
    final dexSpecies = <int, Set<int>>{}; // VG → species in the regional Dex
    final dexes = <int, Set<int>>{};
    for (final r in t['pokemon_dex_numbers']) {
      dexes
          .putIfAbsent(r.integer('pokedex_id'), () => {})
          .add(r.integer('species_id'));
    }
    for (final r in t['pokedex_version_groups']) {
      dexSpecies
          .putIfAbsent(r.integer('version_group_id'), () => {})
          .addAll(dexes[r.integer('pokedex_id')] ?? const {});
    }
    final formsOf = <int, List<int>>{};
    for (final f in forms) {
      formsOf.putIfAbsent(_formSpecies[f]!, () => []).add(f);
    }

    final result = <(int, int), DataAvailability>{};
    final derived = <String, int>{};
    final groupRid = {for (final g in groups) g.id: g.rid};
    for (final g in groups) {
      final baseRid = groupRid[_expansionBase[g.id]];
      final inDex = {
        ...?dexSpecies[g.rid],
        if (baseRid != null) ...?dexSpecies[baseRid],
      };
      final complete =
          _completeRosterGroups.contains(g.id) ||
          _completeRosterGroups.contains(_expansionBase[g.id]);
      final dexRoster =
          _dexRosterGroups.contains(g.id) ||
          _dexRosterGroups.contains(_expansionBase[g.id]);
      final roster =
          options.rosters[g.id] ?? options.rosters[_expansionBase[g.id]];
      for (final MapEntry(key: species, value: speciesForms)
          in formsOf.entries) {
        final state = <int, DataAvailability>{};
        for (final form in speciesForms) {
          if ((_learnsetForms[g.rid]?.contains(form) ?? false) ||
              (_encounterForms[g.rid]?.contains(form) ?? false)) {
            state[form] = DataAvailability.confirmedAvailable;
          } else if (_speciesGen[species]! > g.generation ||
              _formIntroducedOrder[form]! > g.order) {
            state[form] = DataAvailability.confirmedUnavailable;
          } else {
            state[form] = DataAvailability.notResearched;
          }
        }
        // Expansion: inherit confirmed statements of the base game.
        if (baseRid != null) {
          for (final form in speciesForms) {
            final base = result[(form, baseRid)];
            if (state[form] == DataAvailability.notResearched &&
                base != null &&
                base != DataAvailability.notResearched) {
              state[form] = base;
              derived['expansion'] = (derived['expansion'] ?? 0) + 1;
            }
          }
        }
        void set(int form, DataAvailability a, String rule) {
          if (state[form] != DataAvailability.notResearched) return;
          state[form] = a;
          derived[rule] = (derived[rule] ?? 0) + 1;
        }

        for (final f in speciesForms) {
          if (_absentForms[g.id]?.contains(_formIdent[f]) ?? false) {
            set(f, DataAvailability.confirmedUnavailable, 'absent');
          }
          // The game's own sprite set lists every form the game knows.
          if (roster == null) continue;
          set(
            f,
            roster.contains(f)
                ? DataAvailability.confirmedAvailable
                : DataAvailability.confirmedUnavailable,
            'sprites',
          );
        }

        // Species in the regional Dex with only one possible form → that form.
        if (inDex.contains(species)) {
          final candidates = [
            for (final f in speciesForms)
              if (!_formBattleOnly.contains(f) &&
                  state[f] != DataAvailability.confirmedUnavailable)
                f,
          ];
          if (candidates.length == 1) {
            set(candidates.single, DataAvailability.confirmedAvailable, 'dex');
          }
        }
        // Complete roster: species without data and not in the Dex → not in the game.
        final speciesPresent =
            inDex.contains(species) ||
            speciesForms.any(
              (f) => state[f] == DataAvailability.confirmedAvailable,
            );
        if ((complete || dexRoster) &&
            !speciesPresent &&
            !_speciesMythical.contains(species)) {
          for (final f in speciesForms) {
            set(f, DataAvailability.confirmedUnavailable, 'roster');
          }
        }
        // Battle forms without the corresponding game mechanic.
        for (final f in speciesForms) {
          final ident = _formIdent[f]!;
          final mega = ident.contains('-mega') || ident.endsWith('-primal');
          if (mega && !_megaRulesets.contains(g.ruleset.id) ||
              ident.endsWith('-gmax') && !_gmaxGroups.contains(g.id)) {
            set(f, DataAvailability.confirmedUnavailable, 'mechanic');
          }
          for (final MapEntry(key: matches, value: only)
              in _exclusiveForms.entries) {
            if (matches(ident) && !only.contains(g.id)) {
              set(f, DataAvailability.confirmedUnavailable, 'exclusive');
            }
          }
          // Battle forms of a species that is not in the game.
          if (_formBattleOnly.contains(f) &&
              state[_defaultForm[species]] ==
                  DataAvailability.confirmedUnavailable) {
            set(f, DataAvailability.confirmedUnavailable, 'battle');
          }
        }
        for (final e in state.entries) {
          result[(e.key, g.rid)] = e.value;
        }
      }
    }
    for (final e in derived.entries) {
      report.counts['Availability derived (${e.key})'] = e.value;
    }
    return result;
  }

  void _formProfiles() {
    final stats = <int, Map<int, int>>{};
    for (final r in t['pokemon_stats']) {
      stats.putIfAbsent(r.integer('pokemon_id'), () => {})[r.integer(
        'stat_id',
      )] = r.integer(
        'base_stat',
      );
    }
    final pastStats = <(int, int), List<(int, int)>>{};
    for (final r in t['pokemon_stats_past']) {
      pastStats
          .putIfAbsent((
            r.integer('pokemon_id'),
            r.integer('stat_id'),
          ), () => [])
          .add((r.integer('generation_id'), r.integer('base_stat')));
    }
    final types = <int, List<(int, int)>>{};
    for (final r in t['pokemon_types']) {
      types.putIfAbsent(r.integer('pokemon_id'), () => []).add((
        r.integer('slot'),
        r.integer('type_id'),
      ));
    }
    final pastTypes = <int, Map<int, List<(int, int)>>>{};
    for (final r in t['pokemon_types_past']) {
      pastTypes
          .putIfAbsent(r.integer('pokemon_id'), () => {})
          .putIfAbsent(r.integer('generation_id'), () => [])
          .add((r.integer('slot'), r.integer('type_id')));
    }
    final abilities = <int, Map<int, int>>{};
    for (final r in t['pokemon_abilities']) {
      abilities.putIfAbsent(r.integer('pokemon_id'), () => {})[r.integer(
        'slot',
      )] = r.integer(
        'ability_id',
      );
    }
    final pastAbilities = <(int, int), List<(int, int?)>>{};
    for (final r in t['pokemon_abilities_past']) {
      pastAbilities
          .putIfAbsent((r.integer('pokemon_id'), r.integer('slot')), () => [])
          .add((r.integer('generation_id'), r.optInt('ability_id')));
    }

    final stmt = _db.prepare(
      'INSERT INTO form_profile VALUES (${List.filled(15, '?').join(',')})',
    );
    final forms =
        _formSpecies.keys
            .where((f) => _speciesIncluded(_formSpecies[f]!))
            .toList()
          ..sort();
    final groups = _groups.values.toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    final derived = _derivedAvailability(forms, groups);
    for (final form in forms) {
      for (final g in groups) {
        final availability = derived[(form, g.rid)]!;
        _availability[(form, g.rid)] = availability;
        if (availability == DataAvailability.confirmedUnavailable) {
          stmt.execute([
            form,
            g.rid,
            availability.key,
            ...List.filled(12, null),
          ]);
          continue;
        }
        final gen = g.generation;
        // Typen
        final past = pastTypes[form];
        List<(int, int)>? typeRows;
        if (past != null) {
          final gens = past.keys.where((k) => k >= gen).toList()..sort();
          if (gens.isNotEmpty) typeRows = past[gens.first];
        }
        typeRows = [...(typeRows ?? types[form] ?? const [])]
          ..sort((a, b) => a.$1.compareTo(b.$1));
        final typeKeys = [for (final r in typeRows) _typeKeys[r.$2]?.key];
        // Basiswerte
        int stat(int id) =>
            _past(pastStats[(form, id)] ?? const [], gen) ??
            stats[form]?[id] ??
            -1;
        final special = g.ruleset.unifiedSpecial
            ? _past(pastStats[(form, 9)] ?? const [], 1)
            : null;
        if (g.ruleset.unifiedSpecial && special == null) {
          report.warn('${_formIdent[form]}: no Gen 1 Special stat');
        }
        // Abilities
        int? ability(int slot) {
          if (!g.ruleset.abilities) return null;
          // Hidden abilities only exist from Gen 5.
          if (slot == 3 && gen < 5) return null;
          final pastRows = pastAbilities[(form, slot)];
          if (pastRows != null) {
            (int, int?)? best;
            for (final row in pastRows) {
              if (row.$1 >= gen && (best == null || row.$1 < best.$1)) {
                best = row;
              }
            }
            if (best != null) return best.$2;
          }
          final a = abilities[form]?[slot];
          if (a != null && (_abilityGen[a] ?? 99) > gen) {
            report.warn(
              '${_formIdent[form]} in ${g.id}: ability $a only from Gen ${_abilityGen[a]}',
            );
            return null;
          }
          return a;
        }

        final hasStats = stats.containsKey(form);
        stmt.execute([
          form,
          g.rid,
          availability.key,
          typeKeys.isNotEmpty ? typeKeys[0] : null,
          typeKeys.length > 1 ? typeKeys[1] : null,
          if (hasStats) ...[
            stat(1),
            stat(2),
            stat(3),
            special ?? stat(4),
            special ?? stat(5),
            stat(6),
            special,
          ] else
            ...List.filled(7, null),
          ability(1),
          ability(2),
          ability(3),
        ]);
      }
    }
    stmt.close();
  }

  void _moveProfiles() {
    final changes = <int, List<Map<String, String>>>{};
    for (final r in t['move_changelog']) {
      changes.putIfAbsent(r.integer('move_id'), () => []).add(r);
    }
    final stmt = _db.prepare(
      'INSERT INTO move_profile VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
    );
    final groups = _groups.values.toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    final moves =
        t['moves'].where((r) => _moveGen.containsKey(r.integer('id'))).toList()
          ..sort((a, b) => a.integer('id').compareTo(b.integer('id')));
    for (final m in moves) {
      final id = m.integer('id');
      for (final g in groups) {
        if (g.generation < _moveGen[id]!) continue;
        // Per field: the earliest change entry after this version group applies.
        String? field(String column) {
          Map<String, String>? best;
          for (final c in changes[id] ?? const <Map<String, String>>[]) {
            final changedIn =
                _groups[c.integer('changed_in_version_group_id')]!.order;
            if (changedIn > g.order &&
                (c[column] ?? '').isNotEmpty &&
                (best == null ||
                    changedIn <
                        _groups[best.integer('changed_in_version_group_id')]!
                            .order)) {
              best = c;
            }
          }
          return best != null ? best[column] : m[column];
        }

        int? optional(String column) {
          final v = field(column);
          return v == null || v.isEmpty ? null : int.parse(v);
        }

        final typeId = optional('type_id');
        final type = typeId == null ? null : _typeKeys[typeId];
        if (type == null) {
          report.warn('Move ${m['identifier']}: unknown type $typeId');
          continue;
        }
        var damageClass =
            _damageClasses[m.optInt('damage_class_id')] ?? DamageClass.status;
        if (g.generation <= 3 && damageClass != DamageClass.status) {
          damageClass = _physicalTypesGen1to3.contains(type)
              ? DamageClass.physical
              : DamageClass.special;
        }
        final available = _usedMoves[g.rid]?.contains(id) ?? false;
        stmt.execute([
          id,
          g.rid,
          (available
                  ? DataAvailability.confirmedAvailable
                  : DataAvailability.notResearched)
              .key,
          type.key,
          damageClass.name,
          optional('power'),
          optional('accuracy'),
          optional('pp'),
          optional('priority') ?? 0,
        ]);
      }
    }
    stmt.close();
  }

  void _machines() {
    final rows = [...t['machines']]
      ..sort((a, b) {
        final g = a
            .integer('version_group_id')
            .compareTo(b.integer('version_group_id'));
        return g != 0
            ? g
            : a.integer('move_id').compareTo(b.integer('move_id'));
      });
    for (final r in rows) {
      if (!_moveGen.containsKey(r.integer('move_id')) ||
          !_items.containsKey(r.integer('item_id'))) {
        continue;
      }
      _db.execute('INSERT OR IGNORE INTO machine VALUES (?, ?, ?)', [
        r.integer('version_group_id'),
        r.integer('move_id'),
        r.integer('item_id'),
      ]);
    }
  }

  EvolutionCondition? _condition(
    Map<String, String> r,
    Map<int, String> triggers,
  ) {
    final atoms = <EvolutionCondition>[];
    final trigger = triggers[r.integer('evolution_trigger_id')]!;
    switch (trigger) {
      case 'level-up':
        if (r.optInt('minimum_level') case final level?) {
          atoms.add(MinLevel(level));
        }
      case 'trade':
        atoms.add(const Trade());
      case 'use-item':
        final item = r.optInt('trigger_item_id');
        if (item != null) atoms.add(UseItem(ItemId(_items[item]!)));
      default:
        atoms.add(SpecialCondition(trigger));
    }
    if (r.optInt('held_item_id') case final item?) {
      atoms.add(HoldItem(ItemId(_items[item]!)));
    }
    switch (r['time_of_day']) {
      case 'day':
        atoms.add(const TimeOfDayCondition(TimeOfDay.day));
      case 'night':
        atoms.add(const TimeOfDayCondition(TimeOfDay.night));
      case 'dusk':
        atoms.add(const TimeOfDayCondition(TimeOfDay.dusk));
      case final String other when other.isNotEmpty:
        atoms.add(SpecialCondition('special-time', value: other));
      default:
    }
    if (r.optInt('location_id') case final loc?) {
      atoms.add(AtLocation(LocationId(_locations[loc]!.$1)));
    }
    if (r.optInt('gender_id') case final g?) {
      atoms.add(GenderCondition(g == 1 ? Gender.female : Gender.male));
    }
    if (r.optInt('known_move_id') case final m? when _moveGen.containsKey(m)) {
      atoms.add(KnowsMove(MoveId(_moveIdent[m]!)));
    }
    if (r.optInt('known_move_type_id') case final ty?) {
      atoms.add(SpecialCondition('known-move-type', value: _typeKeys[ty]?.key));
    }
    if (r.optInt('minimum_happiness') case final v?) {
      atoms.add(MinFriendship(v));
    }
    if (r.optInt('minimum_beauty') case final v?) {
      atoms.add(SpecialCondition('min-beauty', value: '$v'));
    }
    if (r.optInt('minimum_affection') case final v?) {
      atoms.add(SpecialCondition('min-affection', value: '$v'));
    }
    if (r.optInt('relative_physical_stats') case final v?) {
      atoms.add(SpecialCondition('physical-stats', value: '$v'));
    }
    if (r.optInt('party_species_id') case final s?) {
      atoms.add(SpecialCondition('party-species', value: _speciesIdent[s]));
    }
    if (r.optInt('party_type_id') case final ty?) {
      atoms.add(SpecialCondition('party-type', value: _typeKeys[ty]?.key));
    }
    if (r.optInt('trade_species_id') case final s?) {
      atoms.add(SpecialCondition('trade-species', value: _speciesIdent[s]));
    }
    if (r.flag('needs_overworld_rain')) {
      atoms.add(const SpecialCondition('overworld-rain'));
    }
    if (r.flag('turn_upside_down')) {
      atoms.add(const SpecialCondition('upside-down'));
    }
    if (r.flag('needs_multiplayer')) {
      atoms.add(const SpecialCondition('multiplayer'));
    }
    if (r.flag('near_special_rock')) {
      atoms.add(const SpecialCondition('special-rock'));
    }
    if (r.optInt('region_id') case final region?) {
      atoms.add(InRegion(_regions[region]!));
    }
    if (r.optInt('used_move_id') case final m? when _moveGen.containsKey(m)) {
      atoms.add(SpecialCondition('used-move', value: _moveIdent[m]));
    }
    if (r.optInt('minimum_move_count') case final v?) {
      atoms.add(SpecialCondition('move-count', value: '$v'));
    }
    if (r.optInt('minimum_steps') case final v?) {
      atoms.add(SpecialCondition('steps', value: '$v'));
    }
    if (r.optInt('minimum_damage_taken') case final v?) {
      atoms.add(SpecialCondition('damage-taken', value: '$v'));
    }
    if ((r['nature_bitmask'] ?? '').isNotEmpty) {
      atoms.add(const SpecialCondition('nature'));
    }
    if ((r['condition_expression'] ?? '').isNotEmpty) {
      atoms.add(const SpecialCondition('personality-value'));
    }
    if (r.optInt('percentage_chance') case final v?) {
      atoms.add(SpecialCondition('chance', value: '$v'));
    }
    if (atoms.isEmpty) return SpecialCondition(trigger);
    return atoms.length == 1 ? atoms.single : AllOf(atoms);
  }

  late final Map<int, String> _moveIdent = {
    for (final r in t['moves']) r.integer('id'): r['identifier']!,
  };

  /// Known mistakes in the source, by row ID of `pokemon_evolution`.
  /// 705: Feebas in Brilliant Diamond/Shining Pearl holds "Meteorite" instead
  /// of the Prism Scale; the general Prism Scale row already covers the game.
  static const _wrongEvolutionRows = {705};

  void _evolutions() {
    final triggers = {
      for (final r in t['evolution_triggers'])
        r.integer('id'): r['identifier']!,
    };
    final evolvesFrom = {
      for (final r in t['pokemon_species'])
        r.integer('id'): ?r.optInt('evolves_from_species_id'),
    };
    final groups = _groups.values.toList()
      ..sort((a, b) => a.order.compareTo(b.order));

    final edges =
        <
          (int, int, int, String, int?),
          Set<int>
        >{}; // (from, to, toSpecies, condJson, region) → VGs
    // Legends: Arceus replaces trades and held items by items to use. Such an
    // extra way only applies there; ways that exist since then (e.g. Wyrdeer)
    // stay valid in later games.
    final arceus = _groups.values
        .where((g) => g.id == 'legends-arceus')
        .firstOrNull
        ?.rid;
    (int, int) formsOf(Map<String, String> r, int fromSpecies) => (
      r.optInt('required_pokemon_form_id') != null
          ? _pokemonFormToPokemon[r.integer('required_pokemon_form_id')]!
          : _defaultForm[fromSpecies]!,
      r.optInt('evolved_pokemon_form_id') != null
          ? _pokemonFormToPokemon[r.integer('evolved_pokemon_form_id')]!
          : _defaultForm[r.integer('evolved_species_id')]!,
    );
    final otherWays = <(int, int)>{};
    final usableItem = <(int, int)>{};
    for (final r in t['pokemon_evolution']) {
      final fromSpecies = evolvesFrom[r.integer('evolved_species_id')];
      if (fromSpecies == null) continue;
      if (r.optInt('version_group_id') != arceus) {
        otherWays.add(formsOf(r, fromSpecies));
      } else if (r.optInt('trigger_item_id') != null) {
        usableItem.add(formsOf(r, fromSpecies));
      }
    }
    for (final r in t['pokemon_evolution']) {
      if (_wrongEvolutionRows.contains(r.integer('id'))) continue;
      final toSpecies = r.integer('evolved_species_id');
      final fromSpecies = evolvesFrom[toSpecies];
      if (fromSpecies == null) continue;
      if (!_speciesIncluded(toSpecies) || !_speciesIncluded(fromSpecies)) {
        continue;
      }
      final (from, to) = formsOf(r, fromSpecies);
      final introduced = r.optInt('version_group_id');
      final minOrder = introduced == null ? 0 : _groups[introduced]!.order;
      final minGen = [
        _speciesGen[toSpecies]!,
        _speciesGen[fromSpecies]!,
      ].reduce((a, b) => a > b ? a : b);
      final location = r.optInt('location_id');
      final region = r.optInt('region_id');
      final vgs = <int>{
        for (final g in groups)
          if (g.order >= minOrder &&
              g.generation >= minGen &&
              !(introduced == arceus &&
                  otherWays.contains((from, to)) &&
                  g.rid != arceus) &&
              // Without held items only the way with a usable item is left.
              !(g.rid == arceus &&
                  r.optInt('held_item_id') != null &&
                  usableItem.contains((from, to))) &&
              (location == null ||
                  g.regions.contains(_locations[location]!.$2) &&
                      _locationInGame(g, introduced)) &&
              (region == null || g.regions.contains(region)))
            g.rid,
      };
      final condition = _condition(r, triggers)!;
      edges
          .putIfAbsent((
            from,
            to,
            toSpecies,
            jsonEncode(condition.toJson()),
            region,
          ), () => {})
          .addAll(vgs);
    }
    // Regional evolutions replace the general one in their region (e.g. Alolan Raichu).
    for (final e in edges.entries.where((e) => e.key.$5 == null)) {
      for (final regional in edges.entries.where(
        (o) => o.key.$5 != null && o.key.$1 == e.key.$1 && o.key.$3 == e.key.$3,
      )) {
        e.value.removeAll(regional.value);
      }
    }
    final rows = <(int, int, String, String)>[];
    for (final e in edges.entries) {
      final (from, to, _, condition, _) = e.key;
      final vgs = [
        for (final g in groups)
          if (e.value.contains(g.rid) &&
              _availability[(from, g.rid)] !=
                  DataAvailability.confirmedUnavailable &&
              _availability[(to, g.rid)] !=
                  DataAvailability.confirmedUnavailable)
            g.id,
      ];
      if (vgs.isNotEmpty) rows.add((from, to, condition, vgs.join(',')));
    }
    rows.sort((a, b) {
      final f = a.$1.compareTo(b.$1);
      if (f != 0) return f;
      final t = a.$2.compareTo(b.$2);
      return t != 0 ? t : a.$3.compareTo(b.$3);
    });
    for (final r in rows) {
      _insert('evolution', [r.$1, r.$2, r.$3, r.$4]);
    }
  }

  /// Legends: Z-A takes place in Lumiose City only: places elsewhere in Kalos
  /// are not in the game, although it shares the region with X/Y.
  bool _locationInGame(_Group g, int? introduced) =>
      g.ruleset.id != 'lza' || _groups[introduced]?.ruleset.id == 'lza';

  /// Vocabulary per language from all in-game texts.
  late final Map<String, Set<String>> _words = () {
    final words = <String, Set<String>>{};
    for (final table in const [
      'pokemon_species_flavor_text',
      'move_flavor_text',
      'ability_flavor_text',
    ]) {
      for (final r in t[table]) {
        final lang = languageCodes[r.integer('language_id')];
        if (lang == null || lang.startsWith('ja') || lang.startsWith('zh')) {
          continue;
        }
        words.putIfAbsent(lang, () => {}).addAll(wordsOf(r['flavor_text']!));
      }
    }
    return words;
  }();

  String _clean(String text, String lang) =>
      cleanGameText(text, lang, words: _words[lang] ?? const {});

  int _text(String text) => _texts.putIfAbsent(text, () {
    final rid = _texts.length + 1;
    _insert('game_text', [rid, text]);
    return rid;
  });

  /// Pokédex entries per version (ADR 0021).
  void _dexEntries() {
    final versionGroup = {
      for (final r in t['versions'])
        r.integer('id'): r.integer('version_group_id'),
    };
    final rows = <(int, int, String, String)>[];
    final species = <int, Set<int>>{};
    final languages = <int, Set<String>>{};
    for (final r in t['pokemon_species_flavor_text']) {
      final id = r.integer('species_id');
      final lang = languageCodes[r.integer('language_id')];
      if (lang == null || !_speciesIncluded(id)) continue;
      final text = _clean(r['flavor_text']!, lang);
      if (text.isEmpty) continue;
      final version = r.integer('version_id');
      rows.add((id, version, lang, text));
      species.putIfAbsent(versionGroup[version]!, () => {}).add(id);
      languages.putIfAbsent(id, () => {}).add(lang);
    }
    rows.sort((a, b) {
      final s = a.$1.compareTo(b.$1);
      if (s != 0) return s;
      final v = a.$2.compareTo(b.$2);
      return v != 0 ? v : a.$3.compareTo(b.$3);
    });
    for (final (id, version, lang, text) in rows) {
      _insert('dex_entry', [id, version, lang, _text(text)]);
    }
    for (final e in species.entries) {
      _dexTexts[e.key] = e.value.length;
    }
    for (final id in _speciesIdent.keys.where(_speciesIncluded)) {
      for (final lang in const ['de', 'en', 'fr', 'es', 'it']) {
        if (!(languages[id]?.contains(lang) ?? false)) {
          report.warn('${_speciesIdent[id]}: no Pokédex entry in $lang');
        }
      }
    }
    report.counts['Pokédex entries'] = rows.length;
  }

  /// In-game descriptions of moves and abilities per version group.
  void _descriptions(
    String kind,
    String table,
    String idColumn, {
    required Set<int> only,
    int placeholderThreshold = 12,
    bool onlyChanges = false,
  }) {
    final rows = <(int, int, String, String)>[];
    for (final r in t[table]) {
      final ref = r.integer(idColumn);
      final lang = languageCodes[r.integer('language_id')];
      if (lang == null || !only.contains(ref)) continue;
      final text = _clean(r['flavor_text']!, lang);
      if (isEmptyGameText(text)) continue;
      rows.add((ref, r.integer('version_group_id'), lang, text));
    }
    final placeholders = placeholderTexts([
      for (final r in rows) (r.$1, r.$4),
    ], threshold: placeholderThreshold);
    rows
      ..removeWhere((r) => placeholders.contains(r.$4))
      ..sort((a, b) {
        final s = a.$1.compareTo(b.$1);
        if (s != 0) return s;
        final g = a.$2.compareTo(b.$2);
        return g != 0 ? g : a.$3.compareTo(b.$3);
      });
    if (onlyChanges) _keepChanges(rows);
    for (final (ref, group, lang, text) in rows) {
      _insert('description', [kind, ref, group, lang, _text(text)]);
    }
    report.counts['Descriptions ($kind)'] = rows.length;
    report.counts['Placeholder texts ($kind)'] = placeholders.length;
  }

  /// Drops rows that repeat the wording of the game before in that language: a
  /// game without a row of its own uses the one before it (`descriptionFor`),
  /// so nothing is lost.
  void _keepChanges(List<(int, int, String, String)> rows) {
    final byOrder = [...rows]
      ..sort((a, b) => _groups[a.$2]!.order.compareTo(_groups[b.$2]!.order));
    final last = <(int, String), String>{};
    final repeated = <(int, int, String)>{};
    for (final (ref, group, lang, text) in byOrder) {
      if (last[(ref, lang)] == text) repeated.add((ref, group, lang));
      last[(ref, lang)] = text;
    }
    rows.removeWhere((r) => repeated.contains((r.$1, r.$2, r.$3)));
  }

  /// Pokédex entries of alternate forms (Mega Evolutions, Alolan forms …).
  void _formDexEntries() {
    var count = 0;
    final rows = [
      for (final r in t['pokemon_form_flavor_text'])
        (
          _defaultPokemonForm[r.integer('pokemon_form_id')],
          r.integer('version_id'),
          languageCodes[r.integer('language_id')],
          r['flavor_text']!,
        ),
    ];
    for (final (form, version, lang, raw) in rows) {
      if (form == null || lang == null) continue;
      if (!_speciesIncluded(_formSpecies[form]!)) continue;
      if (_defaultForm[_formSpecies[form]!] == form) continue;
      final text = _clean(raw, lang);
      if (isEmptyGameText(text)) continue;
      _insert('form_dex_entry', [form, version, lang, _text(text)]);
      count++;
    }
    report.counts['Pokédex entries of forms'] = count;
  }

  /// Items wild Pokémon hold, per game version.
  void _heldItems() {
    var count = 0;
    for (final r in t['pokemon_items']) {
      final form = r.integer('pokemon_id');
      final item = r.integer('item_id');
      final species = _formSpecies[form];
      if (species == null || !_items.containsKey(item)) continue;
      if (!_speciesIncluded(species)) continue;
      _db.execute('INSERT OR IGNORE INTO held_item VALUES (?, ?, ?, ?)', [
        form,
        r.integer('version_id'),
        item,
        r.integer('rarity'),
      ]);
      count++;
    }
    report.counts['Held items'] = count;
  }

  void _itemPrices() {
    final dollar = t['currencies']
        .firstWhere((r) => r['identifier'] == 'poke-dollar')
        .integer('id');
    for (final r in t['item_prices']) {
      if (r.integer('currency_id') != dollar) continue;
      final buy = r.optInt('purchase_price'), sell = r.optInt('sell_price');
      if (!_items.containsKey(r.integer('item_id'))) continue;
      _insert('item_price', [
        r.integer('item_id'),
        r.integer('version_group_id'),
        buy,
        sell == null || sell == 0 ? null : sell,
      ]);
    }
  }

  void _formTriggers() {
    final triggers = {
      for (final r in t['pokemon_form_triggers'])
        r.integer('id'): r['identifier']!,
    };
    for (final r in t['pokemon_form_conditions']) {
      final form = _defaultPokemonForm[r.integer('pokemon_form_id')];
      if (form == null || !_speciesIncluded(_formSpecies[form]!)) continue;
      // The default form is what the Pokémon turns back into.
      if (_defaultForm[_formSpecies[form]!] == form) continue;
      final item = r.optInt('trigger_item_id');
      final ability = r.optInt('trigger_ability_id');
      final move = r.optInt('trigger_move_id');
      _insert('form_trigger', [
        form,
        triggers[r.integer('form_trigger_id')],
        _items.containsKey(item) ? item : null,
        _abilityGen.containsKey(ability) ? ability : null,
        _moveGen.containsKey(move) ? move : null,
      ]);
    }
  }

  /// Target, flags and effect values of the newest games.
  void _moveMechanics() {
    Map<int, String> idents(String table) => {
      for (final r in t[table]) r.integer('id'): r['identifier']!,
    };
    final targets = idents('move_targets');
    final flagIds = idents('move_flags');
    final ailments = idents('move_meta_ailments');
    final stats = idents('stats');
    final flags = <int, List<String>>{};
    for (final r in t['move_flag_map']) {
      flags
          .putIfAbsent(r.integer('move_id'), () => [])
          .add(flagIds[r.integer('move_flag_id')]!);
    }
    final meta = {for (final r in t['move_meta']) r.integer('move_id'): r};
    final changes = <int, List<String>>{};
    for (final r in t['move_meta_stat_changes']) {
      changes
          .putIfAbsent(r.integer('move_id'), () => [])
          .add('${stats[r.integer('stat_id')]}:${r.integer('change')}');
    }
    for (final id in _moveGen.keys.toList()..sort()) {
      final m = meta[id];
      final ailment = ailments[m?.optInt('meta_ailment_id')];
      final move = _moveRow[id]!;
      _insert('move_mechanics', [
        id,
        targets[move.optInt('target_id')],
        (flags[id]?..sort())?.join(','),
        m == null ? 0 : 1,
        m?.optInt('min_hits'),
        m?.optInt('max_hits'),
        m?.optInt('min_turns'),
        m?.optInt('max_turns'),
        m?.optInt('drain') ?? 0,
        m?.optInt('healing') ?? 0,
        m?.optInt('crit_rate') ?? 0,
        ailment == 'none' || ailment == 'unknown' ? null : ailment,
        m?.optInt('ailment_chance') ?? 0,
        m?.optInt('flinch_chance') ?? 0,
        m?.optInt('stat_chance') ?? 0,
        (changes[id]?..sort())?.join(',') ?? '',
      ]);
    }
  }

  late final Map<int, Map<String, String>> _moveRow = {
    for (final r in t['moves']) r.integer('id'): r,
  };

  /// Source form → Pokémon, only where the form is the Pokémon's own one
  /// (not a mere variant such as a letter of Unown).
  late final Map<int, int> _defaultPokemonForm = {
    for (final r in t['pokemon_forms'])
      if (r.flag('is_default')) r.integer('id'): r.integer('pokemon_id'),
  };

  /// Regional Pokédexes that only differ from their region by edition
  /// ("Original", "Updated", "Extended", "Let's Go"). Within one game there is
  /// only one of them, so they take the region's name, which the source has
  /// in every language.
  static const _regionNamedDexes = {
    'kanto',
    'letsgo-kanto',
    'original-johto',
    'updated-johto',
    'hoenn',
    'updated-hoenn',
    'original-sinnoh',
    'extended-sinnoh',
    'original-unova',
    'updated-unova',
    'original-alola',
    'updated-alola',
  };

  /// Prefixes of island Pokédexes (Alola); their names lose the edition word.
  static const _editionPrefixes = ['original-', 'updated-'];

  /// Edition words in the source names, before or after the island name
  /// ("Original Melemele", "Mele-Mele original", "Poni Actualizado").
  static final _editionWords = RegExp(
    r'(^|\s)(original|updated|mis à jour|actualizado)(?=\s|$)',
    caseSensitive: false,
  );

  static String _stripEdition(String name) {
    final stripped = name
        .replaceAll(_editionWords, ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return stripped.isEmpty ? name : stripped;
  }

  /// Regional Pokédexes per version group with their numbers (ADR 0017).
  void _pokedexes() {
    final dexRegion = <int, int?>{};
    final dexIdent = <int, String>{};
    for (final r in t['pokedexes']) {
      dexRegion[r.integer('id')] = r.optInt('region_id');
      dexIdent[r.integer('id')] = r['identifier']!;
    }
    final ownDexes = <int, List<int>>{}; // VG → dexes in the source
    for (final r in t['pokedex_version_groups']) {
      final dex = r.integer('pokedex_id');
      // The national Pokédex is the International Pokédex of the app.
      if (dexIdent[dex] == 'national') continue;
      ownDexes.putIfAbsent(r.integer('version_group_id'), () => []).add(dex);
    }
    final ridOf = {for (final g in _groups.values) g.id: g.rid};
    final used = <int>{};
    final groupRows = <(int, int, int)>[];
    for (final g
        in _groups.values.toList()
          ..sort((a, b) => a.order.compareTo(b.order))) {
      final base = ridOf[_expansionBase[g.id]];
      // An expansion inherits the base game's Pokédexes, except those of
      // later expansions (the Teal Mask has no Blueberry Pokédex).
      final later = {
        for (final other in _groups.values)
          if (_expansionBase[other.id] != null &&
              ridOf[_expansionBase[other.id]] == base &&
              other.order > g.order)
            ...?ownDexes[other.rid],
      };
      final list = <int>[
        ...[...?ownDexes[g.rid]]..sort(),
        if (base != null)
          ...[
            for (final d in ownDexes[base] ?? const <int>[])
              if (!later.contains(d)) d,
          ]..sort(),
      ];
      var sort = 0;
      for (final dex in {...list}) {
        groupRows.add((g.rid, dex, sort++));
        used.add(dex);
      }
    }
    for (final dex in used.toList()..sort()) {
      _insert('pokedex', [dex, dexIdent[dex], dexRegion[dex]]);
    }
    for (final r in groupRows) {
      _insert('pokedex_version_group', [r.$1, r.$2, r.$3]);
    }

    // Names: region name, island name without edition word, or the source.
    final regionNames = <int, Map<String, String>>{};
    for (final r in t['region_names']) {
      final lang = languageCodes[r.integer('local_language_id')];
      if (lang != null) {
        regionNames.putIfAbsent(r.integer('region_id'), () => {})[lang] =
            r['name']!;
      }
    }
    final proseNames = <int, Map<String, String>>{};
    for (final r in t['pokedex_prose']) {
      final lang = languageCodes[r.integer('local_language_id')];
      final name = r['name'] ?? '';
      if (lang != null && name.isNotEmpty) {
        proseNames.putIfAbsent(r.integer('pokedex_id'), () => {})[lang] = name;
      }
    }
    for (final dex in used.toList()..sort()) {
      final ident = dexIdent[dex]!;
      final region = dexRegion[dex];
      final Map<String, String> names;
      if (_regionNamedDexes.contains(ident) && region != null) {
        names = regionNames[region] ?? const {};
      } else if (_editionPrefixes.any(ident.startsWith)) {
        names = {
          for (final MapEntry(:key, :value)
              in (proseNames[dex] ?? const <String, String>{}).entries)
            key: _stripEdition(value),
        };
      } else {
        names = proseNames[dex] ?? const {};
      }
      if (names.isEmpty) report.problems.add('Pokédex $ident has no name');
      for (final lang in languageCodes.values) {
        final text = names[lang];
        if (text != null) _insert('name', ['pokedex', dex, lang, text]);
      }
    }

    final entries =
        [
          for (final r in t['pokemon_dex_numbers'])
            if (used.contains(r.integer('pokedex_id')) &&
                _speciesIncluded(r.integer('species_id')))
              (
                r.integer('pokedex_id'),
                r.integer('species_id'),
                r.integer('pokedex_number'),
              ),
        ]..sort((a, b) {
          final d = a.$1.compareTo(b.$1);
          return d != 0 ? d : a.$2.compareTo(b.$2);
        });
    final stmt = _db.prepare('INSERT INTO pokedex_entry VALUES (?, ?, ?)');
    for (final e in entries) {
      stmt.execute([e.$1, e.$2, e.$3]);
    }
    stmt.close();
    report.counts['Regional Pokédexes'] = used.length;

    // A species of a regional Pokédex must exist in the game (ADR 0008).
    final formsOf = <int, List<int>>{};
    for (final MapEntry(key: form, value: species) in _formSpecies.entries) {
      formsOf.putIfAbsent(species, () => []).add(form);
    }
    final speciesOfDex = <int, List<int>>{};
    for (final e in entries) {
      speciesOfDex.putIfAbsent(e.$1, () => []).add(e.$2);
    }
    for (final (group, dex, _) in groupRows) {
      for (final species in speciesOfDex[dex] ?? const <int>[]) {
        final present = (formsOf[species] ?? const <int>[]).any((f) {
          final a = _availability[(f, group)];
          return a != DataAvailability.confirmedUnavailable &&
              a != DataAvailability.notApplicable;
        });
        if (!present) {
          report.warn(
            'Species ${_speciesIdent[species]} in Pokédex ${dexIdent[dex]} '
            'has no form in ${_groups[group]!.id}',
          );
        }
      }
    }
  }

  void _locationsTable() {
    for (final r in [
      ...t['regions'],
    ]..sort((a, b) => a.integer('id').compareTo(b.integer('id')))) {
      _insert('region', [r.integer('id'), r['identifier']]);
    }
    _names('region', 'region_names', 'region_id');
    final seen = <String>{};
    for (final r in [
      ...t['locations'],
    ]..sort((a, b) => a.integer('id').compareTo(b.integer('id')))) {
      var ident = r['identifier']!;
      if (!seen.add(ident)) {
        report.warn('Duplicate location $ident (source ID ${r['id']})');
        ident = '$ident--${r['id']}';
      }
      _locations[r.integer('id')] = (ident, r.optInt('region_id') ?? 0);
      _insert('location', [r.integer('id'), ident, r.optInt('region_id')]);
    }
    _names('location', 'location_names', 'location_id');
    final areaIds = <String>{};
    for (final r in [
      ...t['location_areas'],
    ]..sort((a, b) => a.integer('id').compareTo(b.integer('id')))) {
      final location = _locations[r.integer('location_id')];
      if (location == null) continue;
      final area = r['identifier'] ?? '';
      var ident = area.isEmpty ? location.$1 : '${location.$1}/$area';
      if (!areaIds.add(ident)) ident = '$ident--${r['id']}';
      _insert('location_area', [
        r.integer('id'),
        ident,
        r.integer('location_id'),
      ]);
    }
    _names('location_area', 'location_area_prose', 'location_area_id');
    for (final r in t['encounter_methods']) {
      _insert('encounter_method', [
        r.integer('id'),
        r['identifier'],
        r.integer('order'),
      ]);
    }
    _names('encounter_method', 'encounter_method_prose', 'encounter_method_id');
    for (final r in t['encounter_condition_values']) {
      _insert('encounter_condition', [r.integer('id'), r['identifier']]);
    }
    _names(
      'encounter_condition',
      'encounter_condition_value_prose',
      'encounter_condition_value_id',
    );
  }

  /// Encounters per form, version, area, method and conditions.
  void _encounters() {
    final slots = {for (final r in t['encounter_slots']) r.integer('id'): r};
    final versionGroup = {
      for (final r in t['versions'])
        r.integer('id'): r.integer('version_group_id'),
    };
    final conditionIdent = {
      for (final r in t['encounter_condition_values'])
        r.integer('id'): r['identifier']!,
    };
    final conditions = <int, List<String>>{};
    for (final r in t['encounter_condition_value_map']) {
      conditions
          .putIfAbsent(r.integer('encounter_id'), () => [])
          .add(conditionIdent[r.integer('encounter_condition_value_id')]!);
    }
    final rows = <(int, int, int, int, String), List<int>>{};
    for (final r in t['encounters']) {
      final form = r.integer('pokemon_id');
      final species = _formSpecies[form];
      final slot = slots[r.integer('encounter_slot_id')];
      if (species == null || slot == null) continue;
      final version = r.integer('version_id');
      final group = versionGroup[version]!;
      _encounterForms.putIfAbsent(group, () => {}).add(form);
      _encounterEntries[group] = (_encounterEntries[group] ?? 0) + 1;
      if (!_speciesIncluded(species)) continue;
      final conds = [...?conditions[r.integer('id')]]..sort();
      final key = (
        form,
        version,
        r.integer('location_area_id'),
        slot.integer('encounter_method_id'),
        conds.join(','),
      );
      final agg = rows[key];
      final min = r.integer('min_level'), max = r.integer('max_level');
      final rarity = slot.optInt('rarity') ?? 0;
      if (agg == null) {
        rows[key] = [min, max, rarity];
      } else {
        agg[0] = min < agg[0] ? min : agg[0];
        agg[1] = max > agg[1] ? max : agg[1];
        agg[2] += rarity;
      }
    }
    final stmt = _db.prepare(
      'INSERT INTO encounter VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
    );
    final keys = rows.keys.toList()
      ..sort((a, b) {
        for (final c in [
          a.$1.compareTo(b.$1),
          a.$2.compareTo(b.$2),
          a.$3.compareTo(b.$3),
          a.$4.compareTo(b.$4),
          a.$5.compareTo(b.$5),
        ]) {
          if (c != 0) return c;
        }
        return 0;
      });
    for (final k in keys) {
      final v = rows[k]!;
      // Several slots can add up to more than 100 % (e.g. condition variants).
      stmt.execute([
        k.$1,
        k.$2,
        k.$3,
        k.$4,
        v[0],
        v[1],
        v[2] > 100 ? 100 : v[2],
        k.$5,
      ]);
    }
    stmt.close();
  }

  void _coverage() {
    final formRids = _formSpecies.keys
        .where((f) => _speciesIncluded(_formSpecies[f]!))
        .toSet();
    for (final g
        in _groups.values.toList()
          ..sort((a, b) => a.order.compareTo(b.order))) {
      var confirmed = 0, unavailable = 0, gaps = 0;
      for (final f in formRids) {
        switch (_availability[(f, g.rid)]) {
          case DataAvailability.confirmedAvailable:
            confirmed++;
          case DataAvailability.confirmedUnavailable:
            unavailable++;
          default:
            gaps++;
        }
      }
      g.hasData = (_learnsetForms[g.rid]?.isNotEmpty ?? false);
      final entries =
          _db.select(
                'SELECT count(*) AS n FROM learnset WHERE version_group = ?',
                [g.rid],
              ).first['n']
              as int;
      _insert('version_group', [
        g.rid,
        g.id,
        g.generation,
        g.ruleset.id,
        g.order,
        g.hasData ? 1 : 0,
      ]);
      _insert('coverage', [
        g.rid,
        confirmed,
        unavailable,
        gaps,
        entries,
        _encounterEntries[g.rid] ?? 0,
        _dexTexts[g.rid] ?? 0,
      ]);
      report.counts['Forms confirmed in ${g.id}'] = confirmed;
    }
    report.counts['Forms'] = formRids.length;
    report.counts['Learnset entries'] =
        _db.select('SELECT count(*) AS n FROM learnset').first['n'] as int;
  }

  void _searchIndex() {
    final stmt = _db.prepare(
      'INSERT INTO search(text, kind, ref) VALUES (?, ?, ?)',
    );
    for (final (kind, entity) in [
      ('move', EntityKind.move),
      ('ability', EntityKind.ability),
      ('item', EntityKind.item),
    ]) {
      final rows = _db.select(
        'SELECT ref, text FROM name WHERE kind = ? ORDER BY ref, lang',
        [kind],
      );
      final seen = <(int, String)>{};
      for (final r in rows) {
        final normalized = normalizeSearchText(r['text'] as String);
        if (normalized.isEmpty || !seen.add((r['ref'] as int, normalized))) {
          continue;
        }
        stmt.execute([normalized, entity.name, r['ref']]);
      }
    }
    stmt.close();
  }
}
