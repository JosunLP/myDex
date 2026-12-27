import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_domain/mydex_domain.dart';
import 'package:mydex_game_rules/mydex_game_rules.dart';

import '../../app/motion.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/dex_decor.dart';
import '../../widgets/evolution_text.dart';
import '../../widgets/motion.dart';
import '../../widgets/form_artwork.dart';
import '../../widgets/type_badge.dart';

/// Heading of a section, on the page above its card.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, Space.m),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 22, color: scheme.primary),
            const SizedBox(width: Space.m),
          ],
          Expanded(
            child: Semantics(
              header: true,
              child: Text(text, style: Theme.of(context).textTheme.titleLarge),
            ),
          ),
        ],
      ),
    );
  }
}

/// A titled card section of a detail page: the title stands on the coloured
/// page, the content on a calm card.
class DetailSection extends StatelessWidget {
  const DetailSection({
    super.key,
    this.title,
    required this.child,
    this.icon,
    this.subtitle,
    this.index = 0,
  });

  final String? title;
  final IconData? icon;
  final String? subtitle;
  final Widget child;

  /// Position for the staggered entrance.
  final int index;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Entrance(
      index: index,
      offset: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            SectionTitle(title!, icon: icon)
          else
            const SizedBox(height: Space.m),
          Card(
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(Radii.xl)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(Space.l),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (subtitle != null) ...[
                    Text(
                      subtitle!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: Space.m),
                  ],
                  child,
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.s),
        ],
      ),
    );
  }
}

/// A form as a small tappable card in its own colour (evolution, forms).
class FormTile extends ConsumerWidget {
  const FormTile({
    super.key,
    required this.form,
    this.current,
    this.width = 96,
  });

  final PokemonForm form;

  /// The form whose page this is shown on, if any.
  final FormId? current;

  /// `null` fills the available width.
  final double? width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(readyCatalogProvider);
    final ctx = ref.watch(gameContextProvider);
    final lang = dataLanguageOf(context, ref);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isCurrent = form.id == current;
    final label = catalog.displayName(form)(lang);
    final types = catalog.profileOf(form, ctx.versionGroupId).types;
    final number = catalog.species[form.speciesId]?.nationalNumber;
    final tint = pokemonTint(ref, form.id, types, scheme);
    final fill = Color.lerp(scheme.surfaceContainerLow, tint, 0.22)!;
    final onOpen = isCurrent ? null : () => openPokemonOf(context, form.id);
    return Semantics(
      button: !isCurrent,
      selected: isCurrent,
      label: label,
      // Replaces the excluded InkWell's action for screen readers.
      onTap: onOpen,
      excludeSemantics: true,
      child: PressScale(
        child: Material(
          color: fill,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.l),
            side: BorderSide(
              color: isCurrent ? scheme.primary : Color.lerp(fill, tint, 0.45)!,
              width: isCurrent ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onOpen,
            child: Container(
              width: width,
              padding: const EdgeInsets.symmetric(
                horizontal: Space.xs + 2,
                vertical: Space.m,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color.lerp(fill, tint, 0.4),
                    ),
                    child: FormArtwork(form.id, size: 64),
                  ),
                  const SizedBox(height: Space.s),
                  if (number != null)
                    Text(
                      DexNumber.format(number),
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontFeatures: tabularFigures,
                      ),
                    ),
                  Text(
                    label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: Space.xs + 2),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final t in types)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: _TypeDot(t),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Symbol of a type on its colour; the tile it is on is labelled as a whole.
class _TypeDot extends StatelessWidget {
  const _TypeDot(this.type);

  final PokemonType type;

  @override
  Widget build(BuildContext context) {
    final style = typeStyle(type, Theme.of(context).brightness);
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: style.fill,
        border: Border.all(color: style.outline),
      ),
      child: TypeIcon(type, size: 14, color: style.text),
    );
  }
}

/// Evolution family: each form with the ways it evolves, left to right.
class EvolutionChain extends ConsumerWidget {
  const EvolutionChain({
    super.key,
    required this.evolutions,
    required this.current,
  });

