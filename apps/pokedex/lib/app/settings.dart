import 'package:material_ui/material_ui.dart';

/// How the Dex list is shown.
enum DexLayout { list, grid }

/// Personal settings. Stored separately from the catalog.
@immutable
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.gameVersion,
    this.dataLanguage,
    this.uiLanguage,
    this.reduceMotion = false,
    this.recentGames = const [],
    this.dexLayout = DexLayout.list,
    this.dexScopes = const {},
    this.overlayEnabled = false,
    this.overlayPort = defaultOverlayPort,
    this.overlayTeam,
    this.schema = currentSchema,
  });

  /// Default port of the stream overlay (ADR 0018).
  static const defaultOverlayPort = 47474;

  /// Value of [dexScopes] for "every Pokémon of the game".
  static const allPokemonScope = '*';

  factory AppSettings.fromJson(Map<String, Object?> j) => AppSettings(
    themeMode: ThemeMode.values.firstWhere(
      (m) => m.name == j['themeMode'],
      orElse: () => ThemeMode.system,
    ),
    gameVersion: j['gameVersion'] as String?,
    dataLanguage: j['dataLanguage'] as String?,
    uiLanguage: j['uiLanguage'] as String?,
    reduceMotion: (j['reduceMotion'] as bool?) ?? false,
    recentGames: [
      for (final g in (j['recentGames'] as List<Object?>?) ?? const [])
        if (g is String) g,
    ],
    dexLayout: DexLayout.values.firstWhere(
      (l) => l.name == j['dexLayout'],
      orElse: () => DexLayout.list,
    ),
    dexScopes: {
      for (final MapEntry(:key, :value)
          in ((j['dexScopes'] as Map<String, Object?>?) ?? const {}).entries)
        if (value is String) key: value,
    },
    overlayEnabled: (j['overlayEnabled'] as bool?) ?? false,
    overlayPort: switch (j['overlayPort']) {
      final int p when p > 0 && p < 65536 => p,
      _ => defaultOverlayPort,
    },
    overlayTeam: j['overlayTeam'] as String?,
    // 1.0 wrote no schema.
    schema: (j['schema'] as int?) ?? 1,
  );

  /// Schema of the stored settings. 2 (1.1): `gameVersion == null` means
  /// the International Pokédex; in 1 (1.0) it meant the newest game.
  static const currentSchema = 2;

  /// How many recently used games the game picker offers.
  static const maxRecentGames = 4;

  final ThemeMode themeMode;

  /// Selected game version; `null` = the International Pokédex (ADR 0016).
  final String? gameVersion;

  /// Language of the game data; `null` = same as the app language.
  final String? dataLanguage;

  /// UI language; `null` = system language.
  final String? uiLanguage;

  /// Switches animations off in addition to the system setting.
  final bool reduceMotion;

  /// Recently selected game versions, newest first.
  final List<String> recentGames;

  final DexLayout dexLayout;

  /// Shown Pokédex per game version (ADR 0017): a regional Pokédex ID or
  /// [allPokemonScope]. Games without an entry show their first regional
  /// Pokédex.
  final Map<String, String> dexScopes;

  /// Local stream overlay for OBS on computers (ADR 0018); off by default.
  final bool overlayEnabled;
  final int overlayPort;

  /// Team shown in the overlay; `null` = the most recently edited team.
  final String? overlayTeam;

  /// See [currentSchema].
  final int schema;

  AppSettings copyWith({
    ThemeMode? themeMode,
    String? Function()? gameVersion,
    String? Function()? dataLanguage,
    String? Function()? uiLanguage,
    bool? reduceMotion,
    List<String>? recentGames,
    DexLayout? dexLayout,
    Map<String, String>? dexScopes,
    bool? overlayEnabled,
    int? overlayPort,
    String? Function()? overlayTeam,
    int? schema,
  }) => AppSettings(
    themeMode: themeMode ?? this.themeMode,
    gameVersion: gameVersion == null ? this.gameVersion : gameVersion(),
    dataLanguage: dataLanguage == null ? this.dataLanguage : dataLanguage(),
    uiLanguage: uiLanguage == null ? this.uiLanguage : uiLanguage(),
    reduceMotion: reduceMotion ?? this.reduceMotion,
    recentGames: recentGames ?? this.recentGames,
    dexLayout: dexLayout ?? this.dexLayout,
    dexScopes: dexScopes ?? this.dexScopes,
    overlayEnabled: overlayEnabled ?? this.overlayEnabled,
    overlayPort: overlayPort ?? this.overlayPort,
    overlayTeam: overlayTeam == null ? this.overlayTeam : overlayTeam(),
    schema: schema ?? this.schema,
  );

  Map<String, Object?> toJson() => {
    'themeMode': themeMode.name,
    if (gameVersion != null) 'gameVersion': gameVersion,
    if (dataLanguage != null) 'dataLanguage': dataLanguage,
    if (uiLanguage != null) 'uiLanguage': uiLanguage,
    if (reduceMotion) 'reduceMotion': true,
    if (recentGames.isNotEmpty) 'recentGames': recentGames,
    if (dexLayout != DexLayout.list) 'dexLayout': dexLayout.name,
    if (dexScopes.isNotEmpty) 'dexScopes': dexScopes,
    if (overlayEnabled) 'overlayEnabled': true,
    if (overlayPort != defaultOverlayPort) 'overlayPort': overlayPort,
    if (overlayTeam != null) 'overlayTeam': overlayTeam,
    // The instance's own schema: unmigrated settings stay recognisable.
    'schema': schema,
  };
}
