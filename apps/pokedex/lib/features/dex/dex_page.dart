import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../../app/motion.dart';
import '../../app/overlay.dart' show overlayUiLocale;
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/settings.dart';
import '../../app/theme.dart';
import '../../brand/brand_mark.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/collection_toggles.dart';
import '../../widgets/dex_decor.dart';
import '../../widgets/form_artwork.dart';
import '../../widgets/game_context_selector.dart';
import '../../widgets/motion.dart';
import '../../widgets/search_field.dart';
import '../../widgets/type_badge.dart';
import 'filter_sheet.dart';
import 'item_page.dart';
import 'pokemon_detail_page.dart';

class DexQuery extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value;
}

/// Search text of the Dex list; kept across selection and navigation.
final dexQueryProvider = NotifierProvider<DexQuery, String>(DexQuery.new);

/// Moves, abilities and items for the search query (full-text index in the
/// catalog).
final entityResultsProvider = Provider<List<EntityHit>>((ref) {
  final query = ref.watch(dexQueryProvider).trim();
  if (query.isEmpty) return const [];
  return ref.watch(catalogDetailsProvider).searchEntities(query, limit: 30);
});

/// Result list in the current game context, filtered by the search.
final dexResultsProvider = Provider<List<PokemonListItem>>((ref) {
  final ctx = ref.watch(gameContextProvider);
  final filter = ref.watch(dexFilterProvider);
  final items = applyDexFilter(
    ref
        .watch(queriesProvider)
        .list(ctx, pokedex: ref.watch(selectedPokedexProvider)),
    filter,
    collection:
        filter.collection == CollectionFilter.all && !filter.favoritesOnly
        ? const {}
        : ref.watch(collectionProvider).value ?? const {},
    scope: collectionScopeOf(ctx),
  );
  final query = ref.watch(dexQueryProvider).trim();
  if (query.isEmpty) {
    final (sort, descending) = ref.watch(dexSortProvider);
    if (sort == DexSort.number && !descending) return items;
    final catalog = ref.watch(readyCatalogProvider);
    final lang = ref.watch(
      settingsProvider.select(
        (s) =>
            s.dataLanguage ??
            overlayUiLocale(
              s.uiLanguage,
              WidgetsBinding.instance.platformDispatcher.locales,
            ).languageCode,
      ),
    );
    return sortDex(
      items,
      sort,
      descending: descending,
      nameOf: (i) => catalog.displayName(i.form)(lang),
      unifiedSpecial: ctx.ruleset.unifiedSpecial,
    );
  }
  // In a regional Pokédex a number means the number shown in the list.
  final number = int.tryParse(query.replaceFirst(RegExp(r'^#'), '').trim());
  if (number != null && ref.watch(selectedPokedexProvider) != null) {
    return [
      for (final i in items)
        if (i.regionalNumber == number) i,
    ];
  }
  final byId = {for (final i in items) i.form.id: i};
  return [
    for (final hit in ref.watch(searchIndexProvider).search(query))
      ?byId[hit.form],
  ];
});

class DexPage extends ConsumerStatefulWidget {
  const DexPage({super.key, this.selected});

  final FormId? selected;

  @override
  ConsumerState<DexPage> createState() => _DexPageState();
}

class _DexPageState extends ConsumerState<DexPage> {
  late final _controller = TextEditingController(
    text: ref.read(dexQueryProvider),
  );
  final _searchFocus = FocusNode(debugLabel: 'dex-search');

  @override
  void dispose() {
    _controller.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// "/" jumps to the search, unless a text field has focus: there the key
  /// is passed on so that "/" can be typed.
  KeyEventResult _focusSearchOnSlash(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.slash) {
      return KeyEventResult.ignored;
    }
    final typing = FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<EditableText>();
    if (typing != null) return KeyEventResult.ignored;
    _searchFocus.requestFocus();
    return KeyEventResult.handled;
  }

