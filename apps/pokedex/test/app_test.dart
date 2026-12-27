import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:mydex_app/features/reference/compare_page.dart';
import 'package:mydex_app/features/dex/profile_section.dart';
import 'package:mydex_app/features/dex/item_page.dart';
import 'package:mydex_app/features/dex/filter_sheet.dart';
import 'package:mydex_app/app/theme.dart';
import 'package:mydex_app/features/dex/dex_page.dart';
import 'package:mydex_app/app/app.dart';
import 'package:mydex_app/app/backup_files.dart';
import 'package:mydex_app/app/catalog_loader.dart';
import 'package:mydex_app/app/catalog_update.dart';
import 'package:mydex_app/app/overlay.dart';
import 'package:mydex_app/app/overlay_server.dart';
import 'package:mydex_app/app/providers.dart';
import 'package:mydex_app/app/router.dart';
import 'package:mydex_app/app/settings.dart';
import 'package:mydex_app/app/speech.dart';
import 'package:mydex_app/app/sync_config.dart';
import 'package:mydex_app/app/sync_controller.dart';
import 'package:mydex_app/features/dex/detail_sections.dart';
import 'package:mydex_app/features/dex/move_mechanics_section.dart';
import 'package:mydex_app/features/dex/pokemon_detail_page.dart';
import 'package:mydex_app/widgets/game_context_selector.dart';
import 'package:mydex_app/widgets/form_artwork.dart';
import 'package:mydex_app/widgets/motion.dart';
import 'package:mydex_app/widgets/collection_toggles.dart';
import 'package:mydex_app/widgets/search_field.dart';
import 'package:mydex_app/widgets/type_badge.dart';
import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_catalog_store/mydex_catalog_store.dart';
import 'package:mydex_domain/mydex_domain.dart';
import 'package:mydex_sync/mydex_sync.dart';
import 'package:mydex_user_store/mydex_user_store.dart';

// The tests run the app with a German UI (locale `de`), so the German
// localization is exercised; UI texts in `find.text` are therefore German.
const _fixtureDir = '../../data/fixtures';
late String _catalogPath;
late String _mediaPath;
late Directory _tmp;

/// Serves the test catalog as if it were an app asset.
class _FixtureBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final file = switch (key) {
      'assets/catalog/catalog.manifest.json' =>
        '$_fixtureDir/catalog_test.manifest.json',
      'assets/catalog/catalog.sqlite.gz' =>
        '$_fixtureDir/catalog_test.sqlite.gz',
      _ => throw StateError('Unbekanntes Asset $key'),
    };
    return ByteData.sublistView(File(file).readAsBytesSync());
  }
}

class _FixtureMedia implements MediaLoader {
  @override
  Future<MediaLibrary> load() async => SqliteMediaLibrary.open(_mediaPath);
}

class _FixtureRepository implements CatalogRepository {
  @override
  Future<LoadedCatalog> load() async => openLoadedCatalog(_catalogPath);
}

/// In-memory update source.
class _FakeUpdateSource implements CatalogUpdateSource {
  _FakeUpdateSource(this.update, this.pack);
  final Map<String, Object?>? update;
  final List<int> pack;

  @override
  Future<Map<String, Object?>?> catalogUpdate() async => update;

  @override
  Future<List<int>> catalogPack() async => pack;
}

class _Harness {
  final collection = MemoryCollectionRepository();
  final teams = MemoryTeamRepository();
  final presets = MemoryFilterPresetRepository();
  final files = _MemoryFiles();
  final speaker = _FakeSpeaker();
  final syncCore = SyncServerCore(MemorySyncStore());
  final syncConfig = MemorySyncConfigStore();
  final updateKeys = <String>[];
  CatalogUpdateSource updateSource = _FakeUpdateSource(null, const []);
  final dir = Directory.systemTemp.createTempSync('mydex_app_test');
  final extraOverrides = <Override>[];

  Widget build() => ProviderScope(
    overrides: [
      ...extraOverrides,
      catalogRepositoryProvider.overrideWithValue(_FixtureRepository()),
      mediaLoaderProvider.overrideWithValue(_FixtureMedia()),
      backupFilesProvider.overrideWithValue(files),
      speakerProvider.overrideWithValue(speaker),
      syncTransportFactoryProvider.overrideWithValue(
        (url, token) => _CoreTransport(syncCore, token),
      ),
      syncKdfIterationsProvider.overrideWithValue(1000),
      catalogUpdateKeysProvider.overrideWith((ref) => updateKeys),
      catalogUpdateSourceFactoryProvider.overrideWithValue(
        (url, token) => updateSource,
      ),
      syncKeyDerivationProvider.overrideWithValue(SyncKey.derive),
      appStorageProvider.overrideWithValue(
        AppStorage.custom(
          collection: collection,
          preferences: JsonPreferencesRepository(File('${dir.path}/p.json')),
          catalogDirectory: Directory('${dir.path}/catalog'),
          teams: teams,
          presets: presets,
          syncConfig: syncConfig,
        ),
      ),
    ],
    child: const MyDexApp(),
  );
}

/// In-memory sync server; only the token "secret" is valid.
class _CoreTransport implements SyncTransport {
  _CoreTransport(this.core, this.token);
  final SyncServerCore core;
  final String token;

  void _check() {
    if (token != 'secret') throw const SyncProtocolException('unauthorized');
  }

  @override
  Future<SyncResponse> sync(SyncRequest request) async {
    _check();
    return SyncResponse.fromJson(
      core.handle('konto', SyncRequest.fromJson(request.toJson())).toJson(),
    );
  }

  @override
  Future<void> deleteAccountData() async {
    _check();
    core.wipe('konto');
  }
}

/// Records read-aloud texts; output runs until [finish] or `stop`.
class _FakeSpeaker implements Speaker {
  final spoken = <(String, String)>[];
  Completer<void>? _running;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<void> speak(String text, {required String language}) {
    spoken.add((text, language));
    return (_running = Completer<void>()).future;
  }

  void finish() => _running?.complete();

  @override
  Future<void> stop() async {
    final running = _running;
    _running = null;
    if (running != null && !running.isCompleted) running.complete();
  }
}

/// Records the overlay server instead of opening a socket.
class _FakeOverlayServer extends OverlayServer {
  _FakeOverlayServer({required super.content, required super.sprite});

  int? started;
  var stopped = false;

  @override
  int? get port => started;

  @override
  Future<int> start(int port) async => started = port;

  @override
  Future<void> stop() async => stopped = true;
}

class _MemoryFiles implements BackupFiles {
  Uint8List? stored;

  @override
  Future<bool> save(Uint8List bytes, String fileName) async {
    stored = bytes;
    return true;
  }

  @override
  Future<Uint8List?> open() async => stored;
}

