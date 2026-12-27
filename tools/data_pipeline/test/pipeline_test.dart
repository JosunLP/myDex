import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;
import 'package:mydex_catalog_store/mydex_catalog_store.dart';
import 'package:mydex_data_pipeline/mydex_data_pipeline.dart';
import 'package:test/test.dart';

void main() {
  group('CSV', () {
    test('quotes, commas and line breaks', () {
      final rows = parseCsv(
        'a,b,c\n1,"x, y",""\r\n2,"line\none","says ""hi"""\n',
      );
      expect(rows, [
        ['a', 'b', 'c'],
        ['1', 'x, y', ''],
        ['2', 'line\none', 'says "hi"'],
      ]);
    });

    test('table with column names and numbers', () {
      final t = Table.parse('t', 'id,name,level\n1,bulbasaur,\n');
      expect(t.rows.single['name'], 'bulbasaur');
      expect(t.rows.single.integer('id'), 1);
      expect(t.rows.single.optInt('level'), isNull);
      expect(() => t.rows.single.integer('name'), throwsFormatException);
    });
  });

  group('Rosters and coverage', () {
    test('every sprite roster lists forms once and in order', () {
      final rosters = readSpriteRosters(
        File('../../data/source_manifests/sprite_rosters.json'),
      );
      expect(rosters, isNotEmpty);
      for (final forms in rosters.values) {
        expect(forms.length, greaterThan(150));
        expect(forms.toList(), [...forms]..sort());
      }
    });

    test('texts without content are no descriptions', () {
      for (final text in ['', '-', '？？？', '…', 'N/A', 'Has [VAR 0101]']) {
        expect(isEmptyGameText(text), isTrue, reason: text);
      }
      expect(isEmptyGameText('Restores 20 HP.'), isFalse);
    });

    test('the handbook numbers belong to the committed catalog', () {
      Map<String, Object?> read(String path) =>
          jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;
      final coverage = read('../../website/.vitepress/data/coverage.json');
      final manifest = read(
        '../../apps/pokedex/assets/catalog/catalog.manifest.json',
      );
      expect(coverage['revision'], manifest['revision']);
      final groups = coverage['groups']! as List;
      expect(groups.length, greaterThan(30));
      // Every game knows for every form whether it exists there.
      expect(groups.every((g) => (g as Map)['gaps'] == 0), isTrue);
    });
  });

  group('In-game texts', () {
    test('line breaks, page breaks and soft hyphens are layout', () {
      expect(
        cleanGameText(
          'It raises its\ntail to check\fits sur\u00ad\nroundings.',
          'en',
        ),
        'It raises its tail to check its surroundings.',
      );
      expect(cleanGameText(r'dans le sol\navec', 'fr'), 'dans le sol avec');
      expect(cleanGameText('一二\n三四', 'zh-Hans'), '一二三四');
      expect(cleanGameText('ア\u3000イ\nウ', 'ja'), 'ア\u3000イ\u3000ウ');
    });

    test('hyphens at a line break: the vocabulary decides', () {
      const words = {'sonnenlicht', 'peut-être'};
      String de(String s) => cleanGameText(s, 'de', words: words);
      expect(de('im Sonnen-\nlicht'), 'im Sonnenlicht');
      expect(de('ver- strömt'), 'verströmt', reason: 'unknown word');
      expect(de('ein Käfer-\nPokémon'), 'ein Käfer-Pokémon');
      expect(de('Vorder- und Hinterbeine'), 'Vorder- und Hinterbeine');
      expect(de('5- bis 10-mal'), '5- bis 10-mal');
      expect(
        de('Normal- u. Kampf-\nAttacken treffen'),
        'Normal- u. Kampf-Attacken treffen',
      );
      expect(cleanGameText('une demi-\njournée', 'fr'), 'une demi-journée');
      expect(cleanGameText('une demi-\nseconde', 'fr'), 'une demi-seconde');
      expect(cleanGameText('peut-\nêtre', 'fr', words: words), 'peut-être');
      expect(cleanGameText('slow-\nmoving', 'en'), 'slow-moving');
    });

    test('lost spaces are restored, names stay', () {
      expect(
        cleanGameText('auf seinemRücken.Er wächst', 'de'),
        'auf seinem Rücken. Er wächst',
      );
      expect(cleanGameText('PokéNav und POKéMON', 'de'), 'PokéNav und POKéMON');
    });

    test('Japanese reading aids are dropped', () {
      // Base length 3, reading length 7, base, reading, base again.
      expect(cleanGameText('は！\u0003\u0007生命力せいめいりょく生命力の', 'ja'), 'は生命力の');
    });

    test('a text shared by many entities is a placeholder', () {
      expect(
        placeholderTexts([
          for (var i = 0; i < 12; i++) (i, 'Dummy'),
          for (var i = 0; i < 7; i++) (i, 'May cause flinching.'),
          for (var i = 0; i < 30; i++) (1, 'One move in many games'),
        ]),
        {'Dummy'},
      );
    });
  });

  group('Source manifest', () {
    final manifest = File('../../data/source_manifests/pokeapi.json');

    test('pins the commit and all required tables', () {
      final j = jsonDecode(manifest.readAsStringSync()) as Map<String, Object?>;
      expect(j['commit'], pokeApiCommit);
      expect((j['files']! as Map).keys, containsAll(requiredTables));
    });
  });

  group('Packs', () {
    for (final (pack, manifestPath) in [
      (
        '../../apps/pokedex/assets/catalog/catalog.sqlite.gz',
        '../../apps/pokedex/assets/catalog/catalog.manifest.json',
      ),
      (
        '../../data/fixtures/catalog_test.sqlite.gz',
        '../../data/fixtures/catalog_test.manifest.json',
      ),
    ]) {
      test('manifest matches the content: $pack', () {
        final manifest = CatalogPackManifest.fromJson(
          jsonDecode(File(manifestPath).readAsStringSync())
              as Map<String, Object?>,
        );
        final bytes = gzip.decode(File(pack).readAsBytesSync());
        expect(bytes.length, manifest.size);
        expect(sha256.convert(bytes).toString(), manifest.sha256);
        expect(manifest.schemaVersion, catalogSchemaVersion);
        expect(manifest.sourceRevision, pokeApiCommit);
      });
    }
  });

  group('Artwork colour', () {
    List<int> png(void Function(img.Image) paint) {
      final image = img.Image(width: 40, height: 40, numChannels: 4);
      paint(image);
      return img.encodePng(image);
    }

    test('body colour instead of outline, highlight and transparency', () {
      final bytes = png((i) {
        // Black outline, large green body, white highlight,
        // a grey patch, the rest transparent.
        img.fillRect(
          i,
          x1: 2,
          y1: 2,
          x2: 37,
          y2: 37,
          color: img.ColorRgba8(0, 0, 0, 255),
        );
        img.fillRect(
          i,
          x1: 4,
          y1: 4,
          x2: 30,
          y2: 30,
          color: img.ColorRgba8(90, 170, 110, 255),
        );
        img.fillRect(
          i,
          x1: 6,
          y1: 6,
          x2: 12,
          y2: 12,
          color: img.ColorRgba8(250, 250, 250, 255),
        );
        img.fillRect(
          i,
          x1: 31,
          y1: 4,
          x2: 35,
          y2: 35,
          color: img.ColorRgba8(140, 140, 140, 255),
        );
      });
      final rgb = artworkColor(bytes);
      expect(rgb, 0x5AAA6E);
      expect(artworkColor(bytes), rgb, reason: 'deterministic');
    });

    test('without colourful pixels: average, empty: grey', () {
      expect(
        artworkColor(
          png((i) => img.fill(i, color: img.ColorRgba8(10, 10, 10, 255))),
        ),
        0x0A0A0A,
      );
      expect(artworkColor(png((_) {})), 0x808080);
    });
  });
}
