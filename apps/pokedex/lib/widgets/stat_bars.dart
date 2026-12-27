import 'package:material_ui/material_ui.dart';
import 'package:mydex_domain/mydex_domain.dart';
import 'package:mydex_game_rules/mydex_game_rules.dart';

import '../app/motion.dart';
import '../app/theme.dart';
import '../l10n/generated/app_localizations.dart';

/// Stats as filled bars with name and number inside.
///
/// The bars grow in one after another and glide to new values when the game
/// changes, so differences between games become visible.
class StatBars extends StatelessWidget {
  const StatBars({
    super.key,
    required this.stats,
    required this.unifiedSpecial,
    this.scale = 200,
    this.showTotal = true,
  });

  final BaseStats stats;

  /// Gen 1: one shared Special stat instead of Sp. Atk/Sp. Def.
  final bool unifiedSpecial;

  /// Value of a full bar.
  final int scale;
  final bool showTotal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final duration = Motion.of(context, Motion.reveal);
    final total = stats.total(unifiedSpecial: unifiedSpecial);
    final rows = [
      for (final s in Stat.values)
        if (!(unifiedSpecial && s == Stat.specialDefense))
          (statLabel(l10n, s, unified: unifiedSpecial), stats[s]),
    ];
    return Column(
      children: [
        for (final (i, (label, value)) in rows.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s),
            child: Semantics(
              label: '$label $value',
              excludeSemantics: true,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: (value / scale).clamp(0, 1)),
                duration: duration,
                curve: Interval(
                  (i * 0.07).clamp(0, 0.5),
                  1,
                  curve: Motion.enter,
                ),
                builder: (context, t, child) => CustomPaint(
                  painter: _BarPainter(
                    fraction: t,
                    track: scheme.surfaceContainerHighest.withValues(
                      alpha: 0.6,
                    ),
                    from: Color.lerp(
                      scheme.primaryContainer,
                      scheme.surfaceContainerLow,
                      0.45,
                    )!,
                    to: scheme.primaryContainer,
                  ),
                  child: child,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 40),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.l,
                      vertical: Space.s,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            label,
                            style: textTheme.labelLarge?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: Space.s),
                        Text(
                          '$value',
                          style: textTheme.titleMedium?.copyWith(
                            color: scheme.onSurface,
                            fontFeatures: tabularFigures,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (showTotal)
          Padding(
            padding: const EdgeInsets.only(top: Space.s),
            child: MergeSemantics(
              child: Wrap(
                spacing: Space.s,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    l10n.statTotal,
                    style: textTheme.labelLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    '$total',
                    style: textTheme.titleLarge?.copyWith(
                      fontFeatures: tabularFigures,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _BarPainter extends CustomPainter {
  const _BarPainter({
    required this.fraction,
    required this.track,
    required this.from,
    required this.to,
  });

  final double fraction;
  final Color track;
  final Color from;
  final Color to;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height * 0.36);
    final shape = RRect.fromRectAndRadius(Offset.zero & size, radius);
    canvas
      ..drawRRect(shape, Paint()..color = track)
      ..save()
      ..clipRRect(shape);
    final fill = Rect.fromLTWH(0, 0, size.width * fraction, size.height);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(fill, radius),
        Paint()
          ..shader = LinearGradient(
            colors: [from, to],
            stops: const [0, 0.5],
          ).createShader(Offset.zero & size),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.fraction != fraction ||
      old.track != track ||
      old.from != from ||
      old.to != to;
}

enum _Mode { base, min, max }

/// Base stats, or the lowest and highest stats a Pokémon can reach at level
/// 50 and 100.
class StatPanel extends StatefulWidget {
  const StatPanel({super.key, required this.stats, required this.ruleset});

  final BaseStats stats;
  final Ruleset ruleset;

  /// Games with training rules of their own (awakening values, effort
  /// levels, stat points) only show base stats instead of wrong numbers.
  static bool supportsRange(Ruleset ruleset) =>
      !const {'lgpe', 'pla', 'champions'}.contains(ruleset.id.value);

  /// Lowest or highest reachable stats at [level].
  static BaseStats extreme(
    BaseStats base,
    Ruleset ruleset,
    int level, {
    required bool best,
  }) {
    final modern = ruleset.statFormula == StatFormula.modern;
    int value(Stat stat) {
      // Shedinja's HP is always 1.
      if (stat == Stat.hp && base.hp == 1) return 1;
      final natures = modern && ruleset.hasNatures && stat != Stat.hp;
      final other = stat == Stat.attack ? Stat.defense : Stat.attack;
      return StatCalculator(ruleset.statFormula).calculate(
        base,
        StatInputs(
          level: level,
          ivs: {for (final s in Stat.values) s: best ? (modern ? 31 : 15) : 0},
          evs: {if (best) stat: modern ? 252 : 65535},
          natureUp: natures ? (best ? stat : other) : null,
          natureDown: natures ? (best ? other : stat) : null,
        ),
      )[stat]!;
    }

    return BaseStats(
      hp: value(Stat.hp),
      attack: value(Stat.attack),
      defense: value(Stat.defense),
      specialAttack: value(Stat.specialAttack),
      specialDefense: value(Stat.specialDefense),
      speed: value(Stat.speed),
    );
  }

  @override
  State<StatPanel> createState() => _StatPanelState();
}

class _StatPanelState extends State<StatPanel> {
  _Mode _mode = _Mode.base;
  int _level = 100;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ruleset = widget.ruleset;
    final unified = ruleset.unifiedSpecial;
    final supported = StatPanel.supportsRange(ruleset);
    final mode = supported ? _mode : _Mode.base;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (supported) ...[
          SegmentedButton<_Mode>(
            segments: [
              ButtonSegment(value: _Mode.base, label: Text(l10n.statModeBase)),
              ButtonSegment(value: _Mode.min, label: Text(l10n.statModeMin)),
              ButtonSegment(value: _Mode.max, label: Text(l10n.statModeMax)),
            ],
            showSelectedIcon: false,
            selected: {mode},
            onSelectionChanged: (s) => setState(() => _mode = s.single),
          ),
          const SizedBox(height: Space.m),
        ],
        if (mode == _Mode.base)
          StatBars(stats: widget.stats, unifiedSpecial: unified)
        else ...[
          StatBars(
            stats: StatPanel.extreme(
              widget.stats,
              ruleset,
              _level,
              best: mode == _Mode.max,
            ),
            unifiedSpecial: unified,
            scale: _level == 100 ? 500 : 250,
            showTotal: false,
          ),
          Wrap(
            spacing: Space.s,
            children: [
              for (final level in const [50, 100])
                ChoiceChip(
                  label: Text(l10n.statRangeLevel(level)),
                  selected: _level == level,
                  onSelected: (_) => setState(() => _level = level),
                ),
            ],
          ),
          const SizedBox(height: Space.xs),
          Text(
            l10n.statRangeHint,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

/// Name of a stat; Gen 1–2 values share Special.
String statLabel(AppLocalizations l10n, Stat s, {bool unified = false}) =>
    switch (s) {
      Stat.hp => l10n.statHp,
      Stat.attack => l10n.statAttack,
      Stat.defense => l10n.statDefense,
      Stat.specialAttack => unified ? l10n.statSpecial : l10n.statSpAtk,
      Stat.specialDefense => l10n.statSpDef,
      Stat.speed => l10n.statSpeed,
    };
