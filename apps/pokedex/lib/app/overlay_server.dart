import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Image of a form for the overlay: PNG bytes or `null`.
typedef OverlaySprite =
    Uint8List? Function(String form, String? version, bool shiny);

/// Local web server for the stream overlay (ADR 0018).
///
/// It listens on the loopback interface only, answers only requests that
/// address it as `127.0.0.1` or `localhost` (no DNS rebinding) and is
/// read-only: a page for OBS's browser source, the shown team as JSON and the
/// sprites. Nothing leaves the computer.
class OverlayServer {
  OverlayServer({required this.content, required this.sprite});

  /// Current overlay content; read on every request, so changes (also those
  /// arriving via sync) show up without a push.
  final Map<String, Object?> Function() content;
  final OverlaySprite sprite;

  HttpServer? _server;

  /// Incremented by every start and stop: a bind that completes after a
  /// newer start or a stop closes its socket instead of installing it.
  var _generation = 0;

  /// Bound port while running.
  int? get port => _server?.port;

  /// Starts on [port] (0 = any free port) and returns the bound port.
  Future<int> start(int port) async {
    // Claim the generation before any await, so that a stop() during the
    // start is noticed.
    final generation = ++_generation;
    final previous = _server;
    _server = null;
    await previous?.close(force: true);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    if (generation != _generation) {
      await server.close(force: true);
      throw StateError('Overlay start was cancelled');
    }
    server
      ..autoCompress = false
      ..serverHeader = null;
    _server = server;
    server.listen((r) => unawaited(_handle(r)), onError: (Object _) {});
    return server.port;
  }

  Future<void> stop() async {
    _generation++;
    final server = _server;
    _server = null;
    await server?.close(force: true);
  }

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    response.headers
      ..set('Cache-Control', 'no-store')
      ..set('X-Content-Type-Options', 'nosniff')
      ..set('Referrer-Policy', 'no-referrer');
    try {
      if (!_allowedHost(request.headers.value(HttpHeaders.hostHeader))) {
        response.statusCode = HttpStatus.misdirectedRequest;
      } else if (request.method != 'GET' && request.method != 'HEAD') {
        response
          ..statusCode = HttpStatus.methodNotAllowed
          ..headers.set(HttpHeaders.allowHeader, 'GET, HEAD');
      } else {
        _route(request, response);
      }
    } catch (_) {
      response.statusCode = HttpStatus.internalServerError;
    }
    await response.close();
  }

  bool _allowedHost(String? host) {
    final port = this.port;
    return host != null &&
        port != null &&
        (host == '127.0.0.1:$port' || host == 'localhost:$port');
  }

  void _route(HttpRequest request, HttpResponse response) {
    final segments = request.uri.pathSegments;
    final head = request.method == 'HEAD';
    void send(ContentType type, List<int> body) {
      response.headers.contentType = type;
      response.contentLength = body.length;
      if (!head) response.add(body);
    }

    if (segments.isEmpty ||
        (segments.length == 1 && segments.single == 'overlay')) {
      response.headers.set(
        'Content-Security-Policy',
        "default-src 'none'; script-src 'unsafe-inline'; "
            "style-src 'unsafe-inline'; img-src 'self'; connect-src 'self'",
      );
      send(ContentType.html, utf8.encode(overlayPage));
    } else if (segments.length == 1 && segments.single == 'team.json') {
      send(ContentType.json, utf8.encode(jsonEncode(content())));
    } else if (segments.length == 2 && segments.first == 'sprite') {
      final query = request.uri.queryParameters;
      final png = sprite(segments[1], query['v'], query['shiny'] == '1');
      if (png == null) {
        response.statusCode = HttpStatus.notFound;
      } else {
        send(ContentType('image', 'png'), png);
      }
    } else {
      response.statusCode = HttpStatus.notFound;
    }
  }
}

