import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_domain/mydex_domain.dart';
import 'package:test/test.dart';

GameVersion _version(String id, {String? base}) => GameVersion(
  id: GameVersionId(id),
  versionGroupId: VersionGroupId(id),
  name: LocalizedText({'en': id}),
  baseVersionId: base == null ? null : GameVersionId(base),
);

DexEntry _entry(String version, Map<String, String> text) =>
    DexEntry(GameVersionId(version), LocalizedText(text));

GameDescription _description(String group, Map<String, String> text) =>
    GameDescription(VersionGroupId(group), LocalizedText(text));

VersionGroup _group(int order) => VersionGroup(
  id: VersionGroupId('g$order'),
  generation: order,
  rulesetId: const RulesetId('r'),
  name: const LocalizedText({}),
  order: order,
);

void main() {
  group('Pokédex entry', () {
    final entries = [
      _entry('red', {'en': 'old', 'de': 'alt'}),
      _entry('sword', {'en': 'galar', 'de': 'Galar'}),
      _entry('legends-za', {'en': 'newest', 'de': 'neueste'}),
    ];
    String? pick(GameVersion v, {String lang = 'de', List<DexEntry>? of}) =>
        dexEntryFor(of ?? entries, v, lang)?.text(lang);

    test('the entry of the selected game', () {
      expect(pick(_version('red')), 'alt');
    });

    test('an expansion uses its base game', () {
      expect(pick(_version('isle-sword', base: 'sword')), 'Galar');
    });

    test('otherwise the newest existing one', () {
      expect(pick(_version('champions')), 'neueste');
      expect(pick(_version('colosseum')), 'neueste');
      expect(pick(_version('national')), 'neueste');
    });

    test('newest entry in the language before a newer one in another', () {
      final partly = [
        ...entries,
        _entry('future', {'en': 'untranslated'}),
      ];
      expect(pick(_version('future'), of: partly), 'neueste');
      expect(pick(_version('future'), lang: 'en', of: partly), 'untranslated');
    });

    test('fallback language only without any translation; none is null', () {
      final english = [
        _entry('red', {'en': 'old'}),
      ];
      final e = dexEntryFor(english, _version('red'), 'de')!.text.resolve('de');
      expect((e.text, e.isFallback), ('old', true));
      expect(dexEntryFor(const [], _version('red'), 'de'), isNull);
    });

    test('own entry without a translation is not a missing entry', () {
      final partly = [
        _entry('red', {'en': 'old'}),
        _entry('sword', {'en': 'galar', 'fr': 'galar fr'}),
      ];
      expect(pick(_version('red'), lang: 'fr', of: partly), 'galar fr');
      expect(hasOwnDexEntry(partly, _version('red')), isTrue);
      expect(
        hasOwnDexEntry(partly, _version('isle-sword', base: 'sword')),
        isTrue,
      );
      expect(hasOwnDexEntry(partly, _version('colosseum')), isFalse);
      expect(
        [
          for (final (_, text) in groupedDexEntries(partly, 'fr'))
            (text.text, text.isFallback),
        ],
        [('galar fr', false), ('old', true)],
      );
    });

    test('grouped: equal texts once, newest first', () {
      final groups = groupedDexEntries([
        _entry('red', {'de': 'a'}),
        _entry('blue', {'de': 'a'}),
        _entry('gold', {'de': 'b'}),
      ], 'de');
      expect(
        [
          for (final (versions, text) in groups)
            '${text.text}: ${versions.map((v) => v.value).join(',')}',
        ],
        ['b: gold', 'a: red,blue'],
      );
    });
  });

  group('Description', () {
    final descriptions = [
      _description('g2', {'en': 'two'}),
      _description('g5', {'en': 'five'}),
    ];
    String? pick(int order) => descriptionFor(
      descriptions,
      _group(order),
      'en',
      orderOf: (g) => int.parse(g.value.substring(1)),
    )?.text('en');

    test('never newer than the game, except before the first one', () {
      expect(pick(2), 'two');
      expect(pick(4), 'two');
      expect(pick(5), 'five');
      expect(pick(9), 'five');
      expect(pick(1), 'two');
    });
  });
}
