import 'dart:io';

import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_catalog_store/mydex_catalog_store.dart';
import 'package:mydex_domain/mydex_domain.dart';
import 'package:test/test.dart';

import 'fixture.dart';

void main() {
  late Directory dir;
  late CatalogSnapshot catalog;
  late SqliteCatalogDetails details;
  late PokemonQueries queries;

  setUpAll(() async {
    dir = Directory.systemTemp.createTempSync('mydex_catalog');
    final path = await installFixture(dir);
    catalog = loadCatalogSnapshot(path);
    details = SqliteCatalogDetails.open(path);
    queries = PokemonQueries(catalog);
  });
  tearDownAll(() {
    details.close();
    dir.deleteSync(recursive: true);
  });

  GameContext ctx(String version) => catalog.contextFor(GameVersionId(version));
  FormGameProfile profile(String form, String group) =>
      catalog.forms[FormId(form)]!.profileFor(VersionGroupId(group));

  group('Catalog', () {
    test('is valid and fully loaded', () {
      expect(validateCatalog(catalog), isEmpty);
      expect(catalog.versions.length, greaterThan(40));
      expect(
        catalog.forms.keys,
        containsAll([
          const FormId('raichu-alola'),
          const FormId('venusaur-mega'),
        ]),
      );
      expect(details.source.source, 'PokéAPI');
    });

    test('default context is the International Pokédex', () {
      final ctx = catalog.defaultContext;
      expect(ctx.versionId, NationalDex.versionId);
      expect(
        catalog.versionGroups.values.every(
          (g) => g.order < ctx.versionGroup.order,
        ),
        isTrue,
        reason: 'newer than every game',
      );
      expect(validateCatalog(catalog), isEmpty, reason: 'derived, not stored');
    });

    test('every game has a distinct name in every language', () {
      for (final lang in ['de', 'en', 'fr', 'es', 'it']) {
        final names = [for (final v in catalog.versions) v.name(lang)];
        expect(names.toSet().length, names.length, reason: lang);
      }
      final red = catalog.versions.firstWhere(
        (v) => v.id == const GameVersionId('red-japan'),
      );
      expect(red.name('de'), 'Rot (JP)');
    });

    test('names in all core languages', () {
      final name = catalog.species[const SpeciesId('charizard')]!.name;
      expect(name('de'), 'Glurak');
      expect(name('en'), 'Charizard');
      expect(name('fr'), 'Dracaufeu');
      expect(name.resolve('ja').text, isNotEmpty);
    });
  });

  group('Historical values', () {
    test('Clefairy: Normal up to Gen 5, Fairy from Gen 6', () {
      expect(profile('clefairy', 'black-white').types, [PokemonType.normal]);
      expect(profile('clefairy', 'x-y').types, [PokemonType.fairy]);
    });

    test('Gen 1: shared Special stat, no abilities', () {
      final p = profile('pikachu', 'red-blue');
      expect(p.baseStats!.specialAttack, 50);
      expect(p.baseStats!.specialDefense, 50);
      expect(
        p.baseStats!.defense,
        30,
        reason: 'Pikachu\'s Defense only rose in Gen 6',
      );
      expect(p.abilities, isEmpty);
      expect(ctx('red').ruleset.unifiedSpecial, isTrue);
    });

    test('Gen 2: Special split, stats before Gen 6', () {
      final p = profile('pikachu', 'gold-silver');
      expect(p.baseStats!.specialDefense, 40);
      expect(p.baseStats!.defense, 30);
      expect(profile('pikachu', 'x-y').baseStats!.defense, 40);
    });

    test('hidden abilities only from Gen 5', () {
      expect(
        profile('bulbasaur', 'diamond-pearl').abilities.where((a) => a.hidden),
        isEmpty,
      );
      expect(
        profile('bulbasaur', 'black-white').abilities.where((a) => a.hidden),
        hasLength(1),
      );
    });

    test('move data per game', () {
      expect(
        details
            .moveProfile(
              const MoveId('thunderbolt'),
              const VersionGroupId('black-white'),
            )!
            .power,
        95,
      );
      expect(
        details
            .moveProfile(
              const MoveId('thunderbolt'),
              const VersionGroupId('x-y'),
            )!
            .power,
        90,
      );
    });

    test('damage class follows the type up to Gen 3', () {
      // Bite was Normal (physical) in Gen 1 and became Dark (special up to Gen 3).
      expect(
        details
            .moveProfile(
              const MoveId('bite'),
              const VersionGroupId('red-blue'),
            )!
            .type,
        PokemonType.normal,
      );
      final gen3 = details.moveProfile(
        const MoveId('bite'),
        const VersionGroupId('ruby-sapphire'),
      )!;
      expect(gen3.type, PokemonType.dark);
      expect(gen3.damageClass, DamageClass.special);
      expect(
        details
            .moveProfile(
              const MoveId('bite'),
              const VersionGroupId('diamond-pearl'),
            )!
            .damageClass,
        DamageClass.physical,
      );
    });

    test('moves only exist from their generation', () {
      expect(
        details.moveProfile(
          const MoveId('moonblast'),
          const VersionGroupId('black-white'),
        ),
        isNull,
      );
      expect(
        details.moveProfile(
          const MoveId('moonblast'),
          const VersionGroupId('x-y'),
        ),
        isNotNull,
      );
    });
  });

  group('Availability', () {
    test('Mega forms only from X/Y', () {
      expect(
        profile('venusaur-mega', 'black-white').availability,
        DataAvailability.confirmedUnavailable,
      );
    });

    test('forms with learnsets count as confirmed', () {
      expect(
        profile('raichu-alola', 'sun-moon').availability,
        DataAvailability.confirmedAvailable,
      );
      expect(
        profile('raichu-alola', 'x-y').availability,
        DataAvailability.confirmedUnavailable,
      );
    });

    test('missing data are gaps, not unavailability', () {
      // A game the catalog knows nothing about says nothing about a form.
      expect(profile('pikachu', 'unknown-game').availability.isGap, isTrue);
    });

    test('no form is left unresearched in any game', () {
      for (final c in details.coverage()) {
        final gaps = [
          for (final f in catalog.forms.values)
            if (f.profileFor(c.versionGroup).availability.isGap) f.id.value,
        ];
        expect(gaps, isEmpty, reason: c.versionGroup.value);
        expect(c.formsGaps, 0, reason: c.versionGroup.value);
      }
    });

    DataAvailability at(String form, String group) =>
        profile(form, group).availability;

    test('complete roster: species without data is not in the game', () {
      // Ekans is not in Sword/Shield, Pikachu is.
      expect(
        at('ekans', 'sword-shield'),
        DataAvailability.confirmedUnavailable,
      );
      expect(
        at('pikachu', 'sword-shield'),
        DataAvailability.confirmedAvailable,
      );
    });

    test('roster from game sprites where learnsets are incomplete', () {
      expect(
        at('mew', 'legends-arceus'),
        DataAvailability.confirmedUnavailable,
      );
      expect(
        at('mew', 'brilliant-diamond-shining-pearl'),
        DataAvailability.confirmedAvailable,
      );
    });

    test('roster by regional Dex (Champions)', () {
      expect(at('clefable', 'champions'), DataAvailability.confirmedAvailable);
      expect(
        at('clefairy', 'champions'),
        DataAvailability.confirmedUnavailable,
      );
    });

    test('battle forms only with their game mechanic', () {
      expect(
        at('venusaur-mega', 'scarlet-violet'),
        DataAvailability.confirmedUnavailable,
      );
      expect(
        at('venusaur-gmax', 'scarlet-violet'),
        DataAvailability.confirmedUnavailable,
      );
      expect(
        at('venusaur-gmax', 'sword-shield'),
        DataAvailability.confirmedAvailable,
      );
    });

    test('game-exclusive forms', () {
      expect(
        at('pikachu-starter', 'sword-shield'),
        DataAvailability.confirmedUnavailable,
      );
      expect(
        at('pikachu-cosplay', 'sun-moon'),
        DataAvailability.confirmedUnavailable,
      );
    });

    test('expansions inherit the base game', () {
      expect(
        at('pikachu', 'the-isle-of-armor'),
        DataAvailability.confirmedAvailable,
      );
      expect(
        at('ekans', 'the-crown-tundra'),
        DataAvailability.confirmedUnavailable,
      );
    });
  });

  group('In-game texts', () {
    test('every species has a category and an entry in all UI languages', () {
      for (final s in catalog.species.values) {
        final entries = details.dexEntries(s.id);
        for (final lang in ['de', 'en', 'fr', 'es', 'it']) {
          expect(s.genus.has(lang), isTrue, reason: '${s.id.value} $lang');
          expect(
            entries.any((e) => e.text.has(lang)),
            isTrue,
            reason: '${s.id.value} $lang',
          );
        }
      }
      expect(
        catalog.species[const SpeciesId('pikachu')]!.genus('de'),
        'Maus-Pokémon',
      );
    });

    test('entries are chronological and clean', () {
      final entries = details.dexEntries(const SpeciesId('pikachu'));
      expect(entries.first.version.value, 'red');
      final order = [
        for (final e in entries)
          catalog.contextFor(e.version).versionGroup.order,
      ];
      expect(order, [...order]..sort());
      for (final e in entries) {
        for (final text in e.text.allValues) {
          expect(text, isNot(matches(r'[\x00-\x1f\u00ad]')));
        }
      }
    });

    test('games without own entries: base game, otherwise the newest', () {
      String? source(String species, String version) => dexEntryFor(
        details.dexEntries(SpeciesId(species)),
        ctx(version).version,
        'de',
      )?.version.value;
      expect(source('pikachu', 'red'), 'red');
      expect(source('pikachu', 'the-crown-tundra-shield'), 'shield');
      final newest = details.dexEntries(const SpeciesId('ekans')).last;
      expect(source('ekans', 'champions'), newest.version.value);
      expect(source('ekans', 'national'), newest.version.value);
    });

    test('moves and abilities have descriptions, no placeholders', () {
      final bolt = details.moveDescriptions(const MoveId('thunderbolt'));
      expect(bolt.first.versionGroup.value, 'gold-silver');
      expect(bolt.last.text.has('de'), isTrue);
      // Cut in the newest games: only real descriptions are left.
      final newest = details
          .moveDescriptions(const MoveId('hidden-power'))
          .last;
      expect(newest.text('en'), isNot(contains('can’t be used')));
      expect(
        details.abilityDescriptions(const AbilityId('static')),
        isNotEmpty,
      );
      expect(details.moveDescriptions(const MoveId('?')), isEmpty);
    });

    test('profile data', () {
      final pikachu = catalog.species[const SpeciesId('pikachu')]!;
      expect(pikachu.genderRate, 4);
      expect(pikachu.captureRate, 190);
      expect([for (final g in pikachu.eggGroups) g('de')], ['Feld', 'Fee']);
      expect(
        catalog.species[const SpeciesId('magnemite')]!.genderRate,
        Species.genderless,
      );
      final form = catalog.forms[const FormId('pikachu')]!;
      expect((form.height, form.weight), (4, 60));
      expect(form.evYield, {Stat.speed: 2});
      expect(
        catalog.forms[const FormId('venusaur-gmax')]!.weight,
        isNull,
        reason: 'the games show none',
      );
    });
  });

  group('Items, move mechanics and form triggers', () {
    test('item texts, prices and holders', () {
      final texts = details.itemDescriptions(const ItemId('light-ball'));
      expect(texts, isNotEmpty);
      expect(texts.last.text.has('de'), isTrue);
      final prices = details.itemPrices(const ItemId('great-ball'));
      expect(prices, isNotEmpty);
      expect(prices.every((p) => (p.buy ?? 0) > 0), isTrue);
      final order = [
        for (final p in prices) catalog.versionGroups[p.versionGroup]!.order,
      ];
      expect(order, [...order]..sort());
      expect(details.itemDescriptions(const ItemId('?')), isEmpty);
      expect(
        details
            .holdersOf(const ItemId('light-ball'), const GameVersionId('black'))
            .map((h) => h.form.value),
        contains('pikachu'),
      );
    });

    test('held items: per game, newest game, gap without any data', () {
      const pikachu = FormId('pikachu');
      final held = details.heldItemsOf(pikachu, const GameVersionId('black'));
      expect(held.map((h) => h.item.value), contains('light-ball'));
      expect(held.every((h) => h.chance > 0 && h.chance <= 100), isTrue);
      expect(details.newestHeldItemVersion(pikachu), isNotNull);
      expect(details.hasHeldItemData(const GameVersionId('black')), isTrue);
      expect(details.hasHeldItemData(const GameVersionId('scarlet')), isFalse);
      expect(
        NationalCatalogDetails(
          details,
          catalog,
        ).heldItemsOf(pikachu, NationalDex.versionId),
        isNotEmpty,
      );
    });

    test('expansions use the learnsets of their base game', () {
      const pikachu = FormId('pikachu');
      for (final (expansion, base) in const [
        ('the-indigo-disk', 'scarlet-violet'),
        ('the-crown-tundra', 'sword-shield'),
        ('mega-dimension', 'legends-za'),
      ]) {
        final own = details.learnset(pikachu, VersionGroupId(expansion));
        expect(own, isNotEmpty, reason: expansion);
        expect(
          own.map((e) => (e.move, e.method, e.level)),
          details
              .learnset(pikachu, VersionGroupId(base))
              .map((e) => (e.move, e.method, e.level)),
        );
      }
      expect(
        details.learnersOf(
          const MoveId('thunderbolt'),
          const VersionGroupId('the-teal-mask'),
        ),
        isNotEmpty,
      );
    });

    test('machines name their move per game', () {
      final item = catalog.items.values.firstWhere(
        (i) => details.machineMoves(i.id).isNotEmpty,
      );
      for (final (_, move) in details.machineMoves(item.id)) {
        expect(catalog.moves, contains(move));
      }
    });

    test('move mechanics', () {
      final bolt = details.moveMechanics(const MoveId('thunderbolt'))!;
      expect(bolt.target, 'selected-pokemon');
      expect(bolt.flags, contains('protect'));
      expect(bolt.effect!.ailment, 'paralysis');
      expect(bolt.effect!.ailmentChance, 10);
      expect(bolt.effect!.isPlain, isFalse);
      expect(details.moveMechanics(const MoveId('?')), isNull);
    });

    test('Mega Stone and form refer to each other', () {
      const mega = FormId('venusaur-mega');
      final trigger = details.formTriggers(mega).single;
      expect(trigger.kind, 'held-item');
      expect(trigger.item, const ItemId('venusaurite'));
      expect(
        details.formsOfItem(trigger.item!).map((t) => t.form),
        contains(mega),
      );
      expect(details.formTriggers(const FormId('venusaur')), isEmpty);
    });

    test('experience to level 100', () {
      expect(catalog.species[const SpeciesId('pikachu')]!.experience, 1000000);
    });
  });

  group('Evolutions', () {
    List<String> family(String form, String version) => [
      for (final e in queries.detail(FormId(form), ctx(version)).evolutions)
        '${e.from.id.value}>${e.to.id.value}',
    ];

    test('Alolan Raichu replaces Raichu in Sun/Moon', () {
      expect(family('pikachu', 'sun'), contains('pikachu>raichu-alola'));
      expect(family('pikachu', 'sun'), isNot(contains('pikachu>raichu')));
      expect(family('pikachu', 'x'), contains('pikachu>raichu'));
      expect(family('pikachu', 'x'), isNot(contains('pikachu>raichu-alola')));
    });

    test('Magnezone: location depends on the game', () {
      AtLocation? location(String version) {
        final edge = queries
            .detail(const FormId('magneton'), ctx(version))
            .evolutions
            .firstWhere((e) => e.to.id.value == 'magnezone');
        return edge.condition is AtLocation
            ? edge.condition as AtLocation
            : null;
      }

      expect(location('diamond')!.location.value, 'mt-coronet');
      expect(location('x')!.location.value, 'kalos-route-13');
      expect(
        catalog.locationNames[const LocationId('mt-coronet')]!('de'),
        isNotEmpty,
      );
    });

    test('places of Kalos are not in Legends: Z-A', () {
      final ways = queries
          .detail(const FormId('magneton'), ctx('legends-za'))
          .evolutions
          .where((e) => e.to.id.value == 'magnezone');
      expect(ways.where((e) => e.condition is AtLocation), isEmpty);
    });

    test('Eevee has several evolutions', () {
      expect(family('eevee', 'red').length, 3);
    });
  });

  group('Learnsets', () {
    test('Pikachu in Red/Blue: level-up and machines', () {
      final entries = details.learnset(
        const FormId('pikachu'),
        const VersionGroupId('red-blue'),
      );
      final thundershock = entries.firstWhere(
        (e) => e.move.value == 'thunder-shock',
      );
      expect(thundershock.method, LearnMethod.levelUp);
      final machines = entries.where((e) => e.method == LearnMethod.machine);
      expect(machines, isNotEmpty);
      expect(machines.every((e) => e.machine != null), isTrue);
    });

    test('who learns a move', () {
      final learners = details.learnersOf(
        const MoveId('thunderbolt'),
        const VersionGroupId('red-blue'),
      );
      expect(
        learners.map((l) => l.form.value),
        containsAll(['pikachu', 'raichu']),
      );
    });

    test('move history is chronological', () {
      final history = details.moveHistory(const MoveId('thunderbolt'));
      final orders = [
        for (final (g, _) in history) catalog.versionGroups[g]!.order,
      ];
      expect(orders, orderedEquals([...orders]..sort()));
    });
  });

  group('Search', () {
    test('moves across languages by prefix', () {
      final hits = details.searchEntities('donnerbl');
      expect(hits.first, const EntityHit(EntityKind.move, 'thunderbolt'));
      expect(details.searchEntities('Thunderbolt').first.id, 'thunderbolt');
    });

    test('abilities and items', () {
      expect(
        details.searchEntities('Notdünger').first,
        const EntityHit(EntityKind.ability, 'overgrow'),
      );
      expect(
        details.searchEntities('Donnerstein'),
        contains(const EntityHit(EntityKind.item, 'thunder-stone')),
      );
    });

    test('special characters in the query are harmless', () {
      expect(
        details.searchEntities('"; DROP TABLE move; --'),
        isA<List<EntityHit>>(),
      );
      expect(details.searchEntities('   '), isEmpty);
    });
  });

  group('Locations', () {
    List<String> locationsOf(String form, String version) => [
      for (final e in details.encountersOf(
        FormId(form),
        GameVersionId(version),
      ))
        catalog.locationAreas[e.area]!.location.value,
    ];

    test('Pikachu in Red: Viridian Forest and Power Plant', () {
      expect(
        locationsOf('pikachu', 'red'),
        containsAll(['viridian-forest', 'kanto-power-plant']),
      );
      final forest = details
          .encountersOf(const FormId('pikachu'), const GameVersionId('red'))
          .firstWhere(
            (e) =>
                catalog.locationAreas[e.area]!.location.value ==
                'viridian-forest',
          );
      expect(forest.minLevel, 3);
      expect(forest.maxLevel, 5);
      expect(forest.chance, inInclusiveRange(1, 100));
      expect(catalog.encounterMethods[forest.method]!.name('de'), isNotEmpty);
    });

    test('version exclusives: Ekans only in Red, Sandshrew only in Blue', () {
      expect(locationsOf('ekans', 'red'), isNotEmpty);
      expect(locationsOf('ekans', 'blue'), isEmpty);
      expect(locationsOf('sandshrew', 'blue'), isNotEmpty);
      expect(locationsOf('sandshrew', 'red'), isEmpty);
    });

    test('gifts are listed as their own method', () {
      final starter = details.encountersOf(
        const FormId('bulbasaur'),
        const GameVersionId('red'),
      );
      expect(starter.map((e) => e.method.value), contains('gift'));
    });

    test('a location shows all encounters of the version', () {
      final forest = details.encountersAt(
        const LocationId('viridian-forest'),
        const GameVersionId('red'),
      );
      expect(forest.map((e) => e.form.value), contains('pikachu'));
      expect(
        details.locationsWithEncounters(const GameVersionId('red')),
        contains(const LocationId('viridian-forest')),
      );
      expect(
        catalog.locations[const LocationId('viridian-forest')]!.region,
        const RegionId('kanto'),
      );
    });

    test(
      'missing location data is detected, not treated as "not catchable"',
      () {
        expect(details.hasEncounterData(const GameVersionId('red')), isTrue);
        expect(
          details.hasEncounterData(const GameVersionId('scarlet')),
          isFalse,
        );
        final sv = details.coverage().firstWhere(
          (c) => c.versionGroup.value == 'scarlet-violet',
        );
        expect(sv.encounterEntries, 0);
        final rb = details.coverage().firstWhere(
          (c) => c.versionGroup.value == 'red-blue',
        );
        expect(rb.encounterEntries, greaterThan(0));
      },
    );
  });

  group('Breeding', () {
    test('rulesets know breeding only from Gen 2 and not in special games', () {
      expect(ctx('red').ruleset.hasBreeding, isFalse);
      expect(ctx('gold').ruleset.hasBreeding, isTrue);
      expect(ctx('lets-go-pikachu').ruleset.hasBreeding, isFalse);
      expect(ctx('scarlet').ruleset.hasBreeding, isTrue);
    });

    test('hatchability per species', () {
      // Pichu is "undiscovered" itself but hatches from Pikachu/Raichu eggs.
      expect(catalog.species[const SpeciesId('pichu')]!.hatchable, isTrue);
      expect(catalog.species[const SpeciesId('eevee')]!.hatchable, isTrue);
      expect(catalog.species[const SpeciesId('magnemite')]!.hatchable, isTrue);
    });
  });

  group('Acquisition via trades and events', () {
    late AcquisitionQueries acquisition;
    setUp(() => acquisition = AcquisitionQueries(catalog, details));
    List<String> sources(String form, String version) => [
      for (final v in acquisition.tradeSources(FormId(form), ctx(version)))
        v.id.value,
    ];

    test('version exclusives: Sandshrew in Red by trade from Blue', () {
      expect(sources('sandshrew', 'red'), contains('blue'));
      expect(sources('ekans', 'blue'), contains('red'));
      expect(sources('sandshrew', 'red'), isNot(contains('red')));
    });

    test('Time Capsule: Gen 1 and 2 trade, Gen 3 not with Gen 1', () {
      final partners = [
        for (final v in acquisition.tradePartners(const GameVersionId('gold')))
          v.id.value,
      ];
      expect(partners, containsAll(['silver', 'crystal', 'red', 'yellow']));
      expect(partners, isNot(contains('ruby')));
      expect(
        acquisition.tradePartners(const GameVersionId('legends-arceus')),
        isEmpty,
      );
    });

    test('no trade for forms that do not exist in the game', () {
      expect(sources('raichu-alola', 'red'), isEmpty);
    });

    test('mythical Pokémon count as event Pokémon', () {
      expect(catalog.species[const SpeciesId('mew')]!.mythical, isTrue);
      expect(acquisition.isEventOnly(const FormId('mew'), ctx('red')), isTrue);
      expect(
        acquisition.isEventOnly(const FormId('pikachu'), ctx('red')),
        isFalse,
      );
    });
  });

  group('Regional Pokédexes (ADR 0017)', () {
    List<String> ids(GameContext c) => [
      for (final d in catalog.pokedexesFor(c.versionGroupId)) d.id.value,
    ];

    test('every game lists its own Pokédexes in order', () {
      expect(ids(ctx('red')), ['kanto']);
      expect(ids(ctx('x')), [
        'kalos-central',
        'kalos-coastal',
        'kalos-mountain',
      ]);
      expect(ids(ctx('scarlet')), ['paldea', 'kitakami', 'blueberry']);
      expect(ids(ctx('colosseum')), isEmpty);
      expect(catalog.pokedexesFor(NationalDex.versionGroupId), isEmpty);
    });

    test('expansions list their own first and never a later expansion', () {
      expect(ids(ctx('the-teal-mask-scarlet')), ['kitakami', 'paldea']);
      expect(ids(ctx('the-indigo-disk-violet')), [
        'blueberry',
        'paldea',
        'kitakami',
      ]);
      expect(ids(ctx('the-isle-of-armor-sword')), ['isle-of-armor', 'galar']);
    });

    test('names are short and localized', () {
      String name(String version, int i) =>
          catalog.pokedexesFor(ctx(version).versionGroupId)[i].name('de');
      expect(name('heartgold', 0), 'Johto');
      expect(name('black', 0), 'Einall');
      expect(name('x', 1), 'Kalos-Küste');
      expect(name('sun', 1), 'Melemele');
      // The edition word is dropped wherever the language puts it.
      String island(String version, String lang) =>
          catalog.pokedexesFor(ctx(version).versionGroupId)[1].name(lang);
      expect(island('sun', 'fr'), 'Mele-Mele');
      expect(island('ultra-sun', 'fr'), 'Mele-Mele');
      expect(island('ultra-moon', 'es'), 'Melemele');
      expect(island('sun', 'en'), 'Melemele');
    });

    test('list follows the regional order and numbers', () {
      final c = ctx('scarlet');
      final paldea = catalog.pokedexesFor(c.versionGroupId).first;
      final items = queries.list(c, pokedex: paldea);
      final defaults = [
        for (final i in items)
          if (i.form.isDefault) (i.species.id.value, i.displayNumber),
      ];
      expect(defaults.take(4), [
        ('jigglypuff', 60),
        ('pichu', 73),
        ('pikachu', 74),
        ('raichu', 75),
      ]);
      // Venusaur only comes to Scarlet via HOME: in the game, not in Paldea.
      expect(defaults.map((d) => d.$1), isNot(contains('venusaur')));
      expect(
        queries.list(c).map((i) => i.species.id.value),
        contains('venusaur'),
      );
      expect(queries.list(c).first.regionalNumber, isNull);
    });

    test('regional numbers of a species in a game', () {
      final numbers = queries.regionalNumbers(
        const SpeciesId('pikachu'),
        ctx('x'),
      );
      expect(
        [for (final (d, n) in numbers) (d.id.value, n)],
        [('kalos-central', 36)],
      );
    });
  });
}