  void _setQuery(String value) {
    ref.read(dexQueryProvider.notifier).set(value);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.expanded;
    final browser = _DexBrowser(
      controller: _controller,
      focusNode: _searchFocus,
      onQuery: _setQuery,
      selected: wide ? widget.selected : null,
      wide: wide,
      onOpen: (id) => openPokemon(context, id, wide: wide),
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            _searchFocus.requestFocus,
        const SingleActivator(LogicalKeyboardKey.keyF, meta: true):
            _searchFocus.requestFocus,
      },
      child: Focus(
        autofocus: wide,
        onKeyEvent: _focusSearchOnSlash,
        child: Scaffold(
          body: wide
              ? Row(
                  children: [
                    SizedBox(width: 400, child: browser),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: FadeThroughSwitcher(
                        child: widget.selected == null
                            ? _EmptyDetail(
                                key: const ValueKey('empty'),
                                text: l10n.detailEmpty,
                              )
                            : PokemonDetailView(
                                key: ValueKey(widget.selected),
                                formId: widget.selected!,
                              ),
                      ),
                    ),
                  ],
                )
              : browser,
        ),
      ),
    );
  }
}

class _EmptyDetail extends StatelessWidget {
  const _EmptyDetail({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Opacity(opacity: 0.9, child: BrandMark(size: 96)),
        const SizedBox(height: Space.l),
        Text(
          text,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
}

/// Search, context and results as one scrolling surface.
class _DexBrowser extends ConsumerWidget {
  const _DexBrowser({
    required this.controller,
    required this.focusNode,
    required this.onQuery,
    required this.selected,
    required this.wide,
    required this.onOpen,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onQuery;
  final FormId? selected;
  final bool wide;
  final ValueChanged<FormId> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.medium;
    final items = ref.watch(dexResultsProvider);
    final entities = ref.watch(entityResultsProvider);
    final query = ref.watch(dexQueryProvider);
    final ctx = ref.watch(gameContextProvider);
    final filter = ref.watch(dexFilterProvider);
    final layout = wide
        ? DexLayout.list
        : ref.watch(settingsProvider.select((s) => s.dexLayout));
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final layoutToggle = wide
        ? null
        : IconButton(
            tooltip: layout == DexLayout.list
                ? l10n.layoutGrid
                : l10n.layoutList,
            onPressed: () => ref
                .read(settingsProvider.notifier)
                .setDexLayout(
                  layout == DexLayout.list ? DexLayout.grid : DexLayout.list,
                ),
            icon: AnimatedSwitcher(
              duration: Motion.of(context, Motion.short),
              transitionBuilder: (child, animation) => RotationTransition(
                turns: Tween(begin: -0.25, end: 0.0).animate(animation),
                child: FadeTransition(opacity: animation, child: child),
              ),
              child: Icon(
                layout == DexLayout.list
                    ? Icons.grid_view_rounded
                    : Icons.view_agenda_outlined,
                key: ValueKey(layout),
              ),
            ),
          );

    final results = _results(context, ref, items, entities, query, layout);

    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverAppBar(
          pinned: !phone,
          floating: phone,
          snap: phone,
          titleSpacing: Space.l,
          toolbarHeight: 64,
          title: phone ? const BrandLogo(size: 24) : Text(l10n.navDex),
          actions: [
            IconButton(
              tooltip: l10n.toolsTitle,
              onPressed: () => context.push('/dex/reference'),
              icon: const Icon(Icons.menu_book_outlined),
            ),
            ?layoutToggle,
            const SizedBox(width: Space.s),
          ],
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.s),
            child: Row(
              children: [
                const Flexible(child: GameContextSelector()),
                const SizedBox(width: Space.m),
                // Large text on a narrow phone must leave room for the game.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.4,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AnimatedSwitcher(
                      duration: Motion.of(context, Motion.short),
                      child: Text(
                        l10n.pokemonCount(items.length),
                        key: ValueKey(items.length),
                        style: textTheme.labelLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverPersistentHeader(
          pinned: true,
          delegate: _SearchHeader(
            // Grows with the system text size so the field is never clipped.
            extent:
                Space.s +
                math.max(
                  56,
                  36 + MediaQuery.textScalerOf(context).scale(16) * 1.5,
                ),
            child: Container(
              color: scheme.surface,
              alignment: Alignment.center,
              padding: const EdgeInsets.fromLTRB(
                Space.l,
                Space.xs,
                Space.l,
                Space.xs,
              ),
              child: SearchField(
                controller: controller,
                focusNode: focusNode,
                hintText: l10n.searchHint,
                trailing: controller.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).deleteButtonTooltip,
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          controller.clear();
                          onQuery('');
                        },
                      ),
                onChanged: onQuery,
              ),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: PokedexSelector()),
        const SliverToBoxAdapter(child: FilterBar()),
        // A new context, filter or layout replays the staggered entrance.
        SliverEntranceScope(
          key: ValueKey((
            ctx.versionId,
            ref.watch(selectedPokedexProvider)?.id,
            filter,
            layout,
            ref.watch(dexSortProvider),
          )),
          sliver: results,
        ),
        const SliverToBoxAdapter(child: SizedBox(height: Space.xxl)),
      ],
    );
  }

  Widget _results(
    BuildContext context,
    WidgetRef ref,
    List<PokemonListItem> items,
    List<EntityHit> entities,
    String query,
    DexLayout layout,
  ) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(readyCatalogProvider);
    final lang = dataLanguageOf(context, ref);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (items.isEmpty && entities.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Padding(
          padding: const EdgeInsets.all(Space.xl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.search_off, size: 48, color: scheme.onSurfaceVariant),
              const SizedBox(height: Space.m),
              Text(
                l10n.noResults(query),
                textAlign: TextAlign.center,
                style: textTheme.titleMedium,
              ),
            ],
          ),
        ),
      );
    }
    Widget header(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(Space.xl, Space.l, Space.l, Space.xs),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: textTheme.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ),
    );
    final moves = entities.where((e) => e.kind == EntityKind.move).toList();
    final abilities = entities
        .where((e) => e.kind == EntityKind.ability)
        .toList();
    final foundItems = entities
        .where((e) => e.kind == EntityKind.item)
        .toList();
    final showHeaders = entities.isNotEmpty;

