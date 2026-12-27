import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import 'detail_sections.dart';

/// Text from a game with the game it comes from.
class GameTextView extends StatelessWidget {
  const GameTextView({super.key, required this.text, required this.source});

  final ResolvedText text;

  /// Name of the game(s).
  final String source;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text.text, style: textTheme.bodyLarge),
        const SizedBox(height: Space.s),
        Wrap(
          spacing: Space.s,
          runSpacing: Space.xs,
          children: [
            InfoPill(icon: Icons.history_rounded, text: l10n.textFrom(source)),
            if (text.isFallback)
              InfoPill(
                icon: Icons.translate,
                text: l10n.translationMissing(text.language),
              ),
          ],
        ),
      ],
    );
  }
}

/// Pokédex entry of the selected game – or the newest existing one – and the
/// entries of all games (ADR 0021).
class DexEntrySection extends ConsumerWidget {
  const DexEntrySection({
    super.key,
    required this.entries,
    required this.entry,
    required this.form,
    this.formEntry,
  });

  /// All entries of the species, chronologically.
  final List<DexEntry> entries;

  /// The one for the selected game ([dexEntryFor]).
  final DexEntry entry;
  final PokemonForm form;

  /// Entry of the alternate form itself, if there is one.
  final DexEntry? formEntry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(readyCatalogProvider);
    final version = ref.watch(gameContextProvider).version;
    final lang = dataLanguageOf(context, ref);
    final textTheme = Theme.of(context).textTheme;
    final hint = textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final names = {for (final v in catalog.versions) v.id: v.name(lang)};
    final all = groupedDexEntries(entries, lang);
    final ownGame =
        NationalDex.isNational(version.id) ||
        entry.version == version.id ||
        entry.version == version.baseVersionId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GameTextView(
          text: entry.text.resolve(lang),
          source: names[entry.version] ?? entry.version.value,
        ),
        if (!ownGame) ...[
          const SizedBox(height: Space.s),
          Text(
            hasOwnDexEntry(entries, version)
                ? l10n.dexEntryUntranslated(version.name(lang))
                : l10n.dexEntryFallback(version.name(lang)),
            style: hint,
          ),
        ],
        if (!form.isDefault) ...[
          const SizedBox(height: Space.s),
          Text(l10n.dexEntryForms, style: hint),
        ],
        if (formEntry case final own?) ...[
          const SizedBox(height: Space.l),
          Text(l10n.formDexEntry, style: textTheme.titleSmall),
          const SizedBox(height: Space.xs),
          GameTextView(
            text: own.text.resolve(lang),
            source: names[own.version] ?? own.version.value,
          ),
        ],
        if (all.length > 1)
          ExpansionTile(
            key: const PageStorageKey('dex-entries'),
            tilePadding: EdgeInsets.zero,
            title: Text(l10n.dexEntryMore(all.length)),
            children: [
              for (final (versions, text) in all)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    versions.map((v) => names[v] ?? v.value).join(' / '),
                    style: textTheme.labelLarge,
                  ),
                  subtitle: Text(
                    text.isFallback
                        ? '${text.text}\n(${l10n.translationMissing(text.language)})'
                        : text.text,
                    style: textTheme.bodyMedium,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// In-game description of a move, ability or item in the selected game; `null`
/// without any description.
Widget? gameDescription(
  WidgetRef ref,
  List<GameDescription> descriptions,
  String lang,
) {
  final catalog = ref.watch(readyCatalogProvider);
  final d = descriptionFor(
    descriptions,
    ref.watch(gameContextProvider).versionGroup,
    lang,
    orderOf: (g) => catalog.versionGroups[g]?.order ?? 0,
  );
  if (d == null) return null;
  return GameTextView(
    text: d.text.resolve(lang),
    source:
        catalog.versionGroups[d.versionGroup]?.name(lang) ??
        d.versionGroup.value,
  );
}