  final List<ResolvedEvolution> evolutions;
  final FormId current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(readyCatalogProvider);
    final lang = dataLanguageOf(context, ref);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    // Group by the form that evolves, in the order of the family.
    final byFrom = <FormId, List<ResolvedEvolution>>{};
    final forms = <FormId, PokemonForm>{};
    for (final e in evolutions) {
      byFrom.putIfAbsent(e.from.id, () => []).add(e);
      forms[e.from.id] = e.from;
    }
    final line = _line();
    if (line != null) {
      final texts = [
        for (final e in line)
          describeEvolution(e.condition, l10n, catalog, lang),
      ];
      // One line of cards as long as the conditions are short ("Lv. 16").
      if (texts.every((t) => t.length <= 14)) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final arrow = MediaQuery.textScalerOf(context).scale(54);
            final card =
                (constraints.maxWidth - line.length * arrow) /
                (line.length + 1);
            if (card < 84) return _branches(context, ref, byFrom, forms);
            final width = card.clamp(84.0, 150.0);
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FormTile(form: line.first.from, current: current, width: width),
                for (final (i, e) in line.indexed) ...[
                  SizedBox(
                    width: arrow,
                    child: Column(
                      children: [
                        Icon(
                          Icons.arrow_forward_rounded,
                          color: scheme.primary,
                        ),
                        Text(
                          texts[i],
                          textAlign: TextAlign.center,
                          style: textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FormTile(form: e.to, current: current, width: width),
                ],
              ],
            );
          },
        );
      }
    }
    return _branches(context, ref, byFrom, forms);
  }

  /// The evolutions in order if the family is a single line.
  List<ResolvedEvolution>? _line() {
    for (var i = 0; i < evolutions.length; i++) {
      if (i > 0 && evolutions[i].from.id != evolutions[i - 1].to.id) {
        return null;
      }
    }
    return evolutions;
  }

  Widget _branches(
    BuildContext context,
    WidgetRef ref,
    Map<FormId, List<ResolvedEvolution>> byFrom,
    Map<FormId, PokemonForm> forms,
  ) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(readyCatalogProvider);
    final lang = dataLanguageOf(context, ref);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, MapEntry(key: from, value: edges))
            in byFrom.entries.indexed) ...[
          if (i > 0) const SizedBox(height: Space.m),
          if (edges.length > 2)
            _Fan(
              from: FormTile(form: forms[from]!, current: current, width: 116),
              to: [
                for (final e in edges)
                  (
                    describeEvolution(e.condition, l10n, catalog, lang),
                    FormTile(form: e.to, current: current, width: null),
                  ),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                FormTile(form: forms[from]!, current: current),
                const SizedBox(width: Space.s),
                // Arrows stay compact on wide screens.
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final e in edges)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: Space.xs,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        color: scheme.primary,
                                      ),
                                      Text(
                                        describeEvolution(
                                          e.condition,
                                          l10n,
                                          catalog,
                                          lang,
                                        ),
                                        textAlign: TextAlign.center,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: Space.s),
                                FormTile(form: e.to, current: current),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
        ],
      ],
    );
  }
}

/// Many evolutions of one Pokémon: it stands on top, the evolutions follow
/// in columns with their condition above.
class _Fan extends StatelessWidget {
  const _Fan({required this.from, required this.to});

