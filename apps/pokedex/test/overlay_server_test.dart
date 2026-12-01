import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mydex_app/app/overlay.dart';
import 'package:mydex_app/app/overlay_server.dart';
import 'package:mydex_domain/mydex_domain.dart';

/// The overlay server with real sockets on the loopback interface (ADR 0018).
void main() {
  late OverlayServer server;
  late int port;
  final png = Uint8List.fromList([0x89, 0x50, 0x4e, 0x47]);
  var content = <String, Object?>{'team': 'A', 'members': <Object?>[]};
  final spriteCalls = <(String, String?, bool)>[];

  setUp(() async {
    spriteCalls.clear();
    server = OverlayServer(
      content: () => content,
      sprite: (form, version, shiny) {
        spriteCalls.add((form, version, shiny));
        return form == 'pikachu' ? png : null;
      },
    );
    port = await server.start(0);
  });
  tearDown(() => server.stop());

  Future<(int, String?, List<int>)> request(
    String path, {
    String method = 'GET',
    String? host,
  }) async {
    final client = HttpClient();
    try {
      final req = await client.openUrl(
        method,
        Uri.parse('http://127.0.0.1:$port$path'),
      );
      if (host != null) req.headers.host = host;
      final res = await req.close();
      final body = await res.fold<List<int>>([], (a, b) => a..addAll(b));
      return (res.statusCode, res.headers.contentType?.mimeType, body);
    } finally {
      client.close(force: true);
    }
  }

  test('serves the self-contained overlay page', () async {
    final (status, type, body) = await request('/');
    expect(status, 200);
    expect(type, 'text/html');
    final html = utf8.decode(body);
    expect(html, contains('team.json'));
    expect(html, isNot(contains('https://')), reason: 'works offline');
  });

  test('team.json reflects the current content on every request', () async {
    var (_, type, body) = await request('/team.json');
    expect(type, 'application/json');
    expect(jsonDecode(utf8.decode(body)), {'team': 'A', 'members': []});
    content = {'team': 'B', 'members': <Object?>[]};
    (_, _, body) = await request('/team.json');
    expect((jsonDecode(utf8.decode(body)) as Map)['team'], 'B');
  });

  test('sprites by form, game and shiny', () async {
    final (status, type, body) = await request(
      '/sprite/pikachu?v=scarlet&shiny=1',
    );
    expect(status, 200);
    expect(type, 'image/png');
    expect(body, png);
    expect(spriteCalls.single, ('pikachu', 'scarlet', true));
    expect((await request('/sprite/missingno')).$1, 404);
  });

  test('a stop during a pending start closes the new socket', () async {
    final other = OverlayServer(
      content: () => const {},
      sprite: (_, _, _) => null,
    );
    final starting = other.start(0);
    await other.stop();
    await expectLater(starting, throwsStateError);
    expect(other.port, isNull);
  });

  test('foreign host names are refused (DNS rebinding)', () async {
    expect((await request('/team.json', host: 'evil.example')).$1, 421);
    expect((await request('/team.json', host: 'localhost')).$1, 200);
  });

  test('read-only: other methods and paths are refused', () async {
    expect((await request('/team.json', method: 'POST')).$1, 405);
    expect((await request('/../etc/passwd')).$1, 404);
    expect((await request('/favicon.ico')).$1, 404);
  });

  test('only reachable on the loopback interface', () async {
    final addresses = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    );
    final external = addresses
        .expand((i) => i.addresses)
        .where((a) => !a.isLoopback)
        .firstOrNull;
    if (external == null) return; // no network in the test environment
    await expectLater(
      Socket.connect(
        external,
        port,
        timeout: const Duration(seconds: 2),
      ).then((s) => s.destroy()),
      throwsA(isA<SocketException>()),
    );
  });

  test('the shown team: chosen one, otherwise the latest edited', () {
    Team team(String id, int day) => Team(
      id: id,
      name: id,
      version: const GameVersionId('red'),
      updatedAt: DateTime(2026, 1, day),
    );
    final teams = [team('a', 1), team('b', 3), team('c', 2)];
    expect(overlayTeamOf(teams, null)?.id, 'b');
    expect(overlayTeamOf(teams, 'c')?.id, 'c');
    expect(overlayTeamOf(teams, 'deleted')?.id, 'b');
    expect(overlayTeamOf(const [], null), isNull);
  });

  test('overlay language follows the app: Flutter resolution of the list', () {
    String resolve(String? ui, List<String> preferred) => overlayUiLocale(ui, [
      for (final l in preferred) Locale(l),
    ]).languageCode;
    expect(resolve(null, ['ja', 'de']), 'de');
    expect(resolve(null, ['fr']), 'fr');
    expect(resolve('it', ['de']), 'it');
    expect(resolve(null, ['ja']), resolve(null, ['ja', 'ko']));
  });

  test('URL with display options', () {
    expect(
      overlayUrl(47474, OverlayLayout.row, names: true),
      'http://127.0.0.1:47474/',
    );
    expect(
      overlayUrl(5000, OverlayLayout.column, names: false),
      'http://127.0.0.1:5000/?layout=column&names=0',
    );
  });
}
