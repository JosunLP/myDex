import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/stat_bars.dart';
import 'detail_sections.dart';

/// Size, gender, breeding and training facts. Facts a game does not have
/// (gender in Gen 1, eggs without breeding) are left out; values without a
/// history in the source only appear in the International Pokédex.
class ProfileSection extends ConsumerWidget {
  const ProfileSection({super.key, required this.detail});

  final PokemonDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = dataLanguageOf(context, ref);
    final species = detail.species;
    final form = detail.form;
    final ruleset = detail.context.ruleset;
    final current = NationalDex.isNational(detail.context.versionId);
    String gender(int eighths) => eighths == Species.genderless
        ? l10n.profileGenderless
        : l10n.profileGenderRatio(100 - eighths * 12.5, eighths * 12.5);

    final facts = <(String, String)>[
      if (form.height case final h?)
        (l10n.profileHeight, l10n.profileMetres(h / 10)),
      if (form.weight case final w?)
        (l10n.profileWeight, l10n.profileKilograms(w / 10)),
      if (species.legendary || species.mythical)
        (
          l10n.profileRarity,
          species.mythical ? l10n.profileMythical : l10n.profileLegendary,
        ),
      if (species.genderRate case final g? when ruleset.generation >= 2)
        (l10n.profileGender, gender(g)),
      if (ruleset.hasBreeding && species.eggGroups.isNotEmpty)
        (
          l10n.profileEggGroups,
          species.eggGroups.map((g) => g(lang)).join(', '),
        ),
      if (current) ...[
        if (species.hatchCycles case final c? when species.hatchable)
          (l10n.profileHatchCycles, '$c'),
        if (species.captureRate case final c?)
          (l10n.profileCaptureRate, '$c / 255'),
        if (species.baseFriendship case final f?)
          (l10n.profileFriendship, '$f'),
        if (species.experience case final e?)
          (
            l10n.profileExperience,
            NumberFormat.decimalPattern(l10n.localeName).format(e),
          ),
        if (form.evYield.isNotEmpty)
          (
            l10n.profileEvYield,
            form.evYield.entries
                .map((e) => '+${e.value} ${statLabel(l10n, e.key)}')
                .join(', '),
          ),
      ],
    ];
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
        if (current) ...[
          const SizedBox(height: Space.m),
          Text(
            l10n.profileCurrentHint,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
