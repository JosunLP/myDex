import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/move_row.dart';
import 'detail_sections.dart';

/// Learnable moves of a form in the selected game, grouped by method.
class LearnsetSection extends ConsumerStatefulWidget {
  const LearnsetSection({super.key, required this.form});

  final FormId form;

  @override
  ConsumerState<LearnsetSection> createState() => _LearnsetSectionState();
}

class _LearnsetSectionState extends ConsumerState<LearnsetSection> {
  static const _inherited = 'pre-evolution';

  /// Chosen way of learning; `null` = the first one there is.
  String? _method;

  @override
  Widget build(BuildContext context) {
    final form = widget.form;
    final l10n = AppLocalizations.of(context);
    final ctx = ref.watch(gameContextProvider);
    final details = ref.watch(catalogDetailsProvider);
    final catalog = ref.watch(readyCatalogProvider);
    final lang = dataLanguageOf(context, ref);
    final entries = details.learnset(form, ctx.versionGroupId);
    if (entries.isEmpty) {
      return DetailSection(child: Text(l10n.noLearnset));
    }

    // Groups in a fixed order; special methods separated by source key.
    final groups = <String, List<LearnsetEntry>>{};
    for (final method in LearnMethod.values) {
      for (final e in entries.where((e) => e.method == method)) {
        final key = method == LearnMethod.other
            ? 'other:${e.methodDetail ?? ''}'
            : method.key;
        groups.putIfAbsent(key, () => []).add(e);
      }
    }
    String title(String key) => switch (key) {
      'level-up' => l10n.learnLevelUp,
      'machine' => l10n.learnMachine,
      'egg' => l10n.learnEgg,
      'tutor' => l10n.learnTutor,
      _ => l10n.learnOtherMethod(key.substring(6).replaceAll('-', '_')),
    };
    String? leading(LearnsetEntry e) => switch (e.method) {
      LearnMethod.levelUp =>
        e.level == 0 ? l10n.learnLevelEvolve : l10n.learnLevel(e.level!),
      LearnMethod.machine => e.machine?.value.toUpperCase(),
      _ => null,
    };
    groups['machine']?.sort(
      (a, b) => (a.machine?.value ?? '').compareTo(b.machine?.value ?? ''),
    );
    int byName(LearnsetEntry a, LearnsetEntry b) =>
        (catalog.moves[a.move]?.name(lang) ?? a.move.value).compareTo(
          catalog.moves[b.move]?.name(lang) ?? b.move.value,
        );
    for (final e in groups.entries) {
      if (e.key != 'level-up' && e.key != 'machine') e.value.sort(byName);
    }
    // Moves of pre-evolutions are kept on evolution.
    final own = {for (final e in entries) e.move};
    final inherited = <MoveId, FormId>{};
    // From the same game as the form's own moves (International Pokédex).
    final group = learnsetGroupOf(form, ctx, details);
    for (final pre
        in group == null
            ? const <FormId>[]
            : preEvolutionsOf(catalog, form, ctx.versionGroupId)) {
      for (final e in details.learnset(pre, group!)) {
        if (!own.contains(e.move)) inherited.putIfAbsent(e.move, () => pre);
      }
    }
    final inheritedSorted = inherited.entries.toList()
      ..sort(
        (a, b) => (catalog.moves[a.key]?.name(lang) ?? a.key.value).compareTo(
          catalog.moves[b.key]?.name(lang) ?? b.key.value,
        ),
      );
    final methods = [
      ...groups.keys,
      if (inheritedSorted.isNotEmpty) _inherited,
    ];
    final method = methods.contains(_method) ? _method! : methods.first;
    final source = NationalDex.isNational(ctx.versionId)
        ? details.newestLearnsetGroups()[form]
        : null;
    final rows = method == _inherited
        ? [
            for (final MapEntry(key: move, value: from) in inheritedSorted)
              (move, catalog.displayName(catalog.forms[from]!)(lang)),
          ]
        : [for (final e in groups[method]!) (e.move, leading(e))];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (source != null)
          Padding(
            padding: const EdgeInsets.only(top: Space.m),
            child: Align(
              alignment: Alignment.centerLeft,
              child: InfoPill(
                icon: Icons.history_rounded,
                text: l10n.learnsetAsOf(
                  catalog.versionGroups[source]?.name(lang) ?? source.value,
                ),
              ),
            ),
          ),
        const SizedBox(height: Space.s),
        Wrap(
          spacing: Space.s,
          children: [
            for (final m in methods)
              ChoiceChip(
                showCheckmark: false,
                label: Text(
                  m == _inherited
                      ? '${l10n.learnPreEvolution} (${inheritedSorted.length})'
                      : '${title(m)} (${groups[m]!.length})',
                ),
                selected: m == method,
                onSelected: (_) => setState(() => _method = m),
              ),
          ],
        ),
        DetailSection(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, (move, text)) in rows.indexed) ...[
                if (i > 0) const Divider(),
                MoveRow(
                  leading: text,
                  name: catalog.moves[move]?.name(lang) ?? move.value,
                  profile: details.moveProfile(move, ctx.versionGroupId),
                  onTap: () => openMove(context, move),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