    final pokemon = layout == DexLayout.grid
        ? SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: Space.l),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 190,
                mainAxisSpacing: Space.m,
                crossAxisSpacing: Space.m,
                childAspectRatio: 0.78,
              ),
              itemCount: items.length,
              // Keyed by form: row state (e.g. the caught pop) stays with
              // its Pokémon when the list changes.
              itemBuilder: (context, i) => Entrance(
                key: ValueKey(items[i].form.id),
                index: i,
                child: PokemonCard(item: items[i], hero: !wide, onOpen: onOpen),
              ),
            ),
          )
        : SliverList.builder(
            itemCount: items.length,
            itemBuilder: (context, i) => Entrance(
              key: ValueKey(items[i].form.id),
              index: i,
              child: PokemonRow(
                item: items[i],
                selected: items[i].form.id == selected,
                hero: !wide,
                onOpen: onOpen,
              ),
            ),
          );

    Widget entityTile(IconData icon, String title, VoidCallback onTap) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s),
          child: ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(Radii.s),
              ),
              child: Icon(icon, color: scheme.onSecondaryContainer, size: 20),
            ),
            title: Text(title),
            trailing: const Icon(Icons.chevron_right),
            onTap: onTap,
          ),
        );

    return SliverMainAxisGroup(
      slivers: [
        if (showHeaders && items.isNotEmpty)
          SliverToBoxAdapter(child: header(l10n.searchPokemon)),
        pokemon,
        if (moves.isNotEmpty) ...[
          SliverToBoxAdapter(child: header(l10n.searchMoves)),
          SliverList.list(
            children: [
              for (final m in moves)
                entityTile(
                  Icons.flash_on_outlined,
                  catalog.moves[MoveId(m.id)]?.name(lang) ?? m.id,
                  () => openMove(context, MoveId(m.id)),
                ),
            ],
          ),
        ],
        if (abilities.isNotEmpty) ...[
          SliverToBoxAdapter(child: header(l10n.searchAbilities)),
          SliverList.list(
            children: [
              for (final a in abilities)
                entityTile(
                  Icons.bolt,
                  catalog.abilities[AbilityId(a.id)]?.name(lang) ?? a.id,
                  () => openAbility(context, AbilityId(a.id)),
                ),
            ],
          ),
        ],
        if (foundItems.isNotEmpty) ...[
          SliverToBoxAdapter(child: header(l10n.lexiconItems)),
          SliverList.list(
            children: [
              for (final i in foundItems)
                entityTile(
                  itemIcon(catalog.items[ItemId(i.id)]?.pocket),
                  catalog.itemNames[ItemId(i.id)]?.call(lang) ?? i.id,
                  () => openItem(context, ItemId(i.id)),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Chooses between the regional Pokédexes of the selected game and every
/// Pokémon of the game (ADR 0017). Hidden where a game has none.
class PokedexSelector extends ConsumerWidget {
  const PokedexSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dexes = ref.watch(regionalPokedexesProvider);
    if (dexes.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final lang = dataLanguageOf(context, ref);
    final selected = ref.watch(selectedPokedexProvider);
    final ctx = ref.watch(gameContextProvider);
    void choose(PokedexId? id) =>
        ref.read(settingsProvider.notifier).setDexScope(ctx.versionId, id);
    return Semantics(
      container: true,
      label: l10n.pokedexSelectorLabel,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(Space.l, Space.xs, Space.l, 0),
        child: Row(
          children: [
            for (final dex in dexes) ...[
              ChoiceChip(
                label: Text(dex.name(lang)),
                tooltip: l10n.pokedexSize(dex.size),
                selected: selected?.id == dex.id,
                onSelected: (_) => choose(dex.id),
              ),
              const SizedBox(width: Space.s),
            ],
            ChoiceChip(
              avatar: const Icon(Icons.public, size: 18),
              label: Text(l10n.pokedexAllInGame),
              tooltip: l10n.pokedexAllInGameHint,
              selected: selected == null,
              onSelected: (_) => choose(null),
            ),
          ],
        ),
      ),
    );
  }
}

/// Starts a staggered entrance for the items of a sliver.
class SliverEntranceScope extends StatelessWidget {
  const SliverEntranceScope({super.key, required this.sliver});

  final Widget sliver;

  @override
  Widget build(BuildContext context) => EntranceScope(child: sliver);
}

class _SearchHeader extends SliverPersistentHeaderDelegate {
  const _SearchHeader({required this.extent, required this.child});

  final double extent;

  final Widget child;

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) =>
      SizedBox(height: extent, child: child);

  @override
  bool shouldRebuild(_SearchHeader old) =>
      old.child != child || old.extent != extent;
}

/// Colour of a list card: the Pokémon's, a little calmer in dark mode.
Color _cardColor(BuildContext context, Color tint) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return dark
      ? Color.lerp(tint, Colors.black, 0.14)!
      : Color.lerp(tint, Colors.white, 0.22)!;
}

/// A Pokémon in the list: a card in its colour with number, name, types,
/// collection marks and the artwork on a darker panel.
class PokemonRow extends ConsumerWidget {
  const PokemonRow({
    super.key,
    required this.item,
    required this.selected,
    required this.hero,
    required this.onOpen,
  });

  final PokemonListItem item;
  final bool selected;
  final bool hero;
  final ValueChanged<FormId> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(readyCatalogProvider);
    final lang = dataLanguageOf(context, ref);
    final name = catalog.displayName(item.form)(lang);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final tint = pokemonTint(ref, item.form.id, item.profile.types, scheme);
    final color = _cardColor(context, tint);
    final on = onTypeColor(color);
    final types = item.profile.types;
    const panel = 104.0;
    Widget art = FormArtwork(item.form.id, size: 92);
    if (hero) art = Hero(tag: pokemonHeroTag(item.form.id), child: art);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.m,
        vertical: Space.xs,
      ),
      child: PressScale(
        child: Material(
          color: color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.l),
            side: selected
                ? BorderSide(color: scheme.onSurface, width: 3)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onOpen(item.form.id),
            onLongPress: () => FavoriteMark.toggle(ref, item.form.id),
            child: Stack(
              children: [
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: panel,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color.lerp(color, Colors.black, 0.34),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.elliptical(panel * 0.8, 72),
                          bottomLeft: Radius.circular(Radii.l),
                        ),
                      ),
                      child: Center(child: art),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.l,
                    Space.xs,
                    panel + Space.s,
                    Space.m,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              selected: selected,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Shrinks when large text leaves too little room.
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Row(
                                      children: [
                                        Text(
                                          DexNumber.format(
                                            item.displayNumber,
                                            regional:
                                                item.regionalNumber != null,
                                          ),
                                          style: textTheme.labelMedium
                                              ?.copyWith(
                                                color: on,
                                                height: 1.1,
                                                fontFeatures: tabularFigures,
                                              ),
                                        ),
                                        FavoriteMark(
                                          form: item.form.id,
                                          color: on,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleMedium?.copyWith(
                                      color: on,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          CaughtButton(form: item.form.id, color: on),
                        ],
                      ),
                      if (types.isNotEmpty)
                        TypeBadges(
                          types,
                          dense: true,
                          expand: true,
                          onColor: on,
                        ),
                      if (types.isEmpty || item.profile.availability.isGap)
                        Padding(
                          padding: const EdgeInsets.only(top: Space.xs),
                          child: Row(
                            children: [
                              Icon(Icons.help_outline, size: 14, color: on),
                              const SizedBox(width: Space.xs),
                              Expanded(
                                child: Text(
                                  l10n.dataGap,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: on,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A Pokémon as a card in the grid: artwork on its own colour.
class PokemonCard extends ConsumerWidget {
  const PokemonCard({
    super.key,
    required this.item,
    required this.hero,
    required this.onOpen,
  });

  final PokemonListItem item;
  final bool hero;
  final ValueChanged<FormId> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(readyCatalogProvider);
    final lang = dataLanguageOf(context, ref);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tint = pokemonTint(ref, item.form.id, item.profile.types, scheme);
    final color = _cardColor(context, tint);
    final on = onTypeColor(color);
    final name = catalog.displayName(item.form)(lang);
    Widget art = FormArtwork(item.form.id, size: 112);
    if (hero) art = Hero(tag: pokemonHeroTag(item.form.id), child: art);
    return PressScale(
      child: Semantics(
        button: true,
        label: name,
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(Radii.l),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onOpen(item.form.id),
            onLongPress: () => FavoriteMark.toggle(ref, item.form.id),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: Space.m),
                  child: Row(
                    children: [
                      Expanded(
                        // Shrinks when large text leaves too little room.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            children: [
                              Text(
                                DexNumber.format(
                                  item.displayNumber,
                                  regional: item.regionalNumber != null,
                                ),
                                style: textTheme.labelLarge?.copyWith(
                                  color: on,
                                  fontFeatures: tabularFigures,
                                ),
                              ),
                              FavoriteMark(form: item.form.id, color: on),
                            ],
                          ),
                        ),
                      ),
                      CaughtButton(form: item.form.id, color: on),
                    ],
                  ),
                ),
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: Space.s),
                    decoration: BoxDecoration(
                      color: Color.lerp(color, Colors.black, 0.34),
                      borderRadius: BorderRadius.circular(Radii.m),
                    ),
                    alignment: Alignment.center,
                    child: art,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.m,
                    Space.s,
                    Space.m,
                    Space.m,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          color: on,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: Space.xs),
                      TypeBadges(
                        item.profile.types,
                        dense: true,
                        expand: true,
                        onColor: on,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