  final Widget from;
  final List<(String, Widget)> to;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final column = MediaQuery.textScalerOf(context).scale(104);
        final columns = math.max(
          1,
          math.min(
            to.length,
            (constraints.maxWidth + Space.s) ~/ (column + Space.s),
          ),
        );
        return Column(
          children: [
            from,
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.xs),
              child: Icon(Icons.arrow_downward_rounded, color: scheme.primary),
            ),
            for (var i = 0; i < to.length; i += columns)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.m),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: Space.s,
                  children: [
                    for (var j = i; j < i + columns; j++)
                      Expanded(
                        child: j >= to.length
                            ? const SizedBox.shrink()
                            : Column(
                                children: [
                                  Text(
                                    to[j].$1,
                                    textAlign: TextAlign.center,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: Space.xs),
                                  SizedBox(
                                    width: double.infinity,
                                    child: to[j].$2,
                                  ),
                                ],
                              ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Defensive type matchups of a type combination in a ruleset, grouped by
/// the damage taken.
class TypeMatchups extends StatelessWidget {
  const TypeMatchups({
    super.key,
    required this.types,
    required this.era,
    this.showNeutral = true,
  });

  final List<PokemonType> types;
  final TypeChartEra era;

  /// Also lists the types that do normal damage.
  final bool showNeutral;

  static String factorText(double f) => switch (f) {
    4 => '×4',
    2 => '×2',
    0.5 => '×½',
    0.25 => '×¼',
    0 => '×0',
    1 => '×1',
    _ => '×$f',
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final chart = TypeChart.forEra(era);
    final valid = [
      for (final t in types)
        if (chart.contains(t)) t,
    ];
    final groups = <double, List<PokemonType>>{};
    for (final attacker in chart.types) {
      groups
          .putIfAbsent(chart.against(attacker, valid), () => [])
          .add(attacker);
    }
    final factors = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    if (factors.length == 1 && factors.single == 1) {
      return Text(l10n.matchupNeutral);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final f in factors)
          if (f != 1 || showNeutral)
            MatchupGroup(
              label: switch (f) {
                4 => l10n.matchupVeryWeak,
                > 1 => l10n.matchupWeak,
                1 => l10n.matchupNormal,
                0.25 => l10n.matchupVeryResist,
                0 => l10n.matchupImmune,
                _ => l10n.matchupResist,
              },
              factor: factorText(f),
              types: groups[f]!,
            ),
      ],
    );
  }
}

/// Types with the same effectiveness under a heading with the factor.
class MatchupGroup extends StatelessWidget {
  const MatchupGroup({
    super.key,
    required this.label,
    required this.factor,
    required this.types,
  });

  final String label;
  final String factor;
  final List<PokemonType> types;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Space.s,
            runSpacing: Space.xs,
            children: [
              Text(
                label,
                style: textTheme.titleSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.m,
                  vertical: Space.xs,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  l10n.matchupFactor(factor),
                  style: textTheme.labelMedium?.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s),
          TypeGrid(types),
        ],
      ),
    );
  }
}

/// Other forms of the species as a horizontal strip.
class OtherForms extends StatelessWidget {
  const OtherForms({super.key, required this.forms, required this.current});

  final List<PokemonForm> forms;
  final FormId current;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    // Without a key of its own it would share the stored scroll position of
    // the page around it.
    key: const PageStorageKey('other-forms'),
    scrollDirection: Axis.horizontal,
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, f) in forms.indexed) ...[
            if (i > 0) const SizedBox(width: Space.s),
            FormTile(form: f, current: current, width: 116),
          ],
        ],
      ),
    ),
  );
}

/// Small pill with an icon and text (data source, hints).
class InfoPill extends StatelessWidget {
  const InfoPill({
    super.key,
    required this.icon,
    required this.text,
    this.tooltip,
    this.color,
  });

  final IconData icon;
  final String text;
  final String? tooltip;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pill = AnimatedContainer(
      duration: Motion.of(context, Motion.short),
      padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: 6),
      decoration: BoxDecoration(
        color: color ?? scheme.surfaceContainerHighest.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: scheme.onSurfaceVariant),
          const SizedBox(width: Space.xs + 2),
          Flexible(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: scheme.onSurface),
            ),
          ),
        ],
      ),
    );
    return tooltip == null ? pill : Tooltip(message: tooltip, child: pill);
  }
}

/// A labelled value as a small tile.
class FactTile extends StatelessWidget {
  const FactTile(this.label, this.value, {super.key});
  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 96),
      padding: const EdgeInsets.symmetric(
        horizontal: Space.m,
        vertical: Space.s + 2,
      ),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(Radii.m),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: Space.xs),
          DefaultTextStyle.merge(
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontFeatures: tabularFigures,
              fontWeight: FontWeight.w800,
            ),
            child: value,
          ),
        ],
      ),
    );
  }
}
