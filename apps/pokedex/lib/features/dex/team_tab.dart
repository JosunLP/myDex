import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../teams/team_editor_page.dart';
import '../teams/teams_page.dart';
import 'detail_sections.dart';

/// Teams a Pokémon is part of, and ways to add it to one.
class TeamsOfPokemon extends ConsumerWidget {
  const TeamsOfPokemon({super.key, required this.form});

  final FormId form;

  Future<void> _add(BuildContext context, WidgetRef ref, Team team) async {
    final member = defaultMember(
      form,
      evaluatorFor(ref, team),
      ref.read(catalogDetailsProvider),
    );
    await ref
        .read(teamsProvider.notifier)
        .save(
          team.copyWith(
            members: [...team.members, member],
            updatedAt: DateTime.now(),
          ),
        );
    if (context.mounted) context.go('/teams/${team.id}');
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final count = ref.read(teamsProvider).value?.length ?? 0;
    final team = await ref
        .read(teamsProvider.notifier)
        .create(
          l10n.defaultTeamName(count + 1),
          ref.read(gameContextProvider).versionId,
        );
    if (context.mounted) await _add(context, ref, team);
  }

  Future<void> _choose(
    BuildContext context,
    WidgetRef ref,
    List<Team> teams,
  ) async {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.read(readyCatalogProvider);
    final lang = dataLanguageOf(context, ref);
    final sizes = {
      for (final t in teams)
        t.id: evaluatorFor(ref, t).context.ruleset.partySize,
    };
    final team = await showModalBottomSheet<Team>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final t in teams)
              ListTile(
                enabled: t.members.length < sizes[t.id]!,
                leading: const Icon(Icons.groups_outlined),
                title: Text(t.name),
                subtitle: Text(
                  '${catalog.versionById(t.version)?.name(lang) ?? t.version.value}'
                  ' · ${l10n.teamMembersCount(t.members.length, sizes[t.id]!)}',
                ),
                onTap: () => Navigator.pop(context, t),
              ),
          ],
        ),
      ),
    );
    if (team != null && context.mounted) await _add(context, ref, team);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final teams = ref.watch(teamsProvider).value ?? const <Team>[];
    final own = [
      for (final t in teams)
        if (t.members.any((m) => m.form == form)) t,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (own.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.xl),
            child: Column(
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.groups_outlined,
                    size: 48,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: Space.l),
                Text(
                  l10n.pokemonInNoTeam,
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge,
                ),
                const SizedBox(height: Space.s),
                Text(
                  l10n.pokemonInNoTeamHint,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          )
        else ...[
          SectionTitle(l10n.teamsWithPokemon),
          for (final t in own)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.m),
              child: TeamCard(team: t),
            ),
        ],
        const SizedBox(height: Space.s),
        if (teams.isNotEmpty)
          FilledButton.icon(
            onPressed: () => _choose(context, ref, teams),
            icon: const Icon(Icons.add),
            label: Text(l10n.addToTeam),
          ),
        const SizedBox(height: Space.s),
        OutlinedButton.icon(
          onPressed: () => _create(context, ref),
          icon: const Icon(Icons.group_add_outlined),
          label: Text(l10n.addToNewTeam),
        ),
      ],
    );
  }
}
