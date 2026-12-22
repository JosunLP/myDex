import 'package:mydex_domain/mydex_domain.dart';

/// Which in-game text applies (ADR 0021). Texts are never mixed: each one
/// comes from one named game.

/// The Pokédex entry to show for [version]: the game's own entry, that of the
/// base game for expansions, otherwise the newest existing one.
///
/// Entries in [language] win over those that would need a fallback language.
/// [entries] are in chronological order; `null` if there are none.
DexEntry? dexEntryFor(
  List<DexEntry> entries,
  GameVersion version,
  String language,
) {
  final candidates = _inLanguage(entries, (e) => e.text, language);
  for (final id in [version.id, ?version.baseVersionId]) {
    for (final e in candidates) {
      if (e.version == id) return e;
    }
  }
  return candidates.lastOrNull;
}

/// The description of a move or ability in [group]: the newest wording that
/// is not newer than the game, otherwise (games before the first
/// descriptions) the earliest. [orderOf] gives the chronological position of
/// a version group.
GameDescription? descriptionFor(
  List<GameDescription> descriptions,
  VersionGroup group,
  String language, {
  required int Function(VersionGroupId) orderOf,
}) {
  final candidates = _inLanguage(descriptions, (d) => d.text, language);
  return candidates
          .where((d) => orderOf(d.versionGroup) <= group.order)
          .lastOrNull ??
      candidates.firstOrNull;
}

/// Whether [version] (or its base game) has an entry in any language.
bool hasOwnDexEntry(List<DexEntry> entries, GameVersion version) => entries.any(
  (e) => e.version == version.id || e.version == version.baseVersionId,
);

/// Entries of all games with equal texts merged, newest first. Entries
/// without a translation stay in the list in their fallback language.
List<(List<GameVersionId>, ResolvedText)> groupedDexEntries(
  List<DexEntry> entries,
  String language,
) {
  final byText = <String, (List<GameVersionId>, ResolvedText)>{};
  for (final e in entries.reversed) {
    final text = e.text.resolve(language);
    byText.putIfAbsent(text.text, () => ([], text)).$1.insert(0, e.version);
  }
  return byText.values.toList();
}

List<T> _inLanguage<T>(
  List<T> all,
  LocalizedText Function(T) text,
  String language,
) {
  final exact = [
    for (final e in all)
      if (text(e).has(language)) e,
  ];
  return exact.isEmpty ? all : exact;
}
