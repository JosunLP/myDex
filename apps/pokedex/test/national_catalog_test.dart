import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_catalog_store/mydex_catalog_store.dart';

/// International Pokédex against the bundled catalog: cases the small test
/// catalog does not contain.
void main() {
  late LoadedCatalog loaded;

  setUpAll(() async {
    final manifest = CatalogPackManifest.fromJson(
      jsonDecode(
            File('assets/catalog/catalog.manifest.json').readAsStringSync(),
          )
          as Map<String, Object?>,
    );
    final path =
        (await CatalogInstaller(
              Directory.systemTemp.createTempSync('mydex_national_catalog'),
            ).install(
              manifest,
              File('assets/catalog/catalog.sqlite.gz').readAsBytesSync(),
            ))
            .path;
    loaded = openLoadedCatalog(path);
  });
  tearDownAll(() => loaded.details.close());

  test('every Pokémon has a Pokédex entry in every UI language', () {
    final catalog = loaded.snapshot;
    expect(catalog.species, hasLength(greaterThan(1000)));
    for (final s in catalog.species.values) {
      final entries = loaded.details.dexEntries(s.id);
      for (final lang in ['de', 'en', 'fr', 'es', 'it']) {
        final entry = dexEntryFor(
          entries,
          catalog.nationalContext.version,
          lang,
        );
        expect(entry?.text.has(lang), isTrue, reason: '${s.id.value} $lang');
        expect(s.genus.has(lang), isTrue, reason: '${s.id.value} $lang');
      }
    }
  });

  test('inherited moves come from the form\'s own source game', () {
    final catalog = loaded.snapshot;
    final details = loaded.details;
    final national = catalog.nationalContext;
    final evaluator = TeamEvaluator(catalog, details, national);
    // Whether the newest learnsets of a family come from different games
    // depends on the source snapshot, so check every evolved form.
    var checked = 0;
    for (final form in catalog.forms.keys) {
      final id = form.value;
      final source = details.newestLearnsetGroups()[form];
      final pre = preEvolutionsOf(catalog, form, national.versionGroupId);
      if (source == null || pre.isEmpty) continue;
      checked++;
      final sameGame = {
        for (final x in [form, ...pre])
          for (final e in details.learnset(x, source)) e.move,
      };
      expect(
        evaluator.learnable(form).keys.toSet().difference(sameGame),
        isEmpty,
        reason: '$id: everything from ${source.value}',
      );
    }
    expect(checked, greaterThan(400));
  });
}
