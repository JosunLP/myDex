import 'package:material_ui/material_ui.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../app/theme.dart';
import '../l10n/generated/app_localizations.dart';
import 'type_badge.dart';

/// Symbol of a damage class.
IconData damageClassIcon(DamageClass c) => switch (c) {
  DamageClass.physical => Icons.flare,
  DamageClass.special => Icons.adjust,
  DamageClass.status => Icons.change_circle_outlined,
};

/// A move with its data in the current game context.
class MoveRow extends StatelessWidget {
  const MoveRow({
    super.key,
    required this.name,
    required this.profile,
    required this.onTap,
    this.leading,
  });

  final String name;

  /// `null` if there is no data for this game.
  final MoveGameProfile? profile;
  final VoidCallback onTap;
  final String? leading;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final p = profile;
    String num(int? v) => v?.toString() ?? l10n.valueNone;
    final quiet = textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
      fontFeatures: tabularFigures,
    );
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.m),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: Space.m,
          horizontal: Space.xs,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text(name, style: textTheme.titleSmall)),
                if (leading != null) ...[
                  const SizedBox(width: Space.s),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(
                      leading!,
                      textAlign: TextAlign.end,
                      style: textTheme.labelMedium?.copyWith(
                        color: scheme.primary,
                        fontFeatures: tabularFigures,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (p != null) ...[
              const SizedBox(height: Space.xs + 2),
              Wrap(
                spacing: Space.m,
                runSpacing: Space.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TypeBadge(p.type, dense: true),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        damageClassIcon(p.damageClass),
                        size: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: Space.xs),
                      Text(l10n.damageClass(p.damageClass.name), style: quiet),
                    ],
                  ),
                  Semantics(
                    label:
                        '${l10n.movePower} ${num(p.power)}, ${l10n.moveAccuracy} ${num(p.accuracy)}',
                    excludeSemantics: true,
                    child: Text(
                      '${num(p.power)} / ${num(p.accuracy)}',
                      style: quiet,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
