import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// A value in an outlined pill with its label below.
@immutable
class Fact {
  const Fact(
    this.icon,
    this.label,
    this.value, {
    this.detail,
    this.wide = false,
  });

  final IconData icon;
  final String label;
  final String value;

  /// Quieter addition to the value.
  final String? detail;

  /// Takes a row of its own.
  final bool wide;
}

/// Facts in two columns; a single one at the end fills the width.
class FactGrid extends StatelessWidget {
  const FactGrid(this.facts, {super.key});

  final List<Fact> facts;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns =
          constraints.maxWidth >= MediaQuery.textScalerOf(context).scale(290)
          ? 2
          : 1;
      final rows = <List<Fact>>[];
      for (final f in facts) {
        final last = rows.lastOrNull;
        if (f.wide ||
            last == null ||
            last.length == columns ||
            last.first.wide) {
          rows.add([f]);
        } else {
          last.add(f);
        }
      }
      return Column(
        children: [
          for (final (i, row) in rows.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : Space.m),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (j, f) in row.indexed) ...[
                    if (j > 0) const SizedBox(width: Space.m),
                    Expanded(child: _FactPill(f)),
                  ],
                ],
              ),
            ),
        ],
      );
    },
  );
}

class _FactPill extends StatelessWidget {
  const _FactPill(this.fact);

  final Fact fact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(
              horizontal: Space.m,
              vertical: Space.s,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Radii.l),
              border: Border.all(color: scheme.outlineVariant, width: 1.4),
            ),
            child: Text.rich(
              TextSpan(
                text: fact.value,
                style: textTheme.titleSmall?.copyWith(
                  fontFeatures: tabularFigures,
                ),
                children: [
                  if (fact.detail != null)
                    TextSpan(
                      text: '  ${fact.detail}',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: Space.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(fact.icon, size: 16, color: scheme.onSurfaceVariant),
              const SizedBox(width: Space.xs + 2),
              Flexible(
                child: Text(
                  fact.label,
                  textAlign: TextAlign.center,
                  style: textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
