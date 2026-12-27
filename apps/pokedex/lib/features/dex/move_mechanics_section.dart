import 'package:material_ui/material_ui.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/stat_bars.dart';
import 'detail_sections.dart';

/// Target, properties and numeric effects of a move. The source only knows
/// the newest state, so this is shown in the International Pokédex only
/// (ADR 0021).
class MoveMechanicsSection extends StatelessWidget {
  const MoveMechanicsSection({super.key, required this.mechanics});

  final MoveMechanics mechanics;

  static String _range(int? min, int? max) =>
      min == null || min == max ? '$max' : '$min–$max';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final hint = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final e = mechanics.effect;
    String key(String s) => s.replaceAll('-', '_');
    String chance(String effect, int percent) =>
        percent == 0 ? effect : l10n.mechanicsChance(effect, percent);
    String stat((String, int) change) {
      final (name, stages) = change;
      final label = switch (name) {
        'attack' => statLabel(l10n, Stat.attack),
        'defense' => statLabel(l10n, Stat.defense),
        'special-attack' => statLabel(l10n, Stat.specialAttack),
        'special-defense' => statLabel(l10n, Stat.specialDefense),
        'speed' => statLabel(l10n, Stat.speed),
        'accuracy' => l10n.statAccuracy,
        'evasion' => l10n.statEvasion,
        _ => name,
      };
      return '${stages > 0 ? '+' : '−'}${stages.abs()} $label';
    }

    final facts = <(String, String)>[
      if (mechanics.target case final target?)
        (l10n.mechanicsTarget, l10n.moveTarget(key(target))),
      if (e != null) ...[
        if ((e.maxHits ?? 1) > 1)
          (l10n.mechanicsHits, _range(e.minHits, e.maxHits)),
        if ((e.maxTurns ?? 1) > 1)
          (l10n.mechanicsTurns, _range(e.minTurns, e.maxTurns)),
        if (e.ailment case final ailment?)
          (
            l10n.mechanicsAilment,
            chance(l10n.moveAilment(key(ailment)), e.ailmentChance),
          ),
        if (e.flinchChance > 0)
          (l10n.mechanicsFlinch, l10n.percentValue(e.flinchChance)),
        if (e.statChanges.isNotEmpty)
          (
            l10n.mechanicsStats,
            chance(e.statChanges.map(stat).join(', '), e.statChance),
          ),
        if (e.drain > 0) (l10n.mechanicsDrain, l10n.percentValue(e.drain)),
        if (e.drain < 0) (l10n.mechanicsRecoil, l10n.percentValue(-e.drain)),
        if (e.healing > 0)
          (l10n.mechanicsHealing, l10n.percentValue(e.healing)),
        if (e.healing < 0) (l10n.mechanicsCost, l10n.percentValue(-e.healing)),
        if (e.critStage > 0)
          (l10n.mechanicsCrit, l10n.mechanicsCritStage(e.critStage)),
      ],
    ];
    final flags = mechanics.flags;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: Space.s,
          runSpacing: Space.s,
          children: [
            for (final (label, value) in facts)
              MergeSemantics(child: FactTile(label, Text(value))),
          ],
        ),
        if (flags != null && flags.isNotEmpty) ...[
          const SizedBox(height: Space.m),
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              for (final f in flags)
                InfoPill(icon: Icons.check, text: l10n.moveFlag(key(f))),
            ],
          ),
        ],
        const SizedBox(height: Space.m),
        Text(l10n.mechanicsHint, style: hint),
        if (flags == null || e == null) ...[
          const SizedBox(height: Space.xs),
          Text(l10n.mechanicsGap, style: hint),
        ],
      ],
    );
  }
}
