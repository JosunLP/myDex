import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../app/motion.dart';
import '../app/providers.dart';
import '../app/theme.dart';
import '../l10n/generated/app_localizations.dart';
import 'search_field.dart';

/// Colour accent of a generation in the game picker.
Color generationColor(int generation) => switch (generation) {
  1 => const Color(0xFFD9534F),
  2 => const Color(0xFFE0A526),
  3 => const Color(0xFF3FA66B),
  4 => const Color(0xFF4A86D8),
  5 => const Color(0xFF6E6E7A),
  6 => const Color(0xFF3C7DD9),
  7 => const Color(0xFFE5763B),
  8 => const Color(0xFF9B59B6),
  _ => const Color(0xFFC0392B),
};

/// The global Pokédex/game picker as a compact pill – the context is always
/// visible and one tap away.
class GameContextSelector extends ConsumerWidget {
  const GameContextSelector({
    super.key,
    this.expanded = false,
    this.compact = false,
  });

  /// Fills the available width (sidebar) instead of hugging its content.
  final bool expanded;

  /// Only the symbol, where a title needs the room; screen readers still
  /// hear the game.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ctx = ref.watch(gameContextProvider);
    final national = ref.watch(isNationalProvider);
    final lang = dataLanguageOf(context, ref);
    final scheme = Theme.of(context).colorScheme;
    final name = ctx.version.name(lang);
    final label = Row(
      mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Icon(
          national ? Icons.public : Icons.videogame_asset_outlined,
          size: 18,
          color: national ? scheme.primary : generationColor(ctx.generation),
        ),
        if (!compact) ...[
          const SizedBox(width: Space.s),
          Flexible(
            fit: expanded ? FlexFit.tight : FlexFit.loose,
            child: AnimatedSwitcher(
              duration: Motion.of(context, Motion.short),
              child: Text(
                name,
                key: ValueKey(name),
                maxLines: expanded ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          ),
        ],
        const SizedBox(width: Space.xs),
        Icon(Icons.expand_more, size: 20, color: scheme.onSurfaceVariant),
      ],
    );
    return Tooltip(
      message: l10n.selectGame,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: '${l10n.selectGame}: $name',
        // Replaces the excluded InkWell's action for screen readers.
        onTap: () => showGamePicker(context),
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: expanded ? double.infinity : 240,
            minHeight: 48,
          ),
          child: Material(
            color: scheme.surfaceContainerHigh,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => showGamePicker(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.m,
                  vertical: Space.m,
                ),
                child: label,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Key of the game picker (tests, scrolling).
const gamePickerKey = ValueKey('gamePicker');

/// Opens the picker: a sheet on phones, a dialog on large screens.
Future<void> showGamePicker(BuildContext context) {
  final wide = MediaQuery.sizeOf(context).width >= Breakpoints.medium;
  if (wide) {
    return showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.all(Space.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 720),
          child: const _GamePicker(),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, controller) => _GamePicker(controller: controller),
    ),
  );
}

class _GamePicker extends ConsumerStatefulWidget {
  const _GamePicker({this.controller});

  final ScrollController? controller;

  @override
  ConsumerState<_GamePicker> createState() => _GamePickerState();
}

class _GamePickerState extends ConsumerState<_GamePicker> {
  String _query = '';

  void _choose(GameVersionId id) {
    HapticFeedback.selectionClick();
    ref.read(settingsProvider.notifier).setGameVersion(id);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(readyCatalogProvider);
    final ctx = ref.watch(gameContextProvider);
    final recent = ref.watch(settingsProvider.select((s) => s.recentGames));
    final lang = dataLanguageOf(context, ref);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final q = normalizeSearchText(_query);
    bool matches(GameVersion v) =>
        q.isEmpty || normalizeSearchText(v.name(lang)).contains(q);

    // Newest games first, grouped by generation.
    final byGeneration = <int, List<GameVersion>>{};
    for (final v in catalog.versions.reversed) {
      if (!matches(v)) continue;
      final gen = catalog.versionGroups[v.versionGroupId]!.generation;
      byGeneration.putIfAbsent(gen, () => []).add(v);
    }
    final recentVersions = [
      for (final id in recent)
        if (!NationalDex.isNational(GameVersionId(id)))
          ?catalog.versionById(GameVersionId(id)),
    ];

    Widget header(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(Space.xl, Space.l, Space.xl, Space.s),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: textTheme.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ),
    );

