import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// Pinned source snapshot (reproducible, no live API).
const pokeApiRepository = 'https://github.com/PokeAPI/pokeapi';
const pokeApiCommit = 'acf7a9d3a061c6865648e8dc6ce970ae664962fc';

/// Commit time of the source snapshot (Unix seconds). Together with the schema
/// version it determines the sequence of the catalog packs; update it when the
/// snapshot changes (`git log -1 --format=%ct <commit>`).
const pokeApiCommitTime = 1797843987;

/// Required CSV tables from `data/v2/csv`.
const requiredTables = [
  'abilities',
  'ability_flavor_text',
  'ability_names',
  'currencies',
  'egg_group_prose',
  'egg_groups',
  'encounter_condition_value_map',
  'encounter_condition_value_prose',
  'encounter_condition_values',
  'encounter_method_prose',
  'encounter_methods',
  'encounter_slots',
  'encounters',
  'evolution_triggers',
  'experience',
  'item_categories',
  'item_flavor_text',
  'item_game_indices',
  'item_names',
  'item_pockets',
  'item_prices',
  'items',
  'languages',
  'location_area_prose',
  'location_areas',
  'location_names',
  'locations',
  'machines',
  'move_changelog',
  'move_flag_map',
  'move_flags',
  'move_flavor_text',
  'move_meta',
  'move_meta_ailments',
  'move_meta_stat_changes',
  'move_names',
  'move_targets',
  'moves',
  'nature_names',
  'natures',
  'pokemon',
  'pokemon_abilities',
  'pokedex_prose',
  'pokedex_version_groups',
  'pokedexes',
  'pokemon_abilities_past',
  'pokemon_egg_groups',
  'pokemon_dex_numbers',
  'pokemon_evolution',
  'pokemon_form_conditions',
  'pokemon_form_flavor_text',
  'pokemon_form_names',
  'pokemon_form_triggers',
  'pokemon_forms',
  'pokemon_items',
  'pokemon_move_methods',
  'pokemon_moves',
  'pokemon_species',
  'pokemon_species_flavor_text',
  'pokemon_species_names',
  'pokemon_stats',
  'pokemon_stats_past',
  'pokemon_types',
  'pokemon_types_past',
  'region_names',
  'regions',
  'stats',
  'types',
  'version_group_regions',
  'version_groups',
  'version_names',
  'versions',
];

Uri tableUrl(String table) => Uri.parse(
  'https://raw.githubusercontent.com/PokeAPI/pokeapi/$pokeApiCommit/data/v2/csv/$table.csv',
);

/// Downloads missing tables into [cache] and checks them against the source
/// manifest. Without a manifest entry the hash is only reported
/// (`--update-manifest`).
Future<Map<String, String>> fetchSource(
  Directory cache, {
  Map<String, String> expectedHashes = const {},
  void Function(String)? log,
}) async {
  await cache.create(recursive: true);
  final client = HttpClient();
  final hashes = <String, String>{};
  try {
    for (final table in requiredTables) {
      final file = File('${cache.path}/$table.csv');
      if (!await file.exists()) {
        log?.call('downloading $table.csv');
        final request = await client.getUrl(tableUrl(table));
        final response = await request.close();
        if (response.statusCode != 200) {
          throw HttpException('HTTP ${response.statusCode} for $table.csv');
        }
        final tmp = File('${file.path}.part');
        await response.pipe(tmp.openWrite());
        await tmp.rename(file.path);
      }
      final hash = sha256.convert(await file.readAsBytes()).toString();
      final expected = expectedHashes[table];
      if (expected != null && expected != hash) {
        throw StateError(
          '$table.csv differs from the source manifest (expected $expected, got $hash)',
        );
      }
      hashes[table] = hash;
    }
  } finally {
    client.close();
  }
  return hashes;
}

/// Source manifest at `data/source_manifests/pokeapi.json`.
Map<String, String> readSourceManifest(File file) {
  if (!file.existsSync()) return const {};
  final j = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  if (j['commit'] != pokeApiCommit) return const {};
  return (j['files']! as Map<String, Object?>).cast<String, String>();
}

void writeSourceManifest(File file, Map<String, String> hashes) {
  final sorted = Map.fromEntries(
    hashes.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
  );
  file.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert({'source': pokeApiRepository, 'commit': pokeApiCommit, 'license': 'BSD-3-Clause (code/database); trademarks belong to their owners', 'files': sorted})}\n',
  );
}

/// Forms per version group in the sprite sets extracted from the games
/// (`data/source_manifests/sprite_rosters.json`).
Map<String, Set<int>> readSpriteRosters(File file) {
  final j = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  return {
    for (final MapEntry(:key, :value)
        in (j['games']! as Map<String, Object?>).entries)
      key: {
        ...((value! as Map<String, Object?>)['forms']! as List).cast<int>(),
      },
  };
}
