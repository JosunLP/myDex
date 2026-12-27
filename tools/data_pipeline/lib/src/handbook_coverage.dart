import 'dart:convert';
import 'dart:io';

import 'package:mydex_domain/mydex_domain.dart';
import 'package:mydex_game_rules/mydex_game_rules.dart';
import 'package:sqlite3/sqlite3.dart';

/// Numbers for the coverage page of the handbook: what the catalog knows per
/// game. Written by every build, so the page cannot drift from the catalog.
void writeHandbookCoverage(File catalog, File out, {required String revision}) {
  final db = sqlite3.open(catalog.path, mode: OpenMode.readOnly);
  try {
    int count(String table) =>
        db.select('SELECT count(*) AS n FROM $table').first['n'] as int;
    final held = {
      for (final r in db.select(
        '''SELECT v.version_group AS g, count(DISTINCT h.form) AS n
           FROM held_item h JOIN version v ON v.rid = h.version GROUP BY g''',
      ))
        r['g'] as int: r['n'] as int,
    };
    final names = <int, List<String>>{};
    for (final r in db.select('''SELECT v.version_group AS g, n.text AS name
         FROM version v JOIN name n
           ON n.kind = 'version' AND n.ref = v.rid AND n.lang = 'en'
         ORDER BY v.rid''')) {
      names
          .putIfAbsent(r['g'] as int, () => [])
          .add((r['name'] as String).replaceFirst('Pokémon ', ''));
    }
    final json = {
      'revision': revision,
      'totals': {
        'species': count('species'),
        'forms': count('form'),
        'moves': count('move'),
        'abilities': count('ability'),
        'items': count('item'),
        'locations': count('location'),
        'learnsets': count('learnset'),
        'encounters': count('encounter'),
        'games': count('version'),
      },
      'groups': [
        for (final r in db.select('''SELECT g.rid, g.id, g.generation, c.*,
               (SELECT b.version_group FROM version v
                JOIN version b ON b.rid = v.base
                WHERE v.version_group = g.rid LIMIT 1) AS base
             FROM version_group g
             JOIN coverage c ON c.version_group = g.rid ORDER BY g.sort'''))
          {
            'id': r['id'],
            'generation': r['generation'],
            'names': names[r['rid']] ?? [r['id'] as String],
            // Expansions show the moves and texts of their base game.
            if (r['base'] != null) 'expansion': true,
            'pokemon': r['forms_confirmed'],
            'gaps': r['forms_gaps'],
            'moves': r['learnset_entries'],
            'encounters': r['encounter_entries'],
            'entries': r['dex_texts'],
            'held': held[r['rid']] ?? 0,
          },
      ],
    };
    out.parent.createSync(recursive: true);
    out.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(json)}\n',
    );
  } finally {
    db.close();
  }
}

/// Type charts of all eras for the interactive type calculator of the
/// handbook: attacker → defender → factor, without the factor 1.
void writeHandbookTypeCharts(File out) {
  final json = {
    for (final era in TypeChartEra.values)
      era.key: {
        for (final attacker in TypeChart.forEra(era).types)
          attacker.key: {
            for (final defender in TypeChart.forEra(era).types)
              if (TypeChart.forEra(era).single(attacker, defender) != 1)
                defender.key: TypeChart.forEra(era).single(attacker, defender),
          },
      },
  };
  out.parent.createSync(recursive: true);
  out.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(json)}\n',
  );
}