    final national = catalog.national.version;
    final slivers = <Widget>[
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.xl, Space.s, Space.xl, 0),
          child: Text(l10n.gamePickerTitle, style: textTheme.headlineSmall),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, 0),
          child: SearchField(
            hintText: l10n.gamePickerSearch,
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
      ),
      if (q.isEmpty ||
          normalizeSearchText(national.name(lang)).contains(q)) ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, 0),
            child: _NationalCard(
              title: national.name(lang),
              subtitle: l10n.nationalDexSubtitle,
              selected: ctx.versionId == national.id,
              onTap: () => _choose(national.id),
            ),
          ),
        ),
        if (q.isEmpty && recentVersions.isNotEmpty) ...[
          SliverToBoxAdapter(child: header(l10n.recentGames)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.l),
              child: Wrap(
                spacing: Space.s,
                runSpacing: Space.s,
                children: [
                  for (final v in recentVersions)
                    ChoiceChip(
                      showCheckmark: false,
                      avatar: CircleAvatar(
                        radius: 6,
                        backgroundColor: generationColor(
                          catalog.versionGroups[v.versionGroupId]!.generation,
                        ),
                      ),
                      label: Text(v.name(lang)),
                      selected: v.id == ctx.versionId,
                      onSelected: (_) => _choose(v.id),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
      for (final MapEntry(key: gen, value: versions)
          in byGeneration.entries) ...[
        SliverToBoxAdapter(child: header(l10n.generationLabel(gen))),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: Space.l),
          sliver: SliverList.list(
            children: [
              for (final pair in _editions(versions))
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.s),
                  child: _GameRow(
                    children: [
                      for (final v in pair)
                        GameTile(
                          version: v,
                          name: v.name(lang),
                          hint:
                              v.baseVersionId != null ||
                                  catalog
                                      .versionGroups[v.versionGroupId]!
                                      .hasData
                              ? null
                              : l10n.noGameData,
                          generation: gen,
                          selected: v.id == ctx.versionId,
                          onTap: () => _choose(v.id),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
      if (q.isNotEmpty &&
          byGeneration.isEmpty &&
          !normalizeSearchText(national.name(lang)).contains(q))
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(Space.xl),
            child: Text(l10n.noResults(_query), textAlign: TextAlign.center),
          ),
        ),
      const SliverToBoxAdapter(child: SizedBox(height: Space.xl)),
    ];

    return Material(
      key: gamePickerKey,
      type: MaterialType.transparency,
      child: CustomScrollView(controller: widget.controller, slivers: slivers),
    );
  }
}

/// Games that came out together stay together, in the order of the source.
List<List<GameVersion>> _editions(List<GameVersion> newestFirst) {
  final groups = <VersionGroupId, List<GameVersion>>{};
  for (final v in newestFirst) {
    groups.putIfAbsent(v.versionGroupId, () => []).insert(0, v);
  }
  // Add-ons in the order of their games ("the-teal-mask-scarlet" of
  // "scarlet"), whatever their order in the source.
  final ids = [for (final v in newestFirst.reversed) v.id.value];
  int base(GameVersion v) =>
      ids.indexWhere((id) => v.id.value == id || v.id.value.endsWith('-$id'));
  for (final pair in groups.values) {
    if (pair.every((v) => v.id.value.startsWith('the-'))) {
      pair.sort((a, b) => base(a).compareTo(base(b)));
    }
  }
  return groups.values.toList();
}

/// Editions side by side; below each other when names need the room.
class _GameRow extends StatelessWidget {
  const _GameRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final needed = MediaQuery.textScalerOf(context).scale(150);
      if (constraints.maxWidth / children.length < needed) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.s,
          children: children,
        );
      }
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.s,
          children: [for (final c in children) Expanded(child: c)],
        ),
      );
    },
  );
}

