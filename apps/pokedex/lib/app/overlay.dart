import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../l10n/generated/app_localizations.dart';
import 'overlay_server.dart';
import 'providers.dart';
import 'theme.dart';

/// The stream overlay runs on computers, where OBS runs (ADR 0018).
final overlaySupportedProvider = Provider<bool>(
  (ref) =>
      !kIsWeb && (Platform.isLinux || Platform.isMacOS || Platform.isWindows),
);

/// Creates the server; replaceable in tests.
final overlayServerFactoryProvider =
    Provider<
      OverlayServer Function(
        Map<String, Object?> Function() content,
        OverlaySprite sprite,
      )
    >(
      (ref) =>
          (content, sprite) => OverlayServer(content: content, sprite: sprite),
    );

/// State of the overlay server.
@immutable
sealed class OverlayStatus {
  const OverlayStatus();
}

class OverlayStopped extends OverlayStatus {
  const OverlayStopped();
}

class OverlayStarting extends OverlayStatus {
  const OverlayStarting();
}

class OverlayRunning extends OverlayStatus {
  const OverlayRunning(this.port);
  final int port;

  /// Address for OBS's browser source.
  String get url => 'http://127.0.0.1:$port/';
}

class OverlayFailed extends OverlayStatus {
  const OverlayFailed(this.error);
  final String error;
}

/// The team the overlay shows: the chosen one, otherwise the most recently
/// edited one.
Team? overlayTeamOf(List<Team> teams, String? chosen) {
  if (teams.isEmpty) return null;
  final match = teams.where((t) => t.id == chosen).firstOrNull;
  if (match != null) return match;
  return teams.reduce((a, b) => b.updatedAt.isAfter(a.updatedAt) ? b : a);
}

/// Content of `team.json`: what OBS shows. Pure, so it can be tested.
Map<String, Object?> overlayContent({
  required CatalogSnapshot catalog,
  required Team? team,
  required String language,
  required AppLocalizations l10n,
  bool mediaReady = true,
}) {
  final body = <String, Object?>{
    'team': null,
    'members': const <Object?>[],
    // Part of the revision: sprites missing while the media pack was still
    // loading are requested again once it is ready.
    'mediaReady': mediaReady,
  };
  if (team != null && catalog.hasVersion(team.version)) {
    final ctx = catalog.contextFor(team.version);
    body['team'] = team.name;
    body['game'] = ctx.version.name(language);
    body['partySize'] = ctx.ruleset.partySize;
    body['members'] = [
      for (final m in team.members)
        if (catalog.forms[m.form] case final form?)
          _member(catalog, m, form, ctx, language, l10n),
    ];
  } else if (team != null) {
    body['team'] = team.name;
  }
  body['revision'] = _revision(body);
  return body;
}

Map<String, Object?> _member(
  CatalogSnapshot catalog,
  TeamMember m,
  PokemonForm form,
  GameContext ctx,
  String language,
  AppLocalizations l10n,
) {
  final species = catalog.displayName(form)(language);
  final nickname = m.nickname?.trim();
  final types = catalog.profileOf(form, ctx.versionGroupId).types;
  return {
    'form': form.id.value,
    'name': nickname == null || nickname.isEmpty ? species : nickname,
    'species': species,
    'level': m.level,
    'levelLabel': l10n.overlayLevel(m.level),
    'shiny': m.shiny,
    'item': m.item == null ? null : catalog.itemNames[m.item]?.call(language),
    'types': [
      for (final t in types)
        {
          'key': t.key,
          'name': l10n.typeName(t.key),
          'color': _hex(typeColor(t)),
        },
    ],
    'sprite':
        'sprite/${Uri.encodeComponent(form.id.value)}'
        '?v=${Uri.encodeQueryComponent(ctx.versionId.value)}'
        '${m.shiny ? '&shiny=1' : ''}',
  };
}

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// Stable fingerprint of the content: the page redraws only on changes.
String _revision(Map<String, Object?> body) {
  // FNV-1a over the JSON text; deterministic across runs.
  var hash = 0x811c9dc5;
  for (final unit in body.toString().codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
  }
  return hash.toRadixString(16);
}

/// Starts and stops the overlay server with the settings (ADR 0018).
class OverlayController extends Notifier<OverlayStatus> {
  OverlayServer? _server;

  @override
  OverlayStatus build() {
    final enabled = ref.watch(settingsProvider.select((s) => s.overlayEnabled));
    final port = ref.watch(settingsProvider.select((s) => s.overlayPort));
    if (!enabled || !ref.watch(overlaySupportedProvider)) {
      return const OverlayStopped();
    }
    final server = ref.read(overlayServerFactoryProvider)(_content, _sprite);
    _server = server;
    ref.onDispose(() {
      if (identical(_server, server)) _server = null;
      server.stop().ignore();
    });
    server
        .start(port)
        .then((bound) {
          if (identical(_server, server)) state = OverlayRunning(bound);
        })
        .catchError((Object e) {
          if (identical(_server, server)) state = OverlayFailed('$e');
        });
    return const OverlayStarting();
  }

  Map<String, Object?> _content() {
    final catalog = ref.read(catalogProvider).value?.snapshot;
    final settings = ref.read(settingsProvider);
    final ui = overlayUiLocale(
      settings.uiLanguage,
      WidgetsBinding.instance.platformDispatcher.locales,
    );
    // Like the app: without a data language, the resolved UI language.
    final language = settings.dataLanguage ?? ui.languageCode;
    if (catalog == null) {
      return {'team': null, 'members': const <Object?>[], 'revision': '-'};
    }
    return overlayContent(
      catalog: catalog,
      team: overlayTeamOf(
        ref.read(teamsProvider).value ?? const [],
        settings.overlayTeam,
      ),
      language: language,
      l10n: lookupAppLocalizations(ui),
      mediaReady: ref.read(mediaProvider).hasValue,
    );
  }

  Uint8List? _sprite(String form, String? version, bool shiny) => ref
      .read(mediaProvider)
      .value
      ?.spriteFor(
        FormId(form),
        version: version == null ? null : GameVersionId(version),
        shiny: shiny,
      );
}

/// The UI locale exactly as the app resolves it: the chosen UI language, or
/// Flutter's resolution of the preferred system locales against the
/// supported ones (with `ja, de` the app – and so the overlay – is German).
Locale overlayUiLocale(String? uiLanguage, List<Locale> preferred) {
  const supported = AppLocalizations.supportedLocales;
  if (uiLanguage != null) {
    final code = uiLanguage.split(RegExp('[-_]')).first;
    return supported.firstWhere(
      (l) => l.languageCode == code,
      orElse: () => supported.first,
    );
  }
  return basicLocaleListResolution(preferred, supported);
}

final overlayProvider = NotifierProvider<OverlayController, OverlayStatus>(
  OverlayController.new,
);

/// Address of the overlay page with the chosen display options.
String overlayUrl(int port, OverlayLayout layout, {required bool names}) {
  final query = [
    if (layout != OverlayLayout.row) 'layout=${layout.name}',
    if (!names) 'names=0',
  ];
  return 'http://127.0.0.1:$port/${query.isEmpty ? '' : '?${query.join('&')}'}';
}

/// Arrangement of the team on the overlay page.
enum OverlayLayout { row, column, grid }
