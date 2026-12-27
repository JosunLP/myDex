import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/fact_grid.dart';
import '../../widgets/stat_bars.dart';

/// Size, weight and rarity.
class SizeFacts extends StatelessWidget {
  const SizeFacts({super.key, required this.detail});

  final PokemonDetail detail;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final species = detail.species;
    final form = detail.form;
    return FactGrid([
      if (form.weight case final w?)
        Fact(
          Icons.monitor_weight_outlined,
          l10n.profileWeight,
          l10n.profileKilograms(w / 10),
        ),
      if (form.height case final h?)
        Fact(Icons.straighten, l10n.profileHeight, l10n.profileMetres(h / 10)),
      if (species.legendary || species.mythical)
        Fact(
          Icons.star_outline_rounded,
          l10n.profileRarity,
          species.mythical ? l10n.profileMythical : l10n.profileLegendary,
        ),
    ]);
  }
}

/// Training facts. The source knows no history of them, so they only appear
/// in the International Pokédex (ADR 0021).
class TrainingFacts extends StatelessWidget {
  const TrainingFacts({super.key, required this.detail});

  final PokemonDetail detail;

  /// Chance to catch with a Poké Ball at full HP without a status condition:
  /// four shake checks with the formula of the newest generations.
  static double captureChance(int rate) =>
      math.min(1, math.pow(rate / 3 / 255, 0.75).toDouble()) * 100;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final species = detail.species;
    final form = detail.form;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FactGrid([
          if (form.evYield.isNotEmpty)
            Fact(
              Icons.volunteer_activism_outlined,
              l10n.profileEvYield,
              form.evYield.entries
                  .map((e) => '+${e.value} ${statLabel(l10n, e.key)}')
                  .join(', '),
              wide: true,
            ),
          if (species.captureRate case final c?)
            Fact(
              Icons.casino_outlined,
              l10n.profileCaptureRate,
              '$c / 255',
              detail: l10n.captureChance(
                (captureChance(c) * 10).roundToDouble() / 10,
              ),
              wide: true,
            ),
          if (species.experience case final e?)
            Fact(
              Icons.trending_up_rounded,
              l10n.profileGrowth,
              l10n.growthRate('e$e'),
              detail: l10n.growthPoints(e),
              wide: true,
            ),
          if (species.baseFriendship case final f?)
            Fact(
              Icons.sentiment_satisfied_outlined,
              l10n.profileFriendship,
              '$f',
            ),
        ]),
        const SizedBox(height: Space.m),
        Text(
          l10n.profileCurrentHint,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Gender ratio, egg groups and egg cycles. Facts a game does not have
/// (gender in Gen 1, eggs without breeding) are left out.
class BreedingFacts extends ConsumerWidget {
  const BreedingFacts({super.key, required this.detail});

  final PokemonDetail detail;

  static bool hasFacts(PokemonDetail detail) {
    final ruleset = detail.context.ruleset;
    return (detail.species.genderRate != null && ruleset.generation >= 2) ||
        (ruleset.hasBreeding && detail.species.eggGroups.isNotEmpty);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = dataLanguageOf(context, ref);
    final species = detail.species;
    final ruleset = detail.context.ruleset;
    final current = NationalDex.isNational(detail.context.versionId);
    final gender = ruleset.generation >= 2 ? species.genderRate : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (gender != null && gender != Species.genderless) ...[
          _GenderBar(eighths: gender),
          const SizedBox(height: Space.l),
        ],
        FactGrid([
          if (gender == Species.genderless)
            Fact(
              Icons.block,
              l10n.profileGender,
              l10n.profileGenderless,
              wide: true,
            ),
          if (ruleset.hasBreeding && species.eggGroups.isNotEmpty)
            Fact(
              Icons.egg_outlined,
              l10n.profileEggGroups,
              species.eggGroups.map((g) => g(lang)).join(', '),
              wide: true,
            ),
          if (species.hatchCycles case final c?
              when current && species.hatchable)
            Fact(
              Icons.directions_walk_rounded,
              l10n.profileHatchCycles,
              '$c',
              wide: true,
            ),
        ]),
      ],
    );
  }
}

/// Share of males and females; always with the numbers in words.
class _GenderBar extends StatelessWidget {
  const _GenderBar({required this.eighths});

  /// Eighths of the species that are female.
  final int eighths;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final female = eighths * 12.5, male = 100 - female;
    Widget share(IconData icon, String text, Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: Space.xs),
        Text(text, style: textTheme.labelLarge),
      ],
    );
    const blue = Color(0xFF4E86B0), pink = Color(0xFFB35A78);
    final dark = Theme.of(context).brightness == Brightness.dark;
    Color accent(Color c) =>
        Color.lerp(c, dark ? Colors.white : Colors.black, 0.35)!;
    return MergeSemantics(
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 20,
              child: Row(
                children: [
                  if (eighths < 8)
                    Expanded(
                      flex: 8 - eighths,
                      child: const ColoredBox(
                        color: blue,
                        child: SizedBox.expand(),
                      ),
                    ),
                  if (eighths > 0)
                    Expanded(
                      flex: eighths,
                      child: const ColoredBox(
                        color: pink,
                        child: SizedBox.expand(),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.s),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: Space.xl,
            runSpacing: Space.xs,
            children: [
              share(Icons.male, l10n.genderMale(male), accent(blue)),
              share(Icons.female, l10n.genderFemale(female), accent(pink)),
            ],
          ),
          const SizedBox(height: Space.xs),
          Text(
            l10n.profileGender,
            style: textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
