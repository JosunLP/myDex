import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../app/motion.dart';
import '../app/theme.dart';
import '../l10n/generated/app_localizations.dart';

/// Symbol of a type. Types without a fitting material icon are drawn.
class TypeIcon extends StatelessWidget {
  const TypeIcon(this.type, {super.key, required this.size, this.color});

  final PokemonType type;
  final double size;
  final Color? color;

  static IconData? _icon(PokemonType type) => switch (type) {
    PokemonType.normal => Icons.trip_origin,
    PokemonType.fire => Icons.local_fire_department,
    PokemonType.water => Icons.water_drop,
    PokemonType.electric => Icons.bolt,
    PokemonType.grass => Icons.eco,
    PokemonType.ice => Icons.ac_unit,
    PokemonType.fighting => Icons.sports_mma,
    PokemonType.poison => Icons.science,
    PokemonType.ground => Icons.landscape,
    PokemonType.flying => Icons.air,
    PokemonType.psychic => Icons.visibility,
    PokemonType.bug => Icons.pest_control,
    PokemonType.rock => Icons.diamond,
    PokemonType.dark => Icons.dark_mode,
    PokemonType.steel => Icons.hexagon,
    PokemonType.fairy => Icons.auto_awesome,
    PokemonType.ghost || PokemonType.dragon => null,
  };

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? IconTheme.of(context).color ?? Colors.black;
    final icon = _icon(type);
    return ExcludeSemantics(
      child: icon != null
          ? Icon(icon, size: size, color: color)
          : CustomPaint(
              size: Size.square(size),
              painter: type == PokemonType.ghost
                  ? _GhostPainter(color)
                  : _ClawPainter(color),
            ),
    );
  }
}

class _GhostPainter extends CustomPainter {
  const _GhostPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final body = Path()
      ..moveTo(4, 21)
      ..lineTo(4, 11)
      ..arcToPoint(const Offset(20, 11), radius: const Radius.circular(8))
      ..lineTo(20, 21)
      ..lineTo(17.3, 18.6)
      ..lineTo(14.7, 21)
      ..lineTo(12, 18.6)
      ..lineTo(9.3, 21)
      ..lineTo(6.7, 18.6)
      ..close();
    final eyes = Path()
      ..addOval(Rect.fromCircle(center: const Offset(9, 11), radius: 1.7))
      ..addOval(Rect.fromCircle(center: const Offset(15, 11), radius: 1.7));
    canvas.drawPath(
      Path.combine(PathOperation.difference, body, eyes),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_GhostPainter old) => old.color != color;
}

/// Three claw marks (dragon).
class _ClawPainter extends CustomPainter {
  const _ClawPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()..color = color;
    for (final (x, top, bottom) in const [
      (4.0, 5.0, 19.0),
      (9.5, 2.5, 22.0),
      (15.0, 5.0, 19.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(x + 5, top)
          ..quadraticBezierTo(x + 4.6, (top + bottom) / 2, x - 0.5, bottom)
          ..quadraticBezierTo(x + 0.4, (top + bottom) / 2, x + 5, top)
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ClawPainter old) => old.color != color;
}

/// A type with its symbol, colour and always with text (no information by
/// colour alone).
class TypeBadge extends StatelessWidget {
  const TypeBadge(
    this.type, {
    super.key,
    this.dense = false,
    this.expand = false,
    this.trailing,
    this.onColor,
  });

  final PokemonType type;
  final bool dense;

  /// Fills the available width, the name centred.
  final bool expand;

  /// Optional extra text, e.g. a damage multiplier (“×2”).
  final String? trailing;

  /// On a coloured card: text in this colour on a translucent fill instead
  /// of the type colour.
  final Color? onColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = typeStyle(type, theme.brightness);
    final on = onColor;
    final text = on ?? style.text;
    // Away from the text colour, so the contrast of the card only grows.
    final fill = on == null
        ? style.fill
        : (on.computeLuminance() > 0.5 ? Colors.black : Colors.white)
              .withValues(alpha: 0.18);
    final label = AppLocalizations.of(context).typeName(type.key);
    final textStyle =
        (dense ? theme.textTheme.labelSmall : theme.textTheme.labelLarge)
            ?.copyWith(color: text, fontWeight: FontWeight.w700, height: 1.2);
    final name = Text(
      label,
      style: textStyle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: expand ? TextAlign.center : null,
    );
    return AnimatedContainer(
      duration: Motion.of(context, Motion.medium),
      curve: Motion.standard,
      constraints: BoxConstraints(minHeight: expand && !dense ? 40 : 0),
      padding: EdgeInsets.symmetric(
        horizontal: dense ? Space.s : Space.m,
        vertical: dense ? 3 : 6,
      ),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: on?.withValues(alpha: 0.28) ?? style.outline,
          width: dense ? 1 : 1.4,
        ),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [
          TypeIcon(type, size: dense ? 13 : 18, color: text),
          SizedBox(width: dense ? 4 : 6),
          if (expand)
            Expanded(
              // Long names shrink a little instead of losing letters.
              child: Center(
                child: FittedBox(fit: BoxFit.scaleDown, child: name),
              ),
            )
          else
            Flexible(child: name),
          if (trailing != null) ...[
            SizedBox(width: dense ? 4 : 6),
            Text(
              trailing!,
              style: textStyle?.copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: tabularFigures,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class TypeBadges extends StatelessWidget {
  const TypeBadges(
    this.types, {
    super.key,
    this.dense = false,
    this.expand = false,
    this.onColor,
  });

  final List<PokemonType> types;
  final bool dense;

  /// Shares the width equally between the types.
  final bool expand;
  final Color? onColor;

  @override
  Widget build(BuildContext context) => expand
      ? Row(
          children: [
            for (final (i, t) in types.indexed) ...[
              if (i > 0) const SizedBox(width: Space.s),
              Expanded(
                child: TypeBadge(
                  t,
                  dense: dense,
                  expand: true,
                  onColor: onColor,
                ),
              ),
            ],
          ],
        )
      : Wrap(
          spacing: dense ? Space.xs : Space.s,
          runSpacing: Space.xs,
          children: [
            for (final t in types) TypeBadge(t, dense: dense, onColor: onColor),
          ],
        );
}

/// Types in equal columns; the last row fills the width.
class TypeGrid extends StatelessWidget {
  const TypeGrid(this.types, {super.key});

  final List<PokemonType> types;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final column = MediaQuery.textScalerOf(context).scale(112);
      final columns = math.max(1, constraints.maxWidth ~/ column).clamp(1, 5);
      return Column(
        children: [
          for (var i = 0; i < types.length; i += columns)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : Space.s),
              child: TypeBadges(
                types.sublist(i, math.min(i + columns, types.length)),
                expand: true,
              ),
            ),
        ],
      );
    },
  );
}
