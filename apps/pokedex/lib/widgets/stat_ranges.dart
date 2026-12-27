import 'package:material_ui/material_ui.dart';
import 'package:mydex_domain/mydex_domain.dart';
import 'package:mydex_game_rules/mydex_game_rules.dart';

import '../app/theme.dart';
import '../l10n/generated/app_localizations.dart';
import 'stat_bars.dart';

/// Lowest and highest stats a Pokémon can reach at level 50 and 100.
class StatRanges extends StatelessWidget {
  const StatRanges({super.key, required this.stats, required this.ruleset});

  final BaseStats stats;
  final Ruleset ruleset;

  /// Games with training rules of their own (awakening values, effort
  /// levels, stat points) are left out instead of showing wrong numbers.
  static bool supports(Ruleset ruleset) =>
      !const {'lgpe', 'pla', 'champions'}.contains(ruleset.id.value);

  (int, int) _range(Stat stat, int level) {
    // Shedinja's HP is always 1.
    if (stat == Stat.hp && stats.hp == 1) return (1, 1);
    final modern = ruleset.statFormula == StatFormula.modern;
    final other = stat == Stat.attack ? Stat.defense : Stat.attack;
    final natures = modern && ruleset.hasNatures && stat != Stat.hp;
    int value({required bool best}) =>
        StatCalculator(ruleset.statFormula).calculate(
          stats,
          StatInputs(
            level: level,
            ivs: {
              for (final s in Stat.values)
                s: best
                    ? modern
                          ? 31
                          : 15
                    : 0,
            },
            evs: {if (best) stat: modern ? 252 : 65535},
            natureUp: natures ? (best ? stat : other) : null,
            natureDown: natures ? (best ? other : stat) : null,
          ),
        )[stat]!;
    return (value(best: false), value(best: true));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final unified = ruleset.unifiedSpecial;
    final number = textTheme.bodyMedium?.copyWith(
      fontFeatures: tabularFigures,
      fontWeight: FontWeight.w700,
    );
    TableRow row(List<Widget> cells) => TableRow(
      children: [
        for (final c in cells)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.xs),
            child: c,
          ),
      ],
    );
    String range(Stat s, int level) {
      final (low, high) = _range(s, level);
      return low == high ? '$low' : '$low–$high';
    }

    return ExpansionTile(
      key: const PageStorageKey('stat-ranges'),
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: Space.m),
      title: Text(l10n.statRange),
      children: [
        Text(
          l10n.statRangeHint,
          style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: Space.s),
        Table(
          columnWidths: const {0: FlexColumnWidth(1.3)},
          children: [
            row([
              const SizedBox.shrink(),
              for (final level in const [50, 100])
                Text(
                  l10n.statRangeLevel(level),
                  textAlign: TextAlign.end,
                  style: textTheme.labelLarge,
                ),
            ]),
            for (final s in Stat.values)
              if (!(unified && s == Stat.specialDefense))
                row([
                  Text(statLabel(l10n, s, unified: unified)),
                  for (final level in const [50, 100])
                    Text(
                      range(s, level),
                      textAlign: TextAlign.end,
                      style: number,
                    ),
                ]),
          ],
        ),
      ],
    );
  }
}
