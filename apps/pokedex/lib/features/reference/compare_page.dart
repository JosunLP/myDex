import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../../app/motion.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/availability_notice.dart';
import '../../widgets/dex_decor.dart';
import '../../widgets/game_context_selector.dart';
import '../../widgets/search_picker.dart';
import '../../widgets/stat_bars.dart';
import '../../widgets/type_badge.dart';
import '../dex/detail_sections.dart';

/// Lets the user choose a Pokémon of the selected game.
Future<FormId?> pickPokemon(
  BuildContext context,
  WidgetRef ref, {
  required String title,
}) async {
  final l10n = AppLocalizations.of(context);
  final catalog = ref.read(readyCatalogProvider);
  final lang = dataLanguageOf(context, ref);
  final items = ref.read(queriesProvider).list(ref.read(gameContextProvider));
  final result = await showSearchPicker<FormId>(
    context,
    title: title,
    searchHint: l10n.searchHint,
    options: [
      for (final i in items)
        PickerOption(
          i.form.id,
          catalog.displayName(i.form)(lang),
          subtitle: DexNumber.format(i.species.nationalNumber),
          searchText:
              '${i.species.nationalNumber} '
              '${catalog.displayName(i.form).allValues.join(' ')}',
        ),
    ],
  );
  return result?.value;
}

/// Opens the comparison with [a] and a Pokémon the user chooses.
Future<void> startComparison(
  BuildContext context,
  WidgetRef ref,
  FormId a,
) async {
  final b = await pickPokemon(
    context,
    ref,
    title: AppLocalizations.of(context).compareWith,
  );
  if (b == null || !context.mounted) return;
  await context.push(
    Uri(
      path: '/dex/compare',
      queryParameters: {'a': a.value, 'b': b.value},
    ).toString(),
  );
}

/// Two Pokémon side by side with the data of the selected game.
class ComparePage extends ConsumerStatefulWidget {
  const ComparePage({super.key, this.a, this.b});

  final FormId? a;
  final FormId? b;