/// The overlay page for OBS. Self-contained (no fonts or scripts from the
/// internet); it polls `team.json` and only redraws on changes. Options as
/// URL parameters: `layout` (row, column, grid), `names`, `levels`, `types`,
/// `empty` (0 hides), `size` (sprite size in pixels), `theme` (dark, light).
const overlayPage = r'''<!doctype html>
<html>
<head>
<meta charset="utf-8">
<title>myDex overlay</title>
<style>
  :root { --size: 96px; --fg: #fff; --card: rgba(18, 18, 24, .72); --line: rgba(255, 255, 255, .14); }
  :root.light { --fg: #15151c; --card: rgba(255, 255, 255, .82); --line: rgba(0, 0, 0, .12); }
  html, body { margin: 0; background: transparent; overflow: hidden; }
  body { font: 700 16px/1.2 system-ui, -apple-system, "Segoe UI", Roboto, sans-serif; color: var(--fg); padding: 8px; }
  #team { display: flex; gap: 10px; }
  #team.column { flex-direction: column; align-items: stretch; width: max-content; }
  #team.grid { display: grid; grid-template-columns: repeat(3, max-content); }
  .slot { position: relative; display: flex; flex-direction: column; align-items: center; width: calc(var(--size) + 28px);
          padding: 6px 4px 8px; border-radius: 16px; background: var(--card); border: 1px solid var(--line); box-sizing: border-box; }
  .column .slot { flex-direction: row; width: auto; min-width: calc(var(--size) + 150px); gap: 8px; padding-right: 14px; }
  .slot img { width: var(--size); height: var(--size); object-fit: contain; image-rendering: pixelated; }
  .slot.empty img { visibility: hidden; }
  .slot.empty::after { content: ""; position: absolute; top: calc(6px + var(--size) / 2 - 14px); left: calc(50% - 14px); width: 24px; height: 24px;
          border: 2px solid var(--line); border-radius: 50%; }
  .column .slot.empty::after { left: calc(4px + var(--size) / 2 - 14px); }
  .text { display: flex; flex-direction: column; align-items: center; max-width: 100%; }
  .column .text { align-items: flex-start; }
  .name { white-space: nowrap; overflow: hidden; text-overflow: ellipsis; max-width: calc(var(--size) + 20px); text-shadow: 0 1px 2px rgba(0, 0, 0, .45); }
  .column .name { max-width: none; }
  :root.light .name { text-shadow: none; }
  .level { font-size: 13px; opacity: .8; font-variant-numeric: tabular-nums; }
  .types { display: flex; gap: 4px; margin-top: 4px; }
  .types i { width: 22px; height: 6px; border-radius: 3px; }
  .hide-names .name, .hide-levels .level, .hide-types .types { display: none; }
  #title { margin: 0 0 6px 4px; font-size: 14px; opacity: .85; }
  #title:empty { display: none; }
</style>
</head>
<body>
<div id="title"></div>
<div id="team"></div>
<script>
(() => {
  const params = new URLSearchParams(location.search);
  const flag = (name, fallback) => params.has(name) ? params.get(name) !== '0' : fallback;
  const layout = ['row', 'column', 'grid'].includes(params.get('layout')) ? params.get('layout') : 'row';
  const size = Math.min(256, Math.max(32, parseInt(params.get('size') || '96', 10) || 96));
  const team = document.getElementById('team');
  const title = document.getElementById('title');
  document.documentElement.style.setProperty('--size', size + 'px');
  if (params.get('theme') === 'light') document.documentElement.classList.add('light');
  team.className = layout;
  if (!flag('names', true)) document.body.classList.add('hide-names');
  if (!flag('levels', true)) document.body.classList.add('hide-levels');
  if (!flag('types', true)) document.body.classList.add('hide-types');
  const showEmpty = flag('empty', true);
  const showTitle = flag('title', false);
  let revision = null;

  function slot(member) {
    const el = document.createElement('div');
    el.className = 'slot' + (member ? '' : ' empty');
    const img = document.createElement('img');
    img.alt = '';
    if (member && member.sprite) img.src = member.sprite;
    el.appendChild(img);
    const text = document.createElement('div');
    text.className = 'text';
    const name = document.createElement('div');
    name.className = 'name';
    name.textContent = member ? member.name : '';
    text.appendChild(name);
    if (member) {
      const level = document.createElement('div');
      level.className = 'level';
      level.textContent = member.levelLabel;
      text.appendChild(level);
      const types = document.createElement('div');
      types.className = 'types';
      for (const t of member.types) {
        const dot = document.createElement('i');
        dot.style.background = t.color;
        dot.title = t.name;
        types.appendChild(dot);
      }
      text.appendChild(types);
    }
    el.appendChild(text);
    return el;
  }

  function render(data) {
    const members = data.members || [];
    const slots = members.map(slot);
    if (showEmpty) for (let i = members.length; i < (data.partySize || 6); i++) slots.push(slot(null));
    team.replaceChildren(...slots);
    title.textContent = showTitle && data.team ? data.team : '';
  }

  async function poll() {
    try {
      const response = await fetch('team.json', { cache: 'no-store' });
      const data = await response.json();
      if (data.revision !== revision) {
        revision = data.revision;
        render(data);
      }
    } catch (e) { /* app closed: keep the last state */ }
    setTimeout(poll, 1000);
  }
  poll();
})();
</script>
</body>
</html>
''';
