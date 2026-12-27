import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mydex_domain/mydex_domain.dart';
import 'package:mydex_game_rules/mydex_game_rules.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/dex_decor.dart';
import '../../widgets/game_context_selector.dart';
import '../../widgets/type_badge.dart';
import '../dex/detail_sections.dart';

/// Effectiveness of types in the rules of the selected game.
class TypeToolPage extends ConsumerStatefulWidget {
  const TypeToolPage({super.key});

  @override
  ConsumerState<TypeToolPage> createState() => _TypeToolPageState();
}

class _TypeToolPageState extends ConsumerState<TypeToolPage> {
  bool _attack = false;

  /// Chosen types, oldest first: one for attacking, up to two defending.
  List<PokemonType> _types = const [];

  void _toggle(PokemonType t) => setState(() {
    if (_types.contains(t)) {
      _types = [
        for (final x in _types)
          if (x != t) x,
      ];
    } else {
      final kept = _attack || _types.length > 1
          ? _types.skip(_attack ? _types.length : 1)
          : _types;
      _types = [...kept, t];
    }
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ctx = ref.watch(gameContextProvider);
    final lang = dataLanguageOf(context, ref);
    final chart = TypeChart.forEra(ctx.ruleset.typeChartEra);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    // A type the selected game does not know no longer counts.
    final types = _types.where(chart.contains).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.typeToolTitle),
        actions: const [
          Flexible(child: GameContextSelector()),
          SizedBox(width: Space.s),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.xxxl),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.typeToolRules(ctx.version.name(lang)),
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: Space.m),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(
                          value: false,
                          icon: const Icon(Icons.shield_outlined),
                          label: Text(l10n.typeToolDefend),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: const Icon(Icons.flash_on_outlined),
                          label: Text(l10n.typeToolAttack),
                        ),
                      ],
                      showSelectedIcon: false,
                      selected: {_attack},
                      onSelectionChanged: (s) => setState(() {
                        _attack = s.single;
                        _types = _types.take(1).toList();
                      }),
                    ),
                  ),
                  const SizedBox(height: Space.m),
                  Text(
                    _attack ? l10n.typeToolPickAttack : l10n.typeToolPickDefend,
                  ),
                  const SizedBox(height: Space.m),
                  Wrap(
                    spacing: Space.s,
                    runSpacing: Space.s,
                    children: [
                      for (final t in chart.types)
                        FilterChip(
                          avatar: CircleAvatar(backgroundColor: typeColor(t)),
                          showCheckmark: false,
                          label: Text(l10n.typeName(t.key)),
                          selected: types.contains(t),
                          onSelected: (_) => _toggle(t),
                        ),
                    ],
                  ),
                  if (types.isNotEmpty) ...[
                    const SizedBox(height: Space.l),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(Space.l),
                        child: _attack
                            ? _AttackResult(type: types.first, chart: chart)
                            : TypeMatchups(
                                types: types,
                                era: ctx.ruleset.typeChartEra,
                              ),
                      ),
                    ),
                    if (!_attack) _SameTypes(types: types),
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

class _AttackResult extends StatelessWidget {
  const _AttackResult({required this.type, required this.chart});

  final PokemonType type;
  final TypeChart chart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    List<PokemonType> where(bool Function(double) test) => [
      for (final t in chart.types)
        if (test(chart.single(type, t))) t,
    ];
    final rows = [
      (l10n.typeToolStrong, '×2', where((f) => f > 1)),
      (l10n.typeToolWeak, '×½', where((f) => f > 0 && f < 1)),
      (l10n.typeToolNone, '×0', where((f) => f == 0)),
    ];
    if (rows.every((r) => r.$3.isEmpty)) return Text(l10n.matchupNeutral);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (label, factor, types) in rows)
          if (types.isNotEmpty) ...[
            Text(label, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: Space.s),
            Wrap(
              spacing: Space.xs,
              runSpacing: Space.xs,
              children: [
                for (final t in types)
                  TypeBadge(t, dense: true, trailing: factor),
              ],
            ),
            const SizedBox(height: Space.m),
          ],
      ],
    );
  }
}

/// Pokémon of the selected game with exactly the chosen types.
class _SameTypes extends ConsumerWidget {
  const _SameTypes({required this.types});

  final List<PokemonType> types;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(readyCatalogProvider);
    final lang = dataLanguageOf(context, ref);
    final wanted = types.toSet();
    final matches = [
      for (final i
          in ref.watch(queriesProvider).list(ref.watch(gameContextProvider)))
        if (i.profile.types.length == wanted.length &&
            i.profile.types.every(wanted.contains))
          i.form,
    ];
    return DetailSection(
      title: l10n.typeToolPokemon(matches.length),
      icon: Icons.catching_pokemon,
      child: Wrap(
        spacing: Space.s,
        runSpacing: Space.s,
        children: [
          for (final f in matches)
            ActionChip(
              avatar: DexThumb(f.id, size: 24),
              label: Text(catalog.displayName(f)(lang)),
              onPressed: () => openPokemonOf(context, f.id),
            ),
        ],
      ),
    );
  }
}
