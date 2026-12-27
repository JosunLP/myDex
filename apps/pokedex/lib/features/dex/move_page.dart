import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/dex_decor.dart';
import '../../widgets/game_context_selector.dart';
import '../../widgets/motion.dart';
import '../../widgets/type_badge.dart';
import 'detail_sections.dart';
import 'dex_entry_section.dart';
import 'move_mechanics_section.dart';

/// A move in the selected game, its history and who learns it.
class MovePage extends ConsumerWidget {
  const MovePage({super.key, required this.moveId});

  final MoveId moveId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(readyCatalogProvider);
    final details = ref.watch(catalogDetailsProvider);
    final ctx = ref.watch(gameContextProvider);
    final national = NationalDex.isNational(ctx.versionId);
    final lang = dataLanguageOf(context, ref);
    final move = catalog.moves[moveId];
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.expanded;
    final gameName = ctx.version.name(lang);

    if (move == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.noResults(moveId.value))),
      );
    }
    final profile = details.moveProfile(moveId, ctx.versionGroupId);
    final history = _collapse(details.moveHistory(moveId));
    final learners = details.learnersOf(moveId, ctx.versionGroupId)
      ..sort((a, b) {
        final fa = catalog.forms[a.form]!, fb = catalog.forms[b.form]!;
        final na = catalog.species[fa.speciesId]!.nationalNumber;
        final nb = catalog.species[fb.speciesId]!.nationalNumber;
        return na != nb
            ? na.compareTo(nb)
            : a.form.value.compareTo(b.form.value);
      });
    final description = profile == null
        ? null
        : gameDescription(ref, details.moveDescriptions(moveId), lang);
    final mechanics = profile == null ? null : details.moveMechanics(moveId);
    String num(int? v) => v?.toString() ?? l10n.valueNone;
    final tint = profile == null ? scheme.primary : typeColor(profile.type);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color.lerp(scheme.surface, tint, 0.5),
        actions: const [
          Flexible(child: GameContextSelector()),
          SizedBox(width: Space.s),
        ],
      ),
      body: EntranceScope(
        child: ListView(
          padding: const EdgeInsets.only(bottom: Space.xxxl),
          children: [
            TintBackdrop(
              tint: tint,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(Radii.xl),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.l,
                  Space.s,
                  Space.l,
                  Space.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        move.name(lang),
                        style: textTheme.headlineMedium,
                      ),
                    ),
                    const SizedBox(height: Space.m),
                    if (profile == null)
                      Text(l10n.moveNotInGame(gameName))
                    else
                      Wrap(
                        spacing: Space.s,
                        runSpacing: Space.s,
                        children: [
                          FactTile(l10n.moveType, TypeBadge(profile.type)),
                          FactTile(
                            l10n.moveCategory,
                            Text(l10n.damageClass(profile.damageClass.name)),
                          ),
                          FactTile(l10n.movePower, Text(num(profile.power))),
                          FactTile(
                            l10n.moveAccuracy,
                            Text(num(profile.accuracy)),
                          ),
                          FactTile(l10n.movePp, Text(num(profile.pp))),
                          FactTile(
                            l10n.movePriority,
                            Text('${profile.priority}'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.l),
              child: Column(
                children: [
                  if (description != null)
                    DetailSection(
                      index: 0,
                      title: l10n.sectionDescription,
                      icon: Icons.menu_book_outlined,
                      child: description,
                    ),
                  if (mechanics != null)
                    DetailSection(
                      index: 1,
                      title: l10n.sectionMechanics,
                      icon: Icons.tune_rounded,
                      child: MoveMechanicsSection(mechanics: mechanics),
                    ),
                  if (history.length > 1)
                    DetailSection(
                      index: 1,
                      title: l10n.moveHistory,
                      icon: Icons.history_rounded,
                      child: Column(
                        children: [
                          for (final (from, to, p) in history)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: TypeBadge(p.type, dense: true),
                              title: Text(
                                from == to
                                    ? catalog.versionGroups[from]!.name(lang)
                                    : '${catalog.versionGroups[from]!.name(lang)} – ${catalog.versionGroups[to]!.name(lang)}',
                              ),
                              subtitle: Text(
                                '${l10n.typeName(p.type.key)} · ${l10n.damageClass(p.damageClass.name)} · '
                                '${l10n.movePower} ${num(p.power)} · ${l10n.moveAccuracy} ${num(p.accuracy)} · '
                                '${l10n.movePp} ${num(p.pp)}',
                              ),
                            ),
                        ],
                      ),
                    ),
                  DetailSection(
                    index: 2,
                    title: national
                        ? l10n.moveLearnersNational
                        : l10n.moveLearners(gameName),
                    icon: Icons.catching_pokemon,
                    child: learners.isEmpty
                        ? Text(l10n.noLearners)
                        : Wrap(
                            spacing: Space.s,
                            runSpacing: Space.s,
                            children: [
                              for (final learner in learners)
                                ActionChip(
                                  avatar: DexThumb(learner.form, size: 24),
                                  label: Text(
                                    catalog.displayName(
                                      catalog.forms[learner.form]!,
                                    )(lang),
                                  ),
                                  onPressed: () => openPokemon(
                                    context,
                                    learner.form,
                                    wide: wide,
                                  ),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Merges consecutive version groups with equal data.
  static List<(VersionGroupId, VersionGroupId, MoveGameProfile)> _collapse(
    List<(VersionGroupId, MoveGameProfile)> history,
  ) {
    final result = <(VersionGroupId, VersionGroupId, MoveGameProfile)>[];
    for (final (group, profile) in history) {
      if (result.isNotEmpty && result.last.$3.sameValuesAs(profile)) {
        result[result.length - 1] = (result.last.$1, group, result.last.$3);
      } else {
        result.add((group, group, profile));
      }
    }
    return result;
  }
}