  @override
  ConsumerState<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends ConsumerState<ComparePage> {
  late FormId? _a = widget.a;
  late FormId? _b = widget.b;

  Future<void> _pick(bool first) async {
    final id = await pickPokemon(
      context,
      ref,
      title: AppLocalizations.of(context).comparePick,
    );
    if (id == null || !mounted) return;
    setState(() => first ? _a = id : _b = id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ctx = ref.watch(gameContextProvider);
    final catalog = ref.watch(readyCatalogProvider);
    final queries = ref.watch(queriesProvider);
    final lang = dataLanguageOf(context, ref);
    PokemonDetail? detail(FormId? id) =>
        id == null || !catalog.forms.containsKey(id)
        ? null
        : queries.detail(id, ctx);
    final a = detail(_a), b = detail(_b);

    Widget both(Widget Function(PokemonDetail) build) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: build(a!)),
        const SizedBox(width: Space.l),
        Expanded(child: build(b!)),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.compareTitle),
        actions: const [
          Flexible(child: GameContextSelector(compact: true)),
          SizedBox(width: Space.s),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.l,
          Space.s,
          Space.l,
          Space.xxxl,
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _Side(detail: a, onPick: () => _pick(true)),
                      ),
                      IconButton(
                        tooltip: l10n.compareSwap,
                        onPressed: a == null && b == null
                            ? null
                            : () => setState(() {
                                final old = _a;
                                _a = _b;
                                _b = old;
                              }),
                        icon: const Icon(Icons.swap_horiz_rounded),
                      ),
                      Expanded(
                        child: _Side(detail: b, onPick: () => _pick(false)),
                      ),
                    ],
                  ),
                  if (a != null && b != null) ...[
                    for (final d in [a, b])
                      if (d.profile.availability !=
                          DataAvailability.confirmedAvailable)
                        Padding(
                          padding: const EdgeInsets.only(top: Space.m),
                          child: AvailabilityNotice(
                            availability: d.profile.availability,
                            pokemonName: catalog.displayName(d.form)(lang),
                            gameName: ctx.version.name(lang),
                          ),
                        ),
                    DetailSection(
                      title: l10n.sectionStats,
                      icon: Icons.bar_chart_rounded,
                      child:
                          a.profile.baseStats == null ||
                              b.profile.baseStats == null
                          ? Text(l10n.compareNoStats(ctx.version.name(lang)))
                          : _StatComparison(
                              a: a.profile.baseStats!,
                              b: b.profile.baseStats!,
                              unifiedSpecial: ctx.ruleset.unifiedSpecial,
                            ),
                    ),
                    DetailSection(
                      title: l10n.sectionMatchups,
                      subtitle: l10n.matchupHint,
                      icon: Icons.shield_outlined,
                      child: both(
                        (d) => d.profile.types.isEmpty
                            ? const DataGapChip()
                            : TypeMatchups(
                                types: d.profile.types,
                                era: ctx.ruleset.typeChartEra,
                                showNeutral: false,
                              ),
                      ),
                    ),
                    if (ctx.ruleset.hasAbilities)
                      DetailSection(
                        title: l10n.sectionAbilities,
                        icon: Icons.bolt,
                        child: both(
                          (d) => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (d.abilities.isEmpty) Text(l10n.valueNone),
                              for (final s in d.abilities)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: Space.s,
                                  ),
                                  child: Text(
                                    s.hidden
                                        ? '${s.ability.name(lang)}\n(${l10n.abilityHidden})'
                                        : s.ability.name(lang),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    DetailSection(
                      title: l10n.sectionProfile,
                      icon: Icons.straighten,
                      child: both(
                        (d) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final (label, value) in [
                              if (d.form.height case final h?)
                                (
                                  l10n.profileHeight,
                                  l10n.profileMetres(h / 10),
                                ),
                              if (d.form.weight case final w?)
                                (
                                  l10n.profileWeight,
                                  l10n.profileKilograms(w / 10),
                                ),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(bottom: Space.s),
                                child: Text('$label: $value'),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Side extends ConsumerWidget {
  const _Side({required this.detail, required this.onPick});

  final PokemonDetail? detail;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final d = detail;
    final name = d == null
        ? l10n.comparePick
        : ref.watch(readyCatalogProvider).displayName(d.form)(
            dataLanguageOf(context, ref),
          );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPick,
        child: Padding(
          padding: const EdgeInsets.all(Space.m),
          child: Column(
            children: [
              if (d == null)
                SizedBox(
                  height: 96,
                  child: Icon(
                    Icons.add_circle_outline,
                    size: 48,
                    color: scheme.primary,
                  ),
                )
              else
                DexThumb(d.form.id, size: 96),
              const SizedBox(height: Space.s),
              Text(
                name,
                textAlign: TextAlign.center,
                style: textTheme.titleMedium,
              ),
              if (d != null && d.profile.types.isNotEmpty) ...[
                const SizedBox(height: Space.s),
                TypeBadges(d.profile.types, dense: true),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Mirrored bars: the first Pokémon grows to the left, the second to the
/// right. The higher number is bold.
class _StatComparison extends StatelessWidget {
  const _StatComparison({
    required this.a,
    required this.b,
    required this.unifiedSpecial,
  });

  final BaseStats a;
  final BaseStats b;
  final bool unifiedSpecial;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final rows = [
      for (final s in Stat.values)
        if (!(unifiedSpecial && s == Stat.specialDefense))
          (statLabel(l10n, s, unified: unifiedSpecial), a[s], b[s], 255),
      (
        l10n.statTotal,
        a.total(unifiedSpecial: unifiedSpecial),
        b.total(unifiedSpecial: unifiedSpecial),
        800,
      ),
    ];
    Widget bar(int value, int max, Color color, Alignment side) => Expanded(
      child: Container(
        height: 10,
        alignment: side,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(999),
        ),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: (value / max).clamp(0, 1)),
          duration: Motion.of(context, Motion.reveal),
          curve: Motion.enter,
          builder: (context, t, _) => FractionallySizedBox(
            widthFactor: t,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ),
      ),
    );
    TextStyle? style(bool higher) => textTheme.bodyMedium?.copyWith(
      fontFeatures: tabularFigures,
      fontWeight: higher ? FontWeight.w800 : FontWeight.w500,
    );
    return Column(
      children: [
        for (final (label, x, y, max) in rows)
          Semantics(
            label: l10n.compareStat(label, x, y),
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.xs),
              child: Column(
                children: [
                  Row(
                    children: [
                      Text('$x', style: style(x >= y)),
                      Expanded(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: textTheme.labelLarge?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Text('$y', style: style(y >= x)),
                    ],
                  ),
                  const SizedBox(height: Space.xs),
                  Row(
                    children: [
                      bar(x, max, scheme.primary, Alignment.centerRight),
                      const SizedBox(width: Space.s),
                      bar(y, max, scheme.tertiary, Alignment.centerLeft),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