Future<_Harness> _pump(
  WidgetTester tester,
  Size size, {
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.localesTestValue = const [Locale('de')];
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  final h = _Harness()..extraOverrides.addAll(overrides);
  addTearDown(() => h.dir.deleteSync(recursive: true));
  await tester.pumpWidget(h.build());
  await tester.pumpAndSettle();
  return h;
}

/// The game selector hides its tooltip from semantics; `find.byTooltip` does
/// not know such tooltips of material_ui.
final _gameSelector = find.byWidgetPredicate(
  (w) => w is Tooltip && w.message == 'Spiel',
);

Future<void> _selectGame(WidgetTester tester, String name) async {
  await tester.tap(_gameSelector.first);
  await tester.pumpAndSettle();
  // The picker filters its games by the search text; newest games come
  // first, so for versions with the same name (e.g. Japanese editions) the
  // first match is the intended one.
  final picker = find.byKey(gamePickerKey);
  await tester.enterText(
    find.descendant(of: picker, matching: find.byType(TextField)),
    name,
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find
        .descendant(
          of: picker,
          matching: find.ancestor(
            of: find.text(name),
            matching: find.byType(GameTile),
          ),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

/// The vertical scroll view of the visible Pokémon detail.
Finder _detailScrollable() => find
    .descendant(
      of: find.byType(PokemonDetailView),
      matching: find.byType(Scrollable),
    )
    .first;

/// Opens a tab of the visible Pokémon detail.
Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(TabBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

Future<void> _search(WidgetTester tester, String query) async {
  await tester.enterText(find.byType(SearchField), query);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    _tmp = Directory.systemTemp.createTempSync('mydex_app_catalog');
    final manifest = CatalogPackManifest.fromJson(
      jsonDecode(
            File('$_fixtureDir/catalog_test.manifest.json').readAsStringSync(),
          )
          as Map<String, Object?>,
    );
    _catalogPath = (await CatalogInstaller(_tmp).install(
      manifest,
      File('$_fixtureDir/catalog_test.sqlite.gz').readAsBytesSync(),
    )).path;
    final mediaManifest = CatalogPackManifest.fromJson(
      jsonDecode(
            File('$_fixtureDir/media_test.manifest.json').readAsStringSync(),
          )
          as Map<String, Object?>,
    );
    _mediaPath =
        (await CatalogInstaller(
              Directory.systemTemp.createTempSync('mydex_app_media'),
              format: PackFormat.media,
            ).install(
              mediaManifest,
              File('$_fixtureDir/media_test.sqlite.gz').readAsBytesSync(),
            ))
            .path;
  });
  tearDownAll(() => _tmp.deleteSync(recursive: true));

  test(
    'mitgeliefertes Paket wird beim ersten Start installiert und geladen',
    () async {
      final dir = Directory.systemTemp.createTempSync('mydex_bundle');
      addTearDown(() => dir.deleteSync(recursive: true));
      final repo = BundledCatalogRepository(dir, bundle: _FixtureBundle());
      final loaded = await repo.load();
      expect(loaded.snapshot.forms, isNotEmpty);
      expect(repo.installError, isNull);
      loaded.details.close();
      // Second start: already installed, no unpacking needed.
      final again = await BundledCatalogRepository(
        dir,
        bundle: _FixtureBundle(),
      ).load();
      expect(again.snapshot.revision, loaded.snapshot.revision);
      again.details.close();
    },
  );

  testWidgets('phone: search, open detail, mark as caught', (tester) async {
    final h = await _pump(tester, const Size(400, 860));
    expect(find.byType(NavigationBar), findsOneWidget);

    await _search(tester, 'charizard');
    expect(find.text('Glurak'), findsOneWidget);
    expect(find.text('Pikachu'), findsNothing);

    await tester.tap(find.widgetWithText(PokemonRow, 'Glurak'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gefangen'));
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    // The app opens on the International Pokédex: its marks are global.
    expect(container.read(isNationalProvider), isTrue);
    final entries = await h.collection.loadAll();
    const key = CollectionKey(scope: GlobalScope(), form: FormId('charizard'));
    expect(entries[key]?.caught, isTrue);
    expect(entries[key]?.seen, isTrue);
  });

  testWidgets(
    'switching games changes type, stats and abilities consistently',
    (tester) async {
      await _pump(tester, const Size(500, 2400));
      // Clefairy is not in the roster of Champions (newest game).
      await _selectGame(tester, 'Rot');
      await _search(tester, 'Piepi');
      await tester.tap(find.widgetWithText(PokemonRow, 'Piepi'));
      await tester.pumpAndSettle();

      await _selectGame(tester, 'Rot');
      expect(find.text('Normal'), findsWidgets);
      expect(find.text('Spezial'), findsOneWidget);
      expect(
        find.text('In dieser Generation gibt es keine Fähigkeiten.'),
        findsOneWidget,
      );

      await _selectGame(tester, 'X');
      expect(find.text('Fee'), findsWidgets);
      expect(find.text('Sp.-Ang.'), findsOneWidget);
      expect(find.text('Magieschild'), findsOneWidget);
    },
  );

  testWidgets('moves: learnset, move page and history', (tester) async {
    await _pump(tester, const Size(500, 1400));
    await _selectGame(tester, 'Rot');
    await _search(tester, 'Pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();
    await _openTab(tester, 'Attacken');

    final scrollable = _detailScrollable();
    await tester.scrollUntilVisible(
      find.text('Donnerschock'),
      300,
      scrollable: scrollable,
    );
    expect(find.textContaining('Levelaufstieg'), findsOneWidget);
    await tester.ensureVisible(find.text('Donnerschock'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Donnerschock'));
    await tester.pumpAndSettle();

    expect(find.text('Stärke'), findsOneWidget);
    expect(
      find.text('Speziell'),
      findsOneWidget,
      reason: 'Electric was special up to Gen 3',
    );
    expect(find.widgetWithText(ActionChip, 'Raichu'), findsOneWidget);
  });

  testWidgets('search finds moves and shows their changes', (tester) async {
    await _pump(tester, const Size(500, 1400));
    await _search(tester, 'Donnerblitz');
    expect(find.text('Attacken'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Donnerblitz'));
    await tester.pumpAndSettle();
    expect(find.text('Änderungen zwischen den Spielen'), findsOneWidget);
    expect(find.textContaining('Stärke 95'), findsOneWidget);
    expect(find.textContaining('Stärke 90'), findsOneWidget);
  });

  testWidgets('desktop: sidebar, list and detail side by side', (tester) async {
    await _pump(tester, const Size(1280, 900));
    expect(find.byType(NavigationBar), findsNothing);
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).extended,
      isTrue,
    );
    expect(find.text('Offline verfügbar'), findsOneWidget);
    expect(find.text('Wähle ein Pokémon aus der Liste.'), findsOneWidget);

    await _selectGame(tester, 'Rot');
    await _search(tester, 'Evoli');
    await tester.tap(find.widgetWithText(PokemonRow, 'Evoli'));
    await tester.pumpAndSettle();
    // Pokédex screen with artwork and number in the detail next to the list.
    expect(find.byType(PokemonHeader), findsOneWidget);
    expect(find.text('#0133'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Entwicklung'),
      300,
      scrollable: _detailScrollable(),
    );
    expect(
      find.text('Entwicklung'),
      findsOneWidget,
      reason: 'detail next to the list',
    );
    expect(find.text('Evoli'), findsAtLeastNWidgets(2));
    expect(find.byType(SearchField), findsOneWidget);
  });

  testWidgets('data status shows source and coverage', (tester) async {
    await _pump(tester, const Size(500, 1200));
    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Datenstand und Abdeckung'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Datenstand und Abdeckung'));
    await tester.pumpAndSettle();
    expect(find.textContaining('PokéAPI'), findsOneWidget);
    expect(find.textContaining('bestätigt'), findsWidgets);
  });

  testWidgets('locations on the Pokémon page and as their own section', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 1600));
    await _selectGame(tester, 'Rot');
    await _search(tester, 'Pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();

    final scrollable = _detailScrollable();
    await tester.scrollUntilVisible(
      find.text('Vertania-Wald'),
      300,
      scrollable: scrollable,
    );
    expect(find.text('Fundorte und Beschaffung'), findsOneWidget);
    // Scroll it up so that the navigation bar does not cover it.
    await tester.ensureVisible(find.text('Vertania-Wald'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vertania-Wald'));
    await tester.pumpAndSettle();
    expect(find.text('Kanto'), findsOneWidget);
    expect(find.text('Pikachu'), findsWidgets);

    // Own navigation section with all locations of the version.
    await tester.tap(find.text('Fundorte').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(SearchField).last, 'vertania');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Vertania-Wald'), findsOneWidget);
  });

  testWidgets(
    'without location data a hint appears instead of "not catchable"',
    (tester) async {
      await _pump(tester, const Size(500, 1200));
      await _selectGame(tester, 'Karmesin');
      await tester.tap(find.text('Fundorte').last);
      await tester.pumpAndSettle();
      expect(
        find.text('Für Karmesin liegen noch keine Fundortdaten vor.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('regional Pokédex: own order and numbers, all in game', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 1600));
    await _selectGame(tester, 'Karmesin');
    for (final dex in ['Paldea', 'Kitakami', 'Blaubeer-Akademie']) {
      expect(find.widgetWithText(ChoiceChip, dex), findsOneWidget);
    }
    // Paldea is preselected: regional order and three-digit numbers.
    final rows = find.byType(PokemonRow);
    expect(
      find.descendant(of: rows.first, matching: find.text('Pummeluff')),
      findsOneWidget,
    );
    expect(find.text('#060'), findsOneWidget);
    // Numbers mean the numbers shown in the regional Pokédex.
    await _search(tester, '74');
    expect(find.widgetWithText(PokemonRow, 'Pikachu'), findsOneWidget);
    await _search(tester, '#025');
    expect(find.widgetWithText(PokemonRow, 'Pikachu'), findsNothing);
    await _search(tester, 'Bisasam');
    expect(find.widgetWithText(PokemonRow, 'Bisasam'), findsNothing);

    // Blueberry has Bulbasaur under its own number.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Blaubeer-Akademie'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(PokemonRow, 'Bisasam'), findsOneWidget);
    expect(find.text('#164'), findsOneWidget);

    // Every Pokémon of the game, by national number; the choice is kept.
    await tester.ensureVisible(
      find.widgetWithText(ChoiceChip, 'Alle im Spiel'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Alle im Spiel'));
    await tester.pumpAndSettle();
    expect(find.text('#0001'), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    expect(
      container.read(settingsProvider).dexScopes['scarlet'],
      AppSettings.allPokemonScope,
    );

    // The detail page names the regional numbers of the game.
    await _search(tester, 'Pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();
    expect(find.text('Paldea #074'), findsOneWidget);
  });

  testWidgets('games without a regional Pokédex show no selector', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 1200));
    expect(find.byType(ChoiceChip), findsNothing, reason: 'International');
    await _selectGame(tester, 'Colosseum');
    expect(find.byType(ChoiceChip), findsNothing);
  });

  testWidgets('stream overlay: switch on, URL, live team content', (
    tester,
  ) async {
    final servers = <_FakeOverlayServer>[];
    final h = await _pump(
      tester,
      const Size(500, 1600),
      overrides: [
        overlaySupportedProvider.overrideWithValue(true),
        overlayServerFactoryProvider.overrideWithValue(
          (content, sprite) =>
              _FakeOverlayServer(content: content, sprite: sprite)
                ..let(servers.add),
        ),
      ],
    );
    await h.teams.save(
      Team(
        id: 'stream',
        name: 'Stream-Team',
        version: const GameVersionId('scarlet'),
        members: const [
          TeamMember(form: FormId('pikachu'), nickname: 'Blitz', level: 42),
          TeamMember(form: FormId('eevee'), shiny: true),
        ],
        updatedAt: DateTime(2026, 12, 1),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    container.invalidate(teamsProvider);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mehr').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Stream-Overlay (OBS)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Stream-Overlay (OBS)'));
    await tester.pumpAndSettle();
    expect(servers, isEmpty, reason: 'off by default');

    await tester.tap(find.widgetWithText(SwitchListTile, 'Overlay-Server'));
    await tester.pumpAndSettle();
    expect(servers.single.started, AppSettings.defaultOverlayPort);
    expect(find.text('Läuft auf Port 47474'), findsOneWidget);
    expect(find.text('http://127.0.0.1:47474/'), findsOneWidget);
    expect(container.read(settingsProvider).overlayEnabled, isTrue);

    // The page shows the latest team with nickname, level and types.
    final content = servers.single.content();
    expect(content['team'], 'Stream-Team');
    expect(content['partySize'], 6);
    final members = (content['members']! as List).cast<Map<String, Object?>>();
    expect(members.map((m) => m['name']), ['Blitz', 'Evoli']);
    expect(members.first['levelLabel'], 'Lv. 42');
    expect(members.first['types'], [
      {'key': 'electric', 'name': 'Elektro', 'color': '#f7d02c'},
    ]);
    expect(members.last['sprite'], 'sprite/eevee?v=scarlet&shiny=1');
    expect(content['mediaReady'], isTrue);

    // Display options end up in the URL.
    await tester.tap(find.text('Spalte'));
    await tester.pumpAndSettle();
    expect(find.text('http://127.0.0.1:47474/?layout=column'), findsOneWidget);

    // A changed team shows up on the next request, with a new revision.
    final before = content['revision'];
    await container
        .read(teamsProvider.notifier)
        .save(
          (await h.teams.loadAll()).single.copyWith(
            members: const [TeamMember(form: FormId('pikachu'))],
            updatedAt: DateTime(2026, 12, 2),
          ),
        );
    final after = servers.single.content();
    expect((after['members']! as List).length, 1);
    expect(after['revision'], isNot(before));

    // Switching off stops the server.
    await tester.tap(find.widgetWithText(SwitchListTile, 'Overlay-Server'));
    await tester.pumpAndSettle();
    expect(servers.single.stopped, isTrue);
    expect(find.text('Aus'), findsOneWidget);
  });

  testWidgets('create a team, add Pokémon, validate and analyse', (
    tester,
  ) async {
    final h = await _pump(tester, const Size(500, 1600));
    await _selectGame(tester, 'Rot');
    await tester.tap(find.text('Teams').last);
    await tester.pumpAndSettle();
    expect(find.text('Stelle dein erstes Team zusammen'), findsOneWidget);

    await tester.tap(find.text('Neues Team'));
    await tester.pumpAndSettle();
    expect(find.text('Spiel: Rot'), findsOneWidget);
    expect(find.text('0 von 6 Pokémon'), findsOneWidget);

    await tester.tap(find.text('Pokémon hinzufügen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(SearchField).last, 'Pikachu');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Pikachu').first);
    await tester.pumpAndSettle();

    expect(find.text('1 von 6 Pokémon'), findsOneWidget);
    expect(find.text('Gültig'), findsOneWidget);
    expect(find.text('Typanalyse'), findsOneWidget);
    expect(find.textContaining('schwach'), findsWidgets);

    final saved = (await h.teams.loadAll()).single;
    expect(saved.version, const GameVersionId('red'));
    final member = saved.members.single;
    expect(member.form, const FormId('pikachu'));
    expect(member.ability, isNull, reason: 'Gen 1 has no abilities');
    expect(
      member.moves,
      isNotEmpty,
      reason: 'level-up moves up to Lv. 50 preselected',
    );
    expect(member.moves.length, lessThanOrEqualTo(4));

    // Open the member: Gen 1 shows DVs and no nature/item/ability.
    await tester.tap(find.textContaining('Lv. 50').first);
    await tester.pumpAndSettle();
    expect(find.text('DVs'), findsOneWidget);
    expect(find.text('Wesen'), findsNothing);
    expect(find.text('Getragenes Item'), findsNothing);
    expect(find.text('Berechnete Werte'), findsOneWidget);
  });

  testWidgets('modern games: ability, nature and item in the editor', (
    tester,
  ) async {
    final h = await _pump(tester, const Size(500, 2000));
    await _selectGame(tester, 'X');
    await tester.tap(find.text('Teams').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Neues Team'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pokémon hinzufügen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(SearchField).last, 'Glurak');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Glurak').first);
    await tester.pumpAndSettle();

    final member = (await h.teams.loadAll()).single.members.single;
    expect(
      member.ability,
      const AbilityId('blaze'),
      reason: 'first regular ability',
    );

    await tester.tap(find.textContaining('Lv. 50').first);
    await tester.pumpAndSettle();
    expect(find.text('Wesen'), findsOneWidget);
    expect(find.text('Getragenes Item'), findsOneWidget);
    expect(find.text('EVs'), findsOneWidget);
    expect(find.text('Summe 0 / 510'), findsOneWidget);
  });

  testWidgets('combine filters and save them as a preset', (tester) async {
    final h = await _pump(tester, const Size(500, 1400));
    await _selectGame(tester, 'Rot');
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Feuer'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Anwenden'));
    await tester.tap(find.text('Anwenden'));
    await tester.pumpAndSettle();

    expect(find.text('Filter (1)'), findsOneWidget);
    expect(find.widgetWithText(PokemonRow, 'Glumanda'), findsOneWidget);
    expect(find.widgetWithText(PokemonRow, 'Pikachu'), findsNothing);

    // Save as a preset.
    await tester.tap(find.text('Filter (1)'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Als Vorlage speichern'));
    await tester.tap(find.text('Als Vorlage speichern'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Feuer');
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect((await h.presets.loadAll()).single.filter.types, {PokemonType.fire});

    // Deselecting the preset resets the filter.
    await tester.drag(
      find.descendant(
        of: find.byType(FilterBar),
        matching: find.byType(ListView),
      ),
      const Offset(-300, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Feuer'));
    await tester.pumpAndSettle();
    expect(find.text('Filter'), findsOneWidget);
    expect(find.widgetWithText(PokemonRow, 'Bisasam'), findsOneWidget);
  });

  testWidgets('global checklist combines all games', (tester) async {
    final h = await _pump(tester, const Size(500, 1400));
    final at = DateTime.utc(2026, 1, 15);
    await h.collection.put(
      CollectionEntry(
        key: const CollectionKey(
          scope: GameScope(GameVersionId('red')),
          form: FormId('bulbasaur'),
        ),
        updatedAt: at,
      ).withCaught(true, at),
    );
    // Written directly to the store: reload the display.
    ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    ).invalidate(collectionProvider);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sammlung').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alle Spiele zusammen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Gefangen in: Rot'), findsOneWidget);
    expect(find.textContaining('15.1.2026'), findsOneWidget);
  });

  testWidgets('teams for unknown games keep their game in the editor', (
    tester,
  ) async {
    final h = await _pump(tester, const Size(500, 1600));
    await h.teams.save(
      Team(
        id: 't1',
        name: 'Zukunft',
        version: const GameVersionId('legends-z-a'),
        updatedAt: DateTime.utc(2026, 2, 1),
      ),
    );
    await tester.tap(find.text('Teams'));
    await tester.pumpAndSettle();
    expect(find.text('Spiel: legends-z-a'), findsOneWidget);
    await tester.tap(find.text('Zukunft'));
    await tester.pumpAndSettle();
    expect(find.text('Spiel: legends-z-a'), findsOneWidget);
    expect(find.textContaining('Pokédex: '), findsNothing);
  });

  testWidgets('export and import (merge) via a file', (tester) async {
    final h = await _pump(tester, const Size(500, 1600));
    final at = DateTime.utc(2026, 2, 1);
    await h.collection.put(
      CollectionEntry(
        key: const CollectionKey(
          scope: GameScope(GameVersionId('red')),
          form: FormId('pikachu'),
        ),
        updatedAt: at,
      ).withCaught(true, at),
    );
    await h.teams.save(
      Team(
        id: 't1',
        name: 'Sicherung',
        version: const GameVersionId('red'),
        updatedAt: at,
      ),
    );

    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exportieren'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(FilledButton, 'Exportieren'));
      // Background work (isolate) runs in real time; advance frames.
      for (
        var i = 0;
        i < 100 && find.byType(SnackBar).evaluate().isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    expect(h.files.stored, isNotNull);
    expect(find.text('Sicherung gespeichert.'), findsOneWidget);

    // Lose data, then restore it.
    await h.collection.replaceAll(const []);
    await h.teams.replaceAll(const []);
    await tester.runAsync(() async {
      await tester.tap(find.text('Importieren'));
      for (
        var i = 0;
        i < 50 && find.text('Zusammenführen').evaluate().isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('Teams: 1 neu'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(FilledButton, 'Importieren'));
      for (
        var i = 0;
        i < 50 && find.text('Sicherung importiert.').evaluate().isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    expect(find.text('Sicherung importiert.'), findsOneWidget);

    expect((await h.teams.loadAll()).single.name, 'Sicherung');
    expect(
      (await h.collection.loadAll()).values.single.key.form,
      const FormId('pikachu'),
    );
  });

  testWidgets('read-aloud: summary from catalog facts, stop', (tester) async {
    final h = await _pump(tester, const Size(400, 860));
    // Pichu is not in Champions; the evolution only shows in games with Pichu.
    await _selectGame(tester, 'Gold');
    await _search(tester, 'pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();

    final details = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    ).read(catalogDetailsProvider);
    await tester.tap(find.byTooltip('Vorlesen'));
    await tester.pump();
    final (text, language) = h.speaker.spoken.single;
    expect(language, 'de');
    // Like the Pokédex in the games: name, category, entry, then the facts.
    const intro = 'Pikachu, Maus-Pokémon. ';
    expect(text, startsWith(intro));
    final entry = dexEntryFor(
      details.dexEntries(const SpeciesId('pikachu')),
      GameVersion(
        id: const GameVersionId('gold'),
        versionGroupId: const VersionGroupId('gold-silver'),
        name: const LocalizedText({}),
      ),
      'de',
    )!;
    expect(entry.version.value, 'gold');
    expect(
      text.substring(intro.length),
      startsWith('${entry.text('de')} Nummer 25.'),
    );
    expect(find.text(entry.text('de')), findsOneWidget);
    expect(text, contains('Typ Elektro.'));
    expect(text, contains('Entwickelt sich aus Pichu'));
    expect(find.byTooltip('Vorlesen beenden'), findsOneWidget);

    await tester.tap(find.byTooltip('Vorlesen beenden'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Vorlesen'), findsOneWidget);

    // When the output ends by itself, the button turns back into "read aloud".
    await tester.tap(find.byTooltip('Vorlesen'));
    await tester.pump();
    h.speaker.finish();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Vorlesen'), findsOneWidget);
    expect(h.speaker.spoken, hasLength(2));
  });

  testWidgets('Pokédex entry: newest, per game, fallback and all games', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 2400));
    await _search(tester, 'pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();
    expect(find.text('Maus-Pokémon'), findsOneWidget);
    expect(find.text('Pokédex-Eintrag'), findsOneWidget);
    expect(find.text('Aus Legenden: Z-A'), findsOneWidget);
    expect(find.text('0,4 m'), findsOneWidget);
    Finder facts(Type section, String text) => find.descendant(
      of: find.byType(section, skipOffstage: false),
      matching: find.textContaining(text, skipOffstage: false),
    );
    await tester.scrollUntilVisible(
      find.text('Zucht'),
      300,
      scrollable: _detailScrollable(),
    );
    expect(facts(BreedingFacts, '50 % männlich'), findsOneWidget);
    expect(facts(BreedingFacts, '50 % weiblich'), findsOneWidget);
    // 190 of 255: chance with a Poké Ball at full HP.
    expect(facts(TrainingFacts, '190 / 255'), findsOneWidget);
    expect(facts(TrainingFacts, '35,2 %'), findsOneWidget);
    await tester.drag(_detailScrollable(), const Offset(0, 9000));
    await tester.pumpAndSettle();

    // Red has its own entry; gender and current values do not apply.
    await _selectGame(tester, 'Rot');
    expect(find.text('Aus Rot'), findsOneWidget);
    expect(find.byType(BreedingFacts, skipOffstage: false), findsNothing);
    expect(find.byType(TrainingFacts, skipOffstage: false), findsNothing);

    // Colosseum has none: the newest one, and the page says so.
    await _selectGame(tester, 'Colosseum');
    expect(find.text('Aus Legenden: Z-A'), findsOneWidget);
    expect(find.textContaining('keinen eigenen Eintrag'), findsOneWidget);

    await tester.tap(find.textContaining('Einträge aus allen Spielen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Blattgrün'), findsWidgets);
  });

  testWidgets('International Pokédex: default, newest data, picker', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 1600));
    // The app opens on the International Pokédex.
    expect(find.text('Internationaler Pokédex'), findsWidgets);
    await _search(tester, 'Piepi');
    await tester.tap(find.widgetWithText(PokemonRow, 'Piepi'));
    await tester.pumpAndSettle();
    // Newest data (Fairy since Gen 6) with the game it comes from.
    expect(find.widgetWithText(TypeBadge, 'Fee'), findsOneWidget);
    expect(find.textContaining('Datenstand:'), findsOneWidget);

    await _selectGame(tester, 'Rot');
    expect(find.widgetWithText(TypeBadge, 'Normal'), findsOneWidget);
    expect(find.textContaining('Datenstand:'), findsNothing);

    // Back to the International Pokédex via its card in the picker.
    await tester.tap(_gameSelector.first);
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byKey(gamePickerKey),
            matching: find.text('Internationaler Pokédex'),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TypeBadge, 'Fee'), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    expect(container.read(isNationalProvider), isTrue);
    // The picker remembers the game that was used.
    expect(container.read(settingsProvider).recentGames, ['red']);
    expect(container.read(settingsProvider).gameVersion, isNull);
  });

  testWidgets('International Pokédex: locations per game, switch with undo', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 2400));
    await _search(tester, 'Pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('Fundorte in diesen Spielen'),
      300,
      scrollable: _detailScrollable(),
    );
    final red = find.widgetWithText(ActionChip, 'Rot').first;
    await tester.ensureVisible(red);
    await tester.pumpAndSettle();
    await tester.tap(red);
    await tester.pumpAndSettle();
    expect(find.text('Zu Rot gewechselt'), findsOneWidget);
    // Now the locations of Red show directly.
    await tester.scrollUntilVisible(
      find.text('Vertania-Wald'),
      300,
      scrollable: _detailScrollable(),
    );
    expect(find.text('Vertania-Wald'), findsOneWidget);

    await tester.tap(find.text('Rückgängig'));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    expect(container.read(isNationalProvider), isTrue);
  });

  testWidgets('collection in the International Pokédex uses its own list', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 1400));
    await tester.tap(find.text('Sammlung').last);
    await tester.pumpAndSettle();
    expect(find.text('International'), findsOneWidget);
    expect(find.text('Dieses Spiel'), findsNothing);
    expect(find.text('Alle Spiele zusammen'), findsOneWidget);
  });

  testWidgets('grid cards fit a narrow phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(tester, const Size(320, 900));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DexPage)),
    );
    container.read(settingsProvider.notifier).setDexLayout(DexLayout.grid);
    await container
        .read(collectionProvider.notifier)
        .setFavorite(const FormId('bulbasaur'), true);
    await tester.pumpAndSettle();
    expect(find.byType(PokemonCard), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('grid view and reduced motion are remembered', (tester) async {
    await _pump(tester, const Size(500, 1400));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    await tester.tap(find.byTooltip('Rasteransicht'));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).dexLayout, DexLayout.grid);
    expect(find.byTooltip('Listenansicht'), findsOneWidget);

    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bewegung reduzieren'));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).reduceMotion, isTrue);
    expect(
      MediaQuery.disableAnimationsOf(tester.element(find.text('Mehr').first)),
      isTrue,
    );
  });

  testWidgets('a catalog that could not be installed is reported once', (
    tester,
  ) async {
    await _pump(
      tester,
      const Size(500, 1200),
      overrides: [
        catalogInstallErrorProvider.overrideWithValue(
          StateError('checksum mismatch'),
        ),
      ],
    );
    expect(
      find.textContaining('konnte nicht installiert werden'),
      findsOneWidget,
    );
  });

  testWidgets('switching the game never plays the caught pop', (tester) async {
    await _pump(tester, const Size(500, 2400));
    await _search(tester, 'Pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    await container
        .read(collectionProvider.notifier)
        .setCaught(
          const CollectionKey(
            scope: GameScope(GameVersionId('scarlet')),
            form: FormId('pikachu'),
          ),
          true,
        );
    await tester.pumpAndSettle();
    container
        .read(settingsProvider.notifier)
        .setGameVersion(const GameVersionId('scarlet'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final scales = find.descendant(
      of: find.descendant(
        of: find.byType(CollectionToggles),
        matching: find.byType(PopOnActivate),
      ),
      matching: find.byType(ScaleTransition),
    );
    expect(scales, findsWidgets);
    for (final e in scales.evaluate()) {
      expect((e.widget as ScaleTransition).scale.value, 1);
    }
  });

  testWidgets('evolution tiles open the other Pokémon on the same page', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 2400));
    await _search(tester, 'Pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();
    final raichu = find.descendant(
      of: find.byType(EvolutionChain),
      matching: find.bySemanticsLabel('Raichu'),
    );
    await tester.scrollUntilVisible(
      raichu,
      300,
      scrollable: _detailScrollable(),
    );
    await tester.ensureVisible(raichu);
    await tester.pumpAndSettle();
    await tester.tap(raichu);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(PokemonHeader),
        matching: find.text('Raichu'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('screen readers can open the game picker and evolution tiles', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, const Size(500, 2400));
    // Like a double-tap in TalkBack/VoiceOver: the semantics tap action.
    void activate(Pattern label) {
      final node = find.semantics.byLabel(label);
      expect(
        node.evaluate().single,
        isSemantics(isButton: true, hasTapAction: true),
      );
      tester.semantics.tap(node);
    }

    activate(RegExp(r'^Spiel: '));
    await tester.pumpAndSettle();
    expect(find.byKey(gamePickerKey), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await _search(tester, 'Pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.descendant(
        of: find.byType(EvolutionChain),
        matching: find.bySemanticsLabel('Raichu'),
      ),
      300,
      scrollable: _detailScrollable(),
    );
    activate('Raichu');
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(PokemonHeader),
        matching: find.text('Raichu'),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('the International list counts all Pokémon, in any game', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 1400));
    await _selectGame(tester, 'Rot');
    await tester.tap(find.text('Sammlung').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('International'));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    final catalog = container.read(readyCatalogProvider);
    final all = container
        .read(queriesProvider)
        .list(catalog.nationalContext)
        .length;
    final red = container
        .read(queriesProvider)
        .list(container.read(gameContextProvider))
        .length;
    expect(all, greaterThan(red));
    expect(find.text('0 von $all gefangen'), findsOneWidget);
  });

  testWidgets('after a swipe, links page back to Pokémon of the list', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 2400));
    await _search(tester, 'Pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu').first);
    await tester.pumpAndSettle();
    // Swipe to the next result (another Pikachu form).
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
    String headerName() => tester
        .widget<Text>(
          find.descendant(
            of: find.byType(PokemonHeader),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Text &&
                  w.textAlign == TextAlign.center &&
                  w.style?.fontSize == 32,
            ),
          ),
        )
        .data!;
    expect(headerName(), isNot('Pikachu'));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    // A link to Pikachu (the form the page was opened with) pages back.
    openPokemon(
      tester.element(find.byType(PokemonDetailView).first),
      const FormId('pikachu'),
      wide: false,
    );
    await tester.pumpAndSettle();
    expect(headerName(), 'Pikachu');
    expect(container.read(isNationalProvider), isTrue);
  });

  testWidgets('large system text: the pinned search field is not clipped', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(tester, const Size(500, 1400));
    final field = tester.renderObject<RenderBox>(
      find.descendant(
        of: find.byType(SearchField).first,
        matching: find.byType(InputDecorator),
      ),
    );
    // The decorator gets the height it needs (not squeezed by the header).
    expect(
      field.size.height,
      greaterThanOrEqualTo(field.getMinIntrinsicHeight(field.size.width)),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('game picker: search finds the International Pokédex', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 1400));
    await tester.tap(_gameSelector.first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(gamePickerKey),
        matching: find.byType(TextField),
      ),
      'Inter',
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(gamePickerKey),
        matching: find.text('Internationaler Pokédex'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Keine Treffer'), findsNothing);
  });

  testWidgets('undo after switching to a game restores recent games', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 2400));
    await _search(tester, 'Pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('Fundorte in diesen Spielen'),
      300,
      scrollable: _detailScrollable(),
    );
    final red = find.widgetWithText(ActionChip, 'Rot').first;
    await tester.ensureVisible(red);
    await tester.pumpAndSettle();
    await tester.tap(red);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rückgängig'));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    expect(container.read(isNationalProvider), isTrue);
    expect(container.read(settingsProvider).recentGames, isEmpty);
  });

  testWidgets('undo only reverts the game, not other settings', (tester) async {
    await _pump(tester, const Size(500, 2400));
    await _search(tester, 'Pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('Fundorte in diesen Spielen'),
      300,
      scrollable: _detailScrollable(),
    );
    final red = find.widgetWithText(ActionChip, 'Rot').first;
    await tester.ensureVisible(red);
    await tester.pumpAndSettle();
    await tester.tap(red);
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    // Changed while the snackbar is still visible.
    container.read(settingsProvider.notifier).setThemeMode(ThemeMode.dark);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rückgängig'));
    await tester.pumpAndSettle();
    expect(container.read(isNationalProvider), isTrue);
    expect(container.read(settingsProvider).themeMode, ThemeMode.dark);
  });

  testWidgets('desktop: "/" jumps to the search and can then be typed', (
    tester,
  ) async {
    await _pump(tester, const Size(1280, 900));
    final search = find.descendant(
      of: find.byType(SearchField).first,
      matching: find.byType(EditableText),
    );
    bool searchFocused() =>
        tester.widget<EditableText>(search).focusNode.hasFocus;
    expect(searchFocused(), isFalse);
    // Outside a text field the key is taken by the shortcut …
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.slash), isTrue);
    await tester.pump();
    expect(searchFocused(), isTrue);
    // … inside it is passed on, so that the field receives the character.
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.slash), isFalse);
  });

  testWidgets('desktop: keyboard focus never enters hidden sections', (
    tester,
  ) async {
    await _pump(tester, const Size(1280, 900));
    await tester.tap(find.text('Mehr').first);
    await tester.pumpAndSettle();
    bool inHiddenSection() {
      final focus = FocusManager.instance.primaryFocus?.context;
      if (focus == null) return false;
      var hidden = false;
      focus.visitAncestorElements((e) {
        if (e.widget case Offstage(offstage: true)) hidden = true;
        return !hidden;
      });
      return hidden;
    }

    for (var i = 0; i < 25; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(inHiddenSection(), isFalse, reason: 'after ${i + 1} × Tab');
    }
  });

  group('upgrade from 1.0 settings (no game chosen)', () {
    Future<_Harness> start(
      WidgetTester tester, {
      required bool marks,
      String game = 'champions',
    }) async {
      final h = _Harness();
      if (marks) {
        final at = DateTime.utc(2026, 9, 1);
        await h.collection.put(
          CollectionEntry(
            key: CollectionKey(
              scope: GameScope(GameVersionId(game)),
              form: const FormId('pikachu'),
            ),
            updatedAt: at,
          ).withCaught(true, at),
        );
      }
      tester.view.physicalSize = const Size(500, 1200);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.localesTestValue = const [Locale('de')];
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      addTearDown(() => h.dir.deleteSync(recursive: true));
      h.extraOverrides.add(
        initialSettingsProvider.overrideWithValue(
          AppSettings.fromJson(const {'themeMode': 'system'}),
        ),
      );
      await tester.pumpWidget(h.build());
      await tester.pumpAndSettle();
      return h;
    }

    testWidgets('users with marks keep the game they marked in', (
      tester,
    ) async {
      await start(tester, marks: true);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );
      final catalog = container.read(readyCatalogProvider);
      expect(catalog.versions.last.id, const GameVersionId('champions'));
      expect(
        container.read(gameContextProvider).versionId,
        const GameVersionId('champions'),
      );
      expect(container.read(settingsProvider).schema, 2);
    });

    testWidgets('a 1.0 backup restored while the app runs is migrated', (
      tester,
    ) async {
      await start(tester, marks: true);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );
      final settings = container.read(settingsProvider.notifier);
      settings.setGameVersion(NationalDex.versionId);
      await tester.pumpAndSettle();
      settings.replaceAll(AppSettings.fromJson(const {'themeMode': 'dark'}));
      await tester.pumpAndSettle();
      expect(
        container.read(gameContextProvider).versionId,
        const GameVersionId('champions'),
      );
      expect(container.read(settingsProvider).schema, 2);
    });

    testWidgets('an explicit choice during the upgrade is kept', (
      tester,
    ) async {
      await start(tester, marks: true);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );
      final settings = container.read(settingsProvider.notifier);
      // Restored 1.0 settings, then the International Pokédex is chosen
      // before the migration has run.
      settings.replaceAll(AppSettings.fromJson(const {'themeMode': 'dark'}));
      settings.setGameVersion(NationalDex.versionId);
      await tester.pumpAndSettle();
      expect(container.read(isNationalProvider), isTrue);
    });

    testWidgets('marks under an older "newest" game keep that game', (
      tester,
    ) async {
      // In 1.0 the default followed the catalog of its time.
      await start(tester, marks: true, game: 'scarlet');
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );
      expect(
        container.read(gameContextProvider).versionId,
        const GameVersionId('scarlet'),
      );
    });

    testWidgets('users without marks get the International Pokédex', (
      tester,
    ) async {
      await start(tester, marks: false);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );
      expect(container.read(isNationalProvider), isTrue);
      expect(container.read(settingsProvider).schema, 2);
    });
  });

  testWidgets('switch the app language and open the help', (tester) async {
    await _pump(tester, const Size(500, 1600));
    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hilfe').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Datenlücken und Verfügbarkeit'));
    await tester.pumpAndSettle();
    expect(find.textContaining('noch nicht recherchiert'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Wie System'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Français').last);
    await tester.pumpAndSettle();
    expect(find.text('Équipes'), findsWidgets);
    expect(find.text('Langue de l’app'), findsOneWidget);

    // The data language follows the app language.
    await tester.tap(find.text('Dex'));
    await tester.pumpAndSettle();
    await _search(tester, 'glurak');
    expect(find.text('Dracaufeu'), findsOneWidget);
  });

  testWidgets('sync: connect, receive, disconnect', (tester) async {
    final h = await _pump(tester, const Size(500, 1600));
    // Another device has already uploaded an encrypted team.
    final other = Team(
      id: 'fremd',
      name: 'From the tablet',
      version: const GameVersionId('red'),
      updatedAt: DateTime.utc(2026, 3, 1),
    );
    final tablet = _CoreTransport(h.syncCore, 'secret');
    final key = await EncryptingTransport.unlock(
      tablet,
      'tablet-passphrase',
      iterations: 1000,
    );
    await EncryptingTransport(tablet, key, MemorySyncAliasStore()).sync(
      SyncRequest(
        since: 0,
        changes: [
          SyncChange(
            kind: SyncKinds.team,
            id: other.id,
            updatedAt: other.updatedAt,
            data: other.toJson(),
          ),
        ],
      ),
    );

    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Synchronisierung').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Ende-zu-Ende'), findsWidgets);

    // Unencrypted connections to the network are not allowed.
    await tester.enterText(
      find.widgetWithText(TextField, 'Serveradresse'),
      'http://sync.example.org',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Zugangsschlüssel'),
      'falsch',
    );
    await tester.tap(find.text('Verbinden'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nur HTTPS'), findsWidgets);

    await tester.enterText(
      find.widgetWithText(TextField, 'Serveradresse'),
      'https://sync.example.org',
    );
    // Sync passphrase too short.
    await tester.enterText(
      find.widgetWithText(TextField, 'Sync-Passwort'),
      'kurz',
    );
    await tester.tap(find.text('Verbinden'));
    await tester.pumpAndSettle();
    expect(find.textContaining('mindestens 8 Zeichen'), findsWidgets);

    await tester.enterText(
      find.widgetWithText(TextField, 'Sync-Passwort'),
      'tablet-passphrase',
    );
    await tester.tap(find.text('Verbinden'));
    await tester.pumpAndSettle();
    expect(find.text('Der Zugangsschlüssel ist ungültig.'), findsWidgets);

    await tester.enterText(
      find.widgetWithText(TextField, 'Zugangsschlüssel'),
      'secret',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Sync-Passwort'),
      'wrong-passphrase',
    );
    await tester.tap(find.text('Verbinden'));
    await tester.pumpAndSettle();
    expect(find.textContaining('passt nicht'), findsWidgets);

    await tester.enterText(
      find.widgetWithText(TextField, 'Sync-Passwort'),
      'tablet-passphrase',
    );
    await tester.tap(find.text('Verbinden'));
    await tester.pumpAndSettle();
    expect(find.text('https://sync.example.org'), findsOneWidget);
    expect(find.textContaining('1 empfangen'), findsOneWidget);
    expect((await h.teams.loadAll()).single.name, 'From the tablet');

    await tester.tap(find.text('Teams'));
    await tester.pumpAndSettle();
    expect(find.text('From the tablet'), findsOneWidget);

    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trennen'));
    await tester.pumpAndSettle();
    expect(find.text('Verbinden'), findsOneWidget);
    // Local data stays after disconnecting.
    expect(await h.teams.loadAll(), hasLength(1));
  });

  testWidgets('auto-sync: an idle device receives a catch from another '
      'device by itself', (tester) async {
    final h = await _pump(tester, const Size(500, 1600));
    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Synchronisierung').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Serveradresse'),
      'https://sync.example.org',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Zugangsschlüssel'),
      'secret',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Sync-Passwort'),
      'shared-passphrase',
    );
    await tester.tap(find.text('Verbinden'));
    await tester.pumpAndSettle();

    // Off for new connections: nothing arrives by itself.
    final toggle = find.widgetWithText(
      SwitchListTile,
      'Automatisch abgleichen',
    );
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

    // The phone marks Pikachu as caught in Red.
    Future<void> phoneCatches(String form) async {
      final phone = _CoreTransport(h.syncCore, 'secret');
      final key = await EncryptingTransport.unlock(
        phone,
        'shared-passphrase',
        iterations: 1000,
      );
      final entry = CollectionEntry(
        key: CollectionKey(
          scope: const GameScope(GameVersionId('red')),
          form: FormId(form),
        ),
        seen: true,
        caught: true,
        updatedAt: DateTime.utc(2026, 12, 1),
      );
      await EncryptingTransport(phone, key, MemorySyncAliasStore()).sync(
        SyncRequest(
          since: 0,
          changes: [CollectionSyncAdapter.changeFor(entry)],
        ),
      );
    }

    Future<bool> caught(String form) async => (await h.collection.loadAll())
        .values
        .any((e) => e.caught && e.key.form == FormId(form));

    await tester.runAsync(() => phoneCatches('pikachu'));
    await tester.pump(const Duration(minutes: 3));
    expect(await caught('pikachu'), isFalse);

    // Switched on: syncs at once, then every minute without any input.
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    expect(await caught('pikachu'), isTrue);

    await tester.runAsync(() => phoneCatches('bulbasaur'));
    await tester.pump(const Duration(seconds: 30));
    expect(await caught('bulbasaur'), isFalse);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(await caught('bulbasaur'), isTrue);

    // The setting is kept with the connection.
    expect((await h.syncConfig.load())!.autoSync, isTrue);

    // Switched off: no further automatic runs, "Sync now" still works.
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.runAsync(() => phoneCatches('charmander'));
    await tester.pump(const Duration(minutes: 5));
    expect(await caught('charmander'), isFalse);
    await tester.tap(find.text('Jetzt abgleichen'));
    await tester.pumpAndSettle();
    expect(await caught('charmander'), isTrue);
    expect(find.text('Alles gesendet und empfangen'), findsOneWidget);

    // Deleting the server data with automatic sync on: automatic runs stop
    // first, so nothing is uploaded again afterwards.
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    final wipe = find.text('Meine Daten auf dem Server löschen');
    await tester.ensureVisible(wipe);
    await tester.tap(wipe);
    await tester.pumpAndSettle();
    // Cancelling the dialog keeps everything.
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(await h.syncConfig.load(), isNotNull);

    // "Sync now" is refused from the moment the wipe is asked for, so local
    // changes cannot reach the server while (or after) it is deleted.
    final sync = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    ).read(syncProvider.notifier);
    final wiping = sync.disconnect(wipeServer: true);
    expect(await sync.syncNow(), 'notConnected');
    await tester.pumpAndSettle();
    expect(await wiping, isNull);
    await tester.pump(const Duration(minutes: 5));
    await tester.pumpAndSettle();
    final left = h.syncCore
        .handle('konto', const SyncRequest(since: 0, changes: []))
        .changes;
    expect(left, isEmpty);
    expect(find.text('Verbinden'), findsOneWidget);
    expect(await h.syncConfig.load(), isNull);
  });

  testWidgets('gallery: sprites per game, header image follows the game', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 2400));
    await _search(tester, 'pikachu');
    // Thumbnails in the list.
    expect(
      find.descendant(
        of: find.widgetWithText(PokemonRow, 'Pikachu'),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();

    // Screen background in the artwork's colour.
    final rgb = SqliteMediaLibrary.open(_mediaPath);
    addTearDown(rgb.close);
    expect(
      tester.widget<TintedTheme>(find.byType(TintedTheme).first).tint,
      Color(0xFF000000 | rgb.artworkColor(const FormId('pikachu'))!),
    );

    // Small game sprite on the Pokédex screen.
    Uint8List headerBytes() =>
        (tester
                    .widget<Image>(
                      find.descendant(
                        of: find.byKey(const ValueKey('dexScreenSprite')),
                        matching: find.byType(Image),
                      ),
                    )
                    .image
                as MemoryImage)
            .bytes;
    // Official artwork as the large image.
    expect(
      find.descendant(
        of: find.byType(PokemonHeader),
        matching: find.byType(FormArtwork),
      ),
      findsOneWidget,
    );
    final modern = headerBytes();

    await _openTab(tester, 'Galerie');
    await tester.scrollUntilVisible(
      find.text('Rot / Blau'),
      300,
      scrollable: _detailScrollable(),
    );
    expect(find.text('Standard'), findsOneWidget);
    expect(find.text('Offizielles Artwork'), findsOneWidget);
    expect(find.text('Rot / Blau'), findsOneWidget);
    expect(find.text('Schwarz / Weiß / Schwarz 2 / Weiß 2'), findsOneWidget);
    final semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Pikachu – Rot / Blau'), findsOneWidget);
    expect(find.bySemanticsLabel('Pikachu (Shiny) – Gold'), findsOneWidget);
    semantics.dispose();

    await _selectGame(tester, 'Rot');
    await tester.scrollUntilVisible(
      find.text('#0025'),
      -300,
      scrollable: _detailScrollable(),
    );
    expect(identical(headerBytes(), modern), isFalse);
  });

  testWidgets('acquisition: trade from another game and event Pokémon', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 2400));
    await _selectGame(tester, 'Rot');

    await _search(tester, 'sandan');
    await tester.tap(find.widgetWithText(PokemonRow, 'Sandan'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('Durch Tausch aus'),
      300,
      scrollable: _detailScrollable(),
    );
    expect(find.textContaining('Durch Tausch aus Blau'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await _search(tester, 'mew');
    await tester.tap(find.widgetWithText(PokemonRow, 'Mew'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('Event-Verteilungen'),
      300,
      scrollable: _detailScrollable(),
    );
    expect(find.textContaining('Mysteriöses Pokémon'), findsOneWidget);
  });

  testWidgets(
    'catalog update: foreign signature rejected, valid one installed',
    (tester) async {
      final h = await _pump(tester, const Size(500, 1600));
      final manifest =
          jsonDecode(
                File(
                  '$_fixtureDir/catalog_test.manifest.json',
                ).readAsStringSync(),
              )
              as Map<String, Object?>;
      final newer = {
        ...manifest,
        'sequence': (manifest['sequence']! as int) + 1,
      };
      final pack = File(
        '$_fixtureDir/catalog_test.sqlite.gz',
      ).readAsBytesSync();
      final (update, trusted, foreign) = (await tester.runAsync(() async {
        final key = CatalogSigningKey.generate();
        return (
          await signCatalogUpdate(newer, key),
          await key.publicKeyBase64(),
          await CatalogSigningKey.generate().publicKeyBase64(),
        );
      }))!;
      h.updateSource = _FakeUpdateSource(update, pack);
      await tester.runAsync(
        () => h.syncConfig.save(
          SyncConfig(
            serverUrl: 'https://sync.example.org',
            token: 'secret',
            key: SyncKey(
              encryption: List.filled(32, 1),
              authentication: List.filled(32, 2),
              salt: List.filled(16, 3),
              iterations: 1000,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Mehr'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Datenstand und Abdeckung'));
      await tester.pumpAndSettle();
      expect(find.text('Katalog-Updates'), findsOneWidget);

      // Runs outside fake time because the catalog is installed via real
      // file access and an isolate.
      Future<void> check() async {
        await tester.runAsync(() async {
          await tester.tap(find.text('Prüfen'));
          for (var i = 0; i < 500; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            await tester.pump();
            // After an installation the catalog reloads (progress indicator).
            if (find.text('Prüfen').evaluate().isNotEmpty &&
                find.byType(CircularProgressIndicator).evaluate().isEmpty) {
              break;
            }
          }
        });
        await tester.pumpAndSettle();
      }

      // Without a configured key there are no updates.
      await check();
      expect(find.textContaining('nicht eingerichtet'), findsOneWidget);

      h.updateKeys.add(foreign);
      await check();
      expect(find.textContaining('abgelehnt'), findsOneWidget);

      h.updateKeys.add(trusted);
      await check();
      expect(
        find.text('Katalog auf ${manifest['revision']} aktualisiert.'),
        findsOneWidget,
      );

      // The same update a second time: nothing new.
      await check();
      expect(find.textContaining('ist aktuell'), findsOneWidget);
    },
  );

  testWidgets('favourites: marked on the page or by long press, filtered', (
    tester,
  ) async {
    final h = await _pump(tester, const Size(500, 1400));
    await _search(tester, 'Pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Favorit'));
    await tester.pumpAndSettle();
    var entry = (await h.collection
        .loadAll())[favoriteKey(const FormId('pikachu'))];
    expect(entry?.favorite, isTrue);
    expect(entry?.caught, isFalse);

    // Favourites do not depend on the game.
    await _selectGame(tester, 'Rot');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await _search(tester, '');
    await tester.tap(find.widgetWithText(FilterChip, 'Favoriten'));
    await tester.pumpAndSettle();
    expect(find.byType(PokemonRow), findsOneWidget);
    expect(find.widgetWithText(PokemonRow, 'Pikachu'), findsOneWidget);

    await tester.longPress(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();
    expect(find.byType(PokemonRow), findsNothing);
    entry = (await h.collection
        .loadAll())[favoriteKey(const FormId('pikachu'))];
    expect(entry, isNull);
  });

  testWidgets('the list sorts by name and stats, again to reverse', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 1800));
    List<int> totals() => [
      for (final row in tester.widgetList<PokemonRow>(find.byType(PokemonRow)))
        row.item.profile.baseStats!.total(unifiedSpecial: false),
    ];
    await tester.tap(find.widgetWithText(FilterChip, 'Nummer'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Summe'));
    await tester.pumpAndSettle();
    final descending = totals();
    expect(descending, [...descending]..sort((a, b) => b.compareTo(a)));
    await tester.tap(find.widgetWithText(ListTile, 'Summe'));
    await tester.pumpAndSettle();
    final ascending = totals();
    expect(ascending, [...ascending]..sort());
    expect(ascending.first, lessThan(descending.first));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilterChip, 'Summe'), findsOneWidget);
  });

  testWidgets('stats: lowest and highest values per level', (tester) async {
    await _pump(tester, const Size(500, 2400));
    await _search(tester, 'Pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Max.'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Max.'));
    await tester.pumpAndSettle();
    // Known values of a Speed 90 Pokémon at level 100.
    expect(find.text('306'), findsOneWidget);
    await tester.tap(find.text('Min.'));
    await tester.pumpAndSettle();
    expect(find.text('166'), findsOneWidget);
  });

  testWidgets('teams tab: new team, then listed there', (tester) async {
    final h = await _pump(tester, const Size(500, 1800));
    await _search(tester, 'Pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();
    await _openTab(tester, 'Teams');
    expect(find.text('Dieses Pokémon ist noch in keinem Team'), findsOneWidget);
    await tester.tap(find.text('Neues Team mit diesem Pokémon'));
    await tester.pumpAndSettle();
    final team = (await h.teams.loadAll()).single;
    expect(team.members.single.form, const FormId('pikachu'));
    expect(find.text(team.name), findsWidgets);

    await tester.tap(find.text('Dex').last);
    await tester.pumpAndSettle();
    expect(find.text('Teams mit diesem Pokémon'), findsOneWidget);
    await tester.tap(find.text('Zu einem Team hinzufügen'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, team.name));
    await tester.pumpAndSettle();
    expect((await h.teams.loadAll()).single.members, hasLength(2));
  });

  testWidgets('the shortcut leads to the next Pokémon', (tester) async {
    await _pump(tester, const Size(500, 1400));
    await tester.tap(find.widgetWithText(PokemonRow, 'Bisasam'));
    await tester.pumpAndSettle();
    final semantics = tester.ensureSemantics();
    final next = find.bySemanticsLabel(RegExp('^Nächstes: '));
    final name = tester.getSemantics(next).label.replaceFirst('Nächstes: ', '');
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(PokemonHeader),
        matching: find.text(name),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('swiping back to a scrolled page keeps its app bar', (
    tester,
  ) async {
    await _pump(tester, const Size(420, 900));
    await tester.tap(find.widgetWithText(PokemonRow, 'Bisasam'));
    await tester.pumpAndSettle();
    double titleOpacity() => tester
        .widget<AnimatedOpacity>(
          find
              .descendant(
                of: find.byType(AppBar),
                matching: find.byType(AnimatedOpacity),
              )
              .first,
        )
        .opacity;
    await tester.drag(_detailScrollable(), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(titleOpacity(), 1);
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 2000);
    await tester.pumpAndSettle();
    expect(titleOpacity(), 0);
    await tester.fling(find.byType(PageView), const Offset(400, 0), 2000);
    await tester.pumpAndSettle();
    final position = tester
        .state<ScrollableState>(_detailScrollable())
        .position;
    expect(position.pixels, greaterThan(220));
    expect(titleOpacity(), 1);
  });

  testWidgets('every tab of the detail page has its own scroll position', (
    tester,
  ) async {
    await _pump(tester, const Size(420, 900));
    await tester.tap(find.widgetWithText(PokemonRow, 'Bisasam'));
    await tester.pumpAndSettle();
    double offset() =>
        tester.state<ScrollableState>(_detailScrollable()).position.pixels;
    await tester.drag(_detailScrollable(), const Offset(0, -900));
    await tester.pumpAndSettle();
    final info = offset();
    expect(info, greaterThan(400));
    await _openTab(tester, 'Attacken');
    expect(offset(), 0);
    await _openTab(tester, 'Info');
    expect(offset(), info);
  });

  testWidgets('the item list sorts accented names under their letter', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 1800));
    await tester.tap(find.byIcon(Icons.menu_book_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Items'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(SearchField).last, 'Äther');
    await tester.pumpAndSettle();
    double top(String name) =>
        tester.getTopLeft(find.widgetWithText(ListTile, name)).dy;
    expect(top('Äther'), lessThan(top('Top-Äther')));
  });

  testWidgets('an expansion shows the item prices of its base game', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 1800));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DexPage)),
    );
    container
        .read(settingsProvider.notifier)
        .setGameVersion(const GameVersionId('the-isle-of-armor-sword'));
    await tester.pumpAndSettle();
    openItem(tester.element(find.byType(DexPage)), const ItemId('ultra-ball'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FactTile, 'Kaufpreis'), findsOneWidget);
  });

  testWidgets('other forms start at the first one, wherever the page is', (
    tester,
  ) async {
    await _pump(tester, const Size(420, 900));
    await _search(tester, 'Pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu').first);
    await tester.pumpAndSettle();
    final forms = find.descendant(
      of: find.byType(OtherForms),
      matching: find.byType(Scrollable),
    );
    for (var i = 0; i < 30 && forms.evaluate().isEmpty; i++) {
      await tester.drag(_detailScrollable(), const Offset(0, -250));
      await tester.pumpAndSettle();
    }
    expect(tester.state<ScrollableState>(forms).position.pixels, 0);
  });

  testWidgets('a page above the detail opens the form swiped away from', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 1400));
    await tester.tap(find.widgetWithText(PokemonRow, 'Bisasam'));
    await tester.pumpAndSettle();
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 2000);
    await tester.pumpAndSettle();
    FormId shown() =>
        tester.widget<PokemonDetailView>(find.byType(PokemonDetailView)).formId;
    expect(shown(), isNot(const FormId('bulbasaur')));
    openItem(
      tester.element(find.byType(PokemonDetailView)),
      const ItemId('light-ball'),
    );
    await tester.pumpAndSettle();
    openPokemonOf(
      tester.element(find.byType(ItemPage)),
      const FormId('bulbasaur'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ItemPage), findsNothing);
    expect(shown(), const FormId('bulbasaur'));
  });

  testWidgets('type calculator: a hidden type never replaces a visible one', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 1800));
    await tester.tap(find.byIcon(Icons.menu_book_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Typen-Rechner'));
    await tester.pumpAndSettle();
    Finder chip(String type) => find.widgetWithText(FilterChip, type);
    bool selected(String type) =>
        tester.widget<FilterChip>(chip(type)).selected;
    await tester.tap(chip('Normal'));
    await tester.tap(chip('Stahl'));
    await tester.pumpAndSettle();
    // Generation 1 does not know Steel.
    await _selectGame(tester, 'Gelb');
    expect(chip('Stahl'), findsNothing);
    await tester.tap(chip('Wasser'));
    await tester.pumpAndSettle();
    expect(selected('Normal'), isTrue);
    expect(selected('Wasser'), isTrue);
  });

  testWidgets('effects of a move are shown in every game, labelled', (
    tester,
  ) async {
    await _pump(tester, const Size(500, 2400));
    await _selectGame(tester, 'Gelb');
    openMove(tester.element(find.byType(DexPage)), const MoveId('thunderbolt'));
    await tester.pumpAndSettle();
    expect(find.byType(MoveMechanicsSection), findsOneWidget);
  });

  testWidgets('a window without a size does not break the navigation', (
    tester,
  ) async {
    await _pump(tester, const Size(420, 900));
    tester.view.physicalSize = Size.zero;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('reference: every page opens and leads on', (tester) async {
    await _pump(tester, const Size(500, 1800));
    Future<void> open(String title) async {
      await tester.tap(find.widgetWithText(ListTile, title));
      await tester.pumpAndSettle();
    }

    Future<void> back() async {
      await tester.tap(find.byType(BackButton).last);
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byIcon(Icons.menu_book_outlined).first);
    await tester.pumpAndSettle();

    // Type calculator: Electric against Flying does double damage.
    await open('Typen-Rechner');
    await tester.tap(find.widgetWithText(FilterChip, 'Flug'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.widgetWithText(MatchupGroup, 'Schwach gegen'),
        matching: find.widgetWithText(TypeBadge, 'Elektro'),
      ),
      findsOneWidget,
    );
    await back();

    await open('Wesen');
    expect(find.text('Hart'), findsWidgets);
    await back();

    await open('Attacken');
    await tester.enterText(find.byType(SearchField).last, 'Donnerblitz');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Donnerblitz'));
    await tester.pumpAndSettle();
    expect(find.text('Änderungen zwischen den Spielen'), findsOneWidget);
    await back();
    await back();

    await open('Items');
    await tester.enterText(find.byType(SearchField).last, 'Kugelblitz');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Kugelblitz'));
    await tester.pumpAndSettle();
    expect(find.byType(ItemPage), findsOneWidget);
    expect(find.text('Pikachu · 5 %'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('compare shows both Pokémon', (tester) async {
    await _pump(tester, const Size(500, 2400));
    await _search(tester, 'Pikachu');
    await tester.tap(find.widgetWithText(PokemonRow, 'Pikachu'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Vergleichen mit …'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vergleichen mit …'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(SearchField).last, 'Glurak');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Glurak').first);
    await tester.pumpAndSettle();
    expect(find.byType(ComparePage), findsOneWidget);
    expect(find.text('Pikachu'), findsWidgets);
    expect(find.text('Glurak'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}

extension<T> on T {
  T let(void Function(T) f) {
    f(this);
    return this;
  }
}