/// Colour that recalls the name of an edition; games without a colour in
/// their name take the one of their generation.
Color gameColor(GameVersionId id, int generation) => switch (id.value) {
  'red' || 'red-japan' => const Color(0xFFB3302E),
  'green-japan' || 'leafgreen' => const Color(0xFF3F8A3C),
  'blue' || 'blue-japan' => const Color(0xFF2F5DB0),
  'yellow' || 'lets-go-pikachu' => const Color(0xFFE0B820),
  'lets-go-eevee' => const Color(0xFF9A6334),
  'gold' || 'heartgold' => const Color(0xFFC79A2B),
  'silver' || 'soulsilver' => const Color(0xFF8E99A6),
  'crystal' => const Color(0xFF5DAFC4),
  'ruby' || 'omega-ruby' => const Color(0xFFA32638),
  'sapphire' || 'alpha-sapphire' => const Color(0xFF26509C),
  'emerald' => const Color(0xFF1F8A5B),
  'firered' => const Color(0xFFCB4A25),
  'colosseum' => const Color(0xFF7D6A4A),
  'xd' => const Color(0xFF5B4A7C),
  'diamond' || 'brilliant-diamond' => const Color(0xFF5B94C4),
  'pearl' || 'shining-pearl' => const Color(0xFFC98AA4),
  'platinum' => const Color(0xFF7C8088),
  'black' || 'black-2' => const Color(0xFF34373D),
  'white' || 'white-2' => const Color(0xFFD9DBE0),
  'x' => const Color(0xFF31639C),
  'y' => const Color(0xFFB03A48),
  'sun' || 'ultra-sun' => const Color(0xFFD9822B),
  'moon' || 'ultra-moon' => const Color(0xFF5A4C9C),
  'sword' ||
  'the-isle-of-armor-sword' ||
  'the-crown-tundra-sword' => const Color(0xFF2E93B8),
  'shield' ||
  'the-isle-of-armor-shield' ||
  'the-crown-tundra-shield' => const Color(0xFFB0305C),
  'legends-arceus' => const Color(0xFF6E8C9C),
  'scarlet' ||
  'the-teal-mask-scarlet' ||
  'the-indigo-disk-scarlet' => const Color(0xFFC2371F),
  'violet' ||
  'the-teal-mask-violet' ||
  'the-indigo-disk-violet' => const Color(0xFF6B3FA0),
  'legends-za' || 'mega-dimension' => const Color(0xFF3E7D55),
  _ => generationColor(generation),
};

/// A game in the picker, in the colour of its edition.
class GameTile extends StatelessWidget {
  const GameTile({
    super.key,
    required this.version,
    required this.name,
    required this.generation,
    required this.selected,
    required this.onTap,
    this.hint,
  });

  final GameVersion version;
  final String name;
  final String? hint;
  final int generation;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final color = gameColor(version.id, generation);
    final on = onTypeColor(color);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.l),
          side: selected
              ? BorderSide(color: scheme.onSurface, width: 3)
              : BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(
              horizontal: Space.l,
              vertical: Space.s,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: textTheme.titleSmall?.copyWith(
                          color: on,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (hint != null)
                        Text(
                          hint!,
                          style: textTheme.bodySmall?.copyWith(color: on),
                        ),
                    ],
                  ),
                ),
                if (selected) Icon(Icons.check_circle, color: on),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The International Pokédex as the prominent first choice.
class _NationalCard extends StatelessWidget {
  const _NationalCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      selected: selected,
      button: true,
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.medium),
        curve: Motion.standard,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.l),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: selected
                ? [DexColors.red, DexColors.redDark]
                : [
                    Color.lerp(
                      scheme.surfaceContainerHigh,
                      DexColors.red,
                      0.2,
                    )!,
                    scheme.surfaceContainerHigh,
                  ],
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(Radii.l),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(Space.l),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected
                          ? Colors.white.withValues(alpha: 0.18)
                          : scheme.primaryContainer,
                    ),
                    child: Icon(
                      Icons.public,
                      color: selected
                          ? Colors.white
                          : scheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: Space.l),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: textTheme.titleMedium?.copyWith(
                            color: selected ? Colors.white : scheme.onSurface,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: textTheme.bodySmall?.copyWith(
                            color: selected
                                ? Colors.white
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    const Icon(Icons.check_circle, color: Colors.white),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
