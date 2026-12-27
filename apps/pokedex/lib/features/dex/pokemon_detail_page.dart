import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../../app/motion.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/availability_notice.dart';
import '../../widgets/collection_toggles.dart';
import '../../widgets/dex_decor.dart';
import '../../widgets/form_artwork.dart';
import '../../widgets/form_sprite.dart';
import '../../widgets/game_context_selector.dart';
import '../../widgets/motion.dart';
import '../../widgets/stat_bars.dart';
import '../../widgets/type_badge.dart';
import '../reference/compare_page.dart';
import 'acquisition_section.dart';
import 'detail_sections.dart';
import 'dex_entry_section.dart';
import 'dex_page.dart';
import 'gallery_section.dart';
import 'item_page.dart';
import 'learnset_section.dart';
import 'pokemon_speech.dart';
import 'profile_section.dart';
import 'team_tab.dart';

/// Standalone detail page for narrow windows. Swipe sideways to browse the
/// current Dex results.
class PokemonDetailPage extends ConsumerStatefulWidget {
  const PokemonDetailPage({super.key, required this.formId});

  final FormId formId;

  @override
  ConsumerState<PokemonDetailPage> createState() => _PokemonDetailPageState();
}

class _PokemonDetailPageState extends ConsumerState<PokemonDetailPage> {
  /// The results at the time the page opened: browsing stays stable even
  /// if the list changes in the background.
  late final List<FormId> _ids = () {
    final ids = [for (final i in ref.read(dexResultsProvider)) i.form.id];
    return ids.contains(widget.formId) ? ids : [widget.formId];
  }();
  late int _index = _ids.indexOf(widget.formId);
  late final _pages = PageController(initialPage: _index);

  /// Pages scrolled past their header. Each keeps its scroll position, so
  /// after swiping back the app bar must still match it.
  final _scrolledPages = <int>{};
  bool get _scrolled => _scrolledPages.contains(_index);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Links to a Pokémon of the swipe list move the pager there: the route
  /// still names the form the page was opened with, so navigating to it
  /// would do nothing after a swipe.
  bool _show(FormId id) {
    final i = _ids.indexOf(id);
    if (i < 0) return false;
    if (i != _index) {
      // Only neighbours slide; anything further jumps (no burst of page
      // changes and haptics on the way).
      if (Motion.reduced(context) || (i - _index).abs() > 1) {
        _pages.jumpToPage(i);
      } else {
        _pages.animateToPage(i, duration: Motion.long, curve: Motion.standard);
      }
    }
    return true;
  }

  bool _onScroll(int page, ScrollMetrics metrics) {
    if (metrics.axis != Axis.vertical) return false;
    final scrolled = metrics.pixels > 220;
    if (scrolled != _scrolledPages.contains(page)) {
      setState(
        () => scrolled ? _scrolledPages.add(page) : _scrolledPages.remove(page),
      );
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(readyCatalogProvider);
    final lang = dataLanguageOf(context, ref);
    final form = catalog.forms[_ids[_index]];
    final next = _index + 1 < _ids.length
        ? catalog.forms[_ids[_index + 1]]
        : null;
    return TintedTheme(
      tint: _tintOf(ref, _ids[_index], Theme.of(context).colorScheme),
      child: Builder(
        builder: (context) {
          final scheme = Theme.of(context).colorScheme;
          final textTheme = Theme.of(context).textTheme;
          return Scaffold(
            extendBodyBehindAppBar: true,
            appBar: AppBar(
              backgroundColor: _scrolled
                  ? scheme.primaryContainer
                  : Colors.transparent,
              title: AnimatedOpacity(
                opacity: _scrolled ? 1 : 0,
                duration: Motion.of(context, Motion.short),
                child: form == null
                    ? null
                    : Row(
                        children: [
                          FormArtwork(form.id, size: 40),
                          const SizedBox(width: Space.s),
                          Flexible(
                            child: Text(
                              catalog.displayName(form)(lang),
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleLarge?.copyWith(
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
              actions: [
                Flexible(child: GameContextSelector(compact: _scrolled)),
                const SizedBox(width: Space.s),
              ],
            ),
            floatingActionButton: next == null
                ? null
                : _NextPill(
                    form: next,
                    compact: _scrolled,
                    onTap: () => _show(next.id),
                  ),
            body: DetailPager(
              show: _show,
              child: PageView.builder(
                controller: _pages,
                itemCount: _ids.length,
                onPageChanged: (i) {
                  HapticFeedback.selectionClick();
                  setState(() => _index = i);
                },
                // Restoring a position sends no scroll notification, only
                // new metrics.
                itemBuilder: (context, i) =>
                    NotificationListener<ScrollMetricsNotification>(
                      onNotification: (n) => _onScroll(i, n.metrics),
                      child: NotificationListener<ScrollNotification>(
                        onNotification: (n) => _onScroll(i, n.metrics),
                        child: PokemonDetailView(
                          formId: _ids[i],
                          standalone: true,
                        ),
                      ),
                    ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Colour of a form in the selected game.
Color _tintOf(WidgetRef ref, FormId id, ColorScheme scheme) {
  final catalog = ref.watch(readyCatalogProvider);
  final form = catalog.forms[id];
  if (form == null) return scheme.primary;
  final group = ref.watch(gameContextProvider).versionGroupId;
  return pokemonTint(ref, id, catalog.profileOf(form, group).types, scheme);
}

/// Shortcut to the next Pokémon, in its own colour.
class _NextPill extends ConsumerWidget {
  const _NextPill({
    required this.form,
    required this.compact,
    required this.onTap,
  });

  final PokemonForm form;

  /// Only the picture, so it covers little while reading.
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(readyCatalogProvider);
    final name = catalog.displayName(form)(dataLanguageOf(context, ref));
    final number = catalog.species[form.speciesId]!.nationalNumber;
    return TintedTheme(
      tint: _tintOf(ref, form.id, Theme.of(context).colorScheme),
      child: Builder(
        builder: (context) {
          final scheme = Theme.of(context).colorScheme;
          final textTheme = Theme.of(context).textTheme;
          return Semantics(
            button: true,
            label: l10n.nextPokemonNamed(name),
            onTap: onTap,
            excludeSemantics: true,
            child: Material(
              color: scheme.primaryContainer,
              elevation: 4,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: AnimatedSize(
                  duration: Motion.of(context, Motion.short),
                  curve: Motion.standard,
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.all(Space.xs + 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: scheme.onPrimaryContainer.withValues(
                              alpha: 0.14,
                            ),
                          ),
                          child: FormArtwork(form.id, size: 48),
                        ),
                        if (!compact) ...[
                          const SizedBox(width: Space.s),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 96),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  DexNumber.format(number),
                                  style: textTheme.labelSmall?.copyWith(
                                    color: scheme.onPrimaryContainer,
                                    fontFeatures: tabularFigures,
                                  ),
                                ),
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelLarge?.copyWith(
                                    color: scheme.onPrimaryContainer,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        Icon(
                          Icons.chevron_right,
                          color: scheme.onPrimaryContainer,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

enum DetailTab { info, moves, gallery, teams }

class DetailTabController extends Notifier<DetailTab> {
  @override
  DetailTab build() => DetailTab.info;

  void show(DetailTab tab) => state = tab;
}

/// Open tab of the detail view; kept when moving on to another Pokémon.
final detailTabProvider = NotifierProvider<DetailTabController, DetailTab>(
  DetailTabController.new,
);

/// Detail content in the colour of the Pokémon, exclusively with data of
/// the selected game context.
class PokemonDetailView extends ConsumerWidget {
  const PokemonDetailView({
    super.key,
    required this.formId,
    this.standalone = false,
  });

  final FormId formId;

  /// On its own page (under a transparent app bar) instead of next to the
  /// list.
  final bool standalone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ctx = ref.watch(gameContextProvider);
    final catalog = ref.watch(readyCatalogProvider);
    if (!catalog.forms.containsKey(formId)) {
      return Center(child: Text(l10n.noResults(formId.value)));
    }
    final d = ref.watch(queriesProvider).detail(formId, ctx);
    return TintedTheme(
      tint: _tintOf(ref, formId, Theme.of(context).colorScheme),
      child: Builder(builder: (context) => _build(context, ref, d)),
    );
  }

  Widget _build(BuildContext context, WidgetRef ref, PokemonDetail d) {
    final catalog = ref.watch(readyCatalogProvider);
    final lang = dataLanguageOf(context, ref);
    final scheme = Theme.of(context).colorScheme;
    final tab = ref.watch(detailTabProvider);
    final sections = switch (tab) {
      DetailTab.info => _info(context, ref, d),
      DetailTab.moves => [LearnsetSection(form: d.form.id)],
      DetailTab.gallery => [
        DetailSection(
          child: GallerySection(
            form: d.form.id,
            name: catalog.displayName(d.form)(lang),
          ),
        ),
      ],
      DetailTab.teams => [TeamsOfPokemon(form: d.form.id)],
    };
    final top = standalone
        // The Scaffold already counts the app bar.
        ? MediaQuery.paddingOf(context).top
        : 0.0;

    // Switching the game keeps the scroll position; values glide instead.
    return EntranceScope(
      key: ValueKey((formId, tab)),
      child: Material(
        color: scheme.surface,
        child: CustomScrollView(
          // Each tab has its own position: that of a long tab would open
          // another one in the middle or at its end.
          key: PageStorageKey('detail-${formId.value}-${tab.name}'),
          slivers: [
            // Keeps the pinned tabs below the transparent app bar.
            if (standalone)
              SliverPersistentHeader(
                pinned: true,
                delegate: _PinnedHeader(
                  extent: top,
                  child: const SizedBox.shrink(),
                ),
              ),
            SliverToBoxAdapter(
              child: PokemonHeader(detail: d, standalone: standalone, top: top),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _PinnedHeader(
                extent: math.max(
                  48,
                  MediaQuery.textScalerOf(context).scale(20) + 28,
                ),
                child: const _DetailTabs(),
              ),
            ),
            SliverLayoutBuilder(
              builder: (context, constraints) {
                final side = math.max(
                  Space.m,
                  (constraints.crossAxisExtent - 760) / 2,
                );
                return SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    side,
                    0,
                    side,
                    // Room for the shortcut to the next Pokémon.
                    Space.xxxl + (standalone ? 56 : 0),
                  ),
                  sliver: SliverList.list(children: sections),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _info(BuildContext context, WidgetRef ref, PokemonDetail d) {
    final l10n = AppLocalizations.of(context);
    final ctx = d.context;
    final catalog = ref.watch(readyCatalogProvider);
    final lang = dataLanguageOf(context, ref);
    final name = catalog.displayName(d.form).resolve(lang);
    final gameName = ctx.version.name(lang);
    final profile = d.profile;
    final details = ref.watch(catalogDetailsProvider);
    final entries = details.dexEntries(d.species.id);
    final entry = dexEntryFor(entries, ctx.version, lang);
    final triggers = details.formTriggers(d.form.id);
    final national = NationalDex.isNational(ctx.versionId);
    final confirmed =
        profile.availability == DataAvailability.confirmedAvailable;
    final heldItems =
        ctx.ruleset.hasHeldItems &&
        confirmed &&
        // The International Pokédex only lists what is recorded.
        (!national || details.newestHeldItemVersion(d.form.id) != null);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    var i = 0;
    return [
      if (!confirmed)
        Padding(
          padding: const EdgeInsets.only(top: Space.m),
          child: AvailabilityNotice(
            availability: profile.availability,
            pokemonName: name.text,
            gameName: gameName,
          ),
        ),
      DetailSection(
        index: i++,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (profile.types.isNotEmpty) ...[
              Semantics(
                label: l10n.sectionTypes,
                child: FadeThroughSwitcher(
                  alignment: Alignment.center,
                  child: TypeBadges(
                    profile.types,
                    key: ValueKey(profile.types),
                    expand: true,
                  ),
                ),
              ),
              const SizedBox(height: Space.l),
            ],
            if (entry != null) ...[
              Semantics(
                header: true,
                child: Text(
                  l10n.sectionDexEntry,
                  style: textTheme.titleSmall?.copyWith(color: scheme.primary),
                ),
              ),
              const SizedBox(height: Space.s),
              DexEntrySection(
                entries: entries,
                entry: entry,
                form: d.form,
                formEntry: dexEntryFor(
                  details.formDexEntries(d.form.id),
                  ctx.version,
                  lang,
                ),
              ),
              const SizedBox(height: Space.l),
            ],
            SizeFacts(detail: d),
          ],
        ),
      ),
      if (confirmed)
        DetailSection(
          index: i++,
          title: l10n.sectionAbilities,
          icon: Icons.bolt,
          child: !d.abilitiesApplicable
              ? Text(l10n.abilitiesNotApplicable)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (j, a) in d.abilities.indexed)
                      Padding(
                        padding: EdgeInsets.only(top: j == 0 ? 0 : Space.s),
                        child: _AbilityPill(
                          name: a.ability.name(lang),
                          hint: a.hidden ? l10n.abilityHidden : null,
                          onTap: () => openAbility(context, a.ability.id),
                        ),
                      ),
                  ],
                ),
        ),
      if (profile.baseStats != null)
        DetailSection(
          index: i++,
          title: l10n.sectionStats,
          icon: Icons.bar_chart_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StatPanel(stats: profile.baseStats!, ruleset: ctx.ruleset),
              const SizedBox(height: Space.m),
              FilledButton.tonalIcon(
                onPressed: () => startComparison(context, ref, d.form.id),
                icon: const Icon(Icons.compare_arrows_rounded),
                label: Text(l10n.compareWith),
              ),
            ],
          ),
        ),
      DetailSection(
        index: i++,
        title: l10n.sectionEvolution,
        icon: Icons.auto_graph_rounded,
        child: d.evolutions.isEmpty
            ? Text(l10n.noEvolution)
            : EvolutionChain(evolutions: d.evolutions, current: d.form.id),
      ),
      if (triggers.isNotEmpty)
        DetailSection(
          index: i++,
          title: l10n.sectionFormTrigger,
          icon: Icons.auto_awesome_outlined,
          child: FormTriggerSection(triggers: triggers),
        ),
      if (d.otherForms.isNotEmpty)
        DetailSection(
          index: i++,
          title: l10n.sectionForms,
          icon: Icons.style_outlined,
          child: OtherForms(forms: d.otherForms, current: d.form.id),
        ),
      if (profile.types.isNotEmpty)
        DetailSection(
          index: i++,
          title: l10n.sectionMatchups,
          subtitle: l10n.matchupHint,
          icon: Icons.shield_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TypeMatchups(types: profile.types, era: ctx.ruleset.typeChartEra),
              FilledButton.tonalIcon(
                onPressed: () => context.push(
                  '/dex/reference/types?types='
                  '${profile.types.map((t) => t.key).join(',')}',
                ),
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text(l10n.matchupOpenTool),
              ),
            ],
          ),
        ),
      if (national)
        DetailSection(
          index: i++,
          title: l10n.sectionTraining,
          icon: Icons.fitness_center_rounded,
          child: TrainingFacts(detail: d),
        ),
      if (BreedingFacts.hasFacts(d))
        DetailSection(
          index: i++,
          title: l10n.sectionBreeding,
          icon: Icons.egg_outlined,
          child: BreedingFacts(detail: d),
        ),
      if (heldItems)
        DetailSection(
          index: i++,
          title: l10n.sectionHeldItems,
          subtitle: l10n.heldItemsHint,
          icon: Icons.backpack_outlined,
          child: HeldItemsSection(form: d.form.id),
        ),
      if (profile.availability != DataAvailability.confirmedUnavailable)
        DetailSection(
          index: i++,
          title: l10n.sectionAcquisition,
          icon: Icons.place_outlined,
          child: AcquisitionSection(form: d.form.id),
        ),
    ];
  }
}

/// A header that stays visible with a fixed height.
class _PinnedHeader extends SliverPersistentHeaderDelegate {
  const _PinnedHeader({required this.extent, required this.child});

  final double extent;
  final Widget child;

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: extent,
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.short),
        color: (overlaps || shrink > 0) && child is _DetailTabs
            ? scheme.primaryContainer
            : scheme.surface.withValues(alpha: 0),
        child: child,
      ),
    );
  }

  @override
  bool shouldRebuild(_PinnedHeader old) =>
      old.extent != extent || old.child != child;
}

class _DetailTabs extends ConsumerStatefulWidget {
  const _DetailTabs();

  @override
  ConsumerState<_DetailTabs> createState() => _DetailTabsState();
}

class _DetailTabsState extends ConsumerState<_DetailTabs>
    with SingleTickerProviderStateMixin {
  late final _controller = TabController(
    length: DetailTab.values.length,
    initialIndex: ref.read(detailTabProvider).index,
    vsync: this,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    ref.listen(detailTabProvider, (_, tab) => _controller.animateTo(tab.index));
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Material(
          type: MaterialType.transparency,
          child: TabBar(
            controller: _controller,
            onTap: (i) =>
                ref.read(detailTabProvider.notifier).show(DetailTab.values[i]),
            dividerColor: Colors.transparent,
            indicatorColor: scheme.onSurface,
            indicatorWeight: 3,
            indicatorSize: TabBarIndicatorSize.label,
            labelColor: scheme.onSurface,
            unselectedLabelColor: scheme.onSurface,
            labelPadding: const EdgeInsets.symmetric(horizontal: Space.xs),
            labelStyle: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
            unselectedLabelStyle: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w500,
            ),
            tabs: [
              for (final label in [
                l10n.tabInfo,
                l10n.tabMoves,
                l10n.tabGallery,
                l10n.tabTeams,
              ])
                Tab(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, maxLines: 1),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An ability as a wide pill that leads to its page.
class _AbilityPill extends StatelessWidget {
  const _AbilityPill({required this.name, required this.onTap, this.hint});

  final String name;
  final String? hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: scheme.primaryContainer,
      borderRadius: BorderRadius.circular(Radii.l),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(
            horizontal: Space.l,
            vertical: Space.s,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: textTheme.titleMedium?.copyWith(
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    if (hint != null)
                      Text(
                        hint!,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onPrimaryContainer),
            ],
          ),
        ),
      ),
    );
  }
}

/// The artwork on a large disc that hangs from the top of the page.
class _HeroDisc extends CustomPainter {
  const _HeroDisc({
    required this.top,
    required this.disc,
    required this.rim,
    required this.inner,
  });

  /// Height of the app bar above the header that is covered as well.
  final double top;
  final Color disc;
  final Color rim;
  final Color inner;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(size.width / 2, 230.0);
    final centre = Offset(size.width / 2, size.height - radius - 4);
    void hanging(double r, Color color) {
      canvas.drawPath(
        Path.combine(
          PathOperation.union,
          Path()..addOval(Rect.fromCircle(center: centre, radius: r)),
          Path()..addRect(
            Rect.fromLTRB(centre.dx - r, -top - 400, centre.dx + r, centre.dy),
          ),
        ),
        Paint()..color = color,
      );
    }

    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(0, -top - 400, size.width, size.height));
    hanging(radius + 4, rim);
    hanging(radius, disc);
    canvas
      ..drawCircle(
        Offset(size.width / 2, size.height / 2 - 14),
        size.height * 0.45,
        Paint()..color = inner,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_HeroDisc old) =>
      old.top != top ||
      old.disc != disc ||
      old.rim != rim ||
      old.inner != inner;
}

/// Artwork, number, name and collection status.
class PokemonHeader extends ConsumerWidget {
  const PokemonHeader({
    super.key,
    required this.detail,
    required this.standalone,
    required this.top,
  });

  final PokemonDetail detail;
  final bool standalone;
  final double top;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(readyCatalogProvider);
    final ctx = ref.watch(gameContextProvider);
    final national = ref.watch(isNationalProvider);
    final lang = dataLanguageOf(context, ref);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final d = detail;
    final name = catalog.displayName(d.form).resolve(lang);
    final source = national ? catalog.national.profileSource(d.form.id) : null;

    Widget artwork = FormArtwork(d.form.id, size: 248);
    if (standalone) {
      artwork = Hero(tag: pokemonHeroTag(d.form.id), child: artwork);
    }

    return Column(
      children: [
        SizedBox(
          height: 288,
          width: double.infinity,
          child: CustomPaint(
            painter: _HeroDisc(
              top: top,
              disc: scheme.primaryContainer,
              rim: Color.lerp(scheme.primaryContainer, scheme.primary, 0.35)!,
              inner: Color.lerp(scheme.primaryContainer, scheme.primary, 0.16)!,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 28),
                  child: artwork,
                ),
                // The selected game's sprite as a small detail.
                Positioned(
                  right: Space.l,
                  bottom: Space.s,
                  child: FormSprite(
                    d.form.id,
                    key: const ValueKey('dexScreenSprite'),
                    size: 64,
                  ),
                ),
                if (!standalone)
                  Positioned(
                    top: Space.m,
                    right: Space.l,
                    child: _NeighbourButtons(current: d.form.id),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.l, 0),
          child: Column(
            children: [
              Text(
                DexNumber.format(d.species.nationalNumber),
                style: textTheme.titleMedium?.copyWith(
                  color: scheme.primary,
                  fontFeatures: tabularFigures,
                  letterSpacing: 1,
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Semantics(
                      header: true,
                      child: Text(
                        name.text,
                        textAlign: TextAlign.center,
                        style: textTheme.headlineLarge,
                      ),
                    ),
                  ),
                  if (name.isFallback)
                    Padding(
                      padding: const EdgeInsets.only(left: Space.s),
                      child: Tooltip(
                        message: l10n.translationMissing(name.language),
                        child: const Icon(Icons.translate, size: 20),
                      ),
                    ),
                  const SizedBox(width: Space.xs),
                  SpeakButton(
                    id: 'pokemon:${d.form.id.value}:${ctx.version.id.value}',
                    text: () => pokemonSpeechText(
                      d,
                      l10n,
                      catalog,
                      ref.read(catalogDetailsProvider).dexEntries(d.species.id),
                      Localizations.localeOf(context).languageCode,
                    ),
                  ),
                ],
              ),
              if (d.species.genus.values.isNotEmpty)
                Text(
                  d.species.genus(lang),
                  textAlign: TextAlign.center,
                  style: textTheme.titleSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              _RegionalNumbers(species: d.species.id, context: d.context),
              if (source != null) ...[
                const SizedBox(height: Space.s),
                InfoPill(
                  icon: Icons.history_rounded,
                  text: l10n.dataAsOf(
                    catalog.versionGroups[source]!.name(lang),
                  ),
                  tooltip: l10n.dataAsOfHint,
                ),
              ],
              const SizedBox(height: Space.l),
              CollectionToggles(form: d.form.id),
              const SizedBox(height: Space.s),
            ],
          ),
        ),
      ],
    );
  }
}

/// Previous/next Pokémon of the results (list and detail side by side).
class _NeighbourButtons extends ConsumerWidget {
  const _NeighbourButtons({required this.current});

  final FormId current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final items = ref.watch(dexResultsProvider);
    final i = items.indexWhere((x) => x.form.id == current);
    void go(int index) =>
        openPokemon(context, items[index].form.id, wide: true);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(
          tooltip: l10n.previousPokemon,
          onPressed: i > 0 ? () => go(i - 1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        const SizedBox(width: Space.xs),
        IconButton.filledTonal(
          tooltip: l10n.nextPokemon,
          onPressed: i >= 0 && i < items.length - 1 ? () => go(i + 1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

/// Lets links inside a detail page move its pager instead of navigating.
class DetailPager extends InheritedWidget {
  const DetailPager({super.key, required this.show, required super.child});

  /// Shows [FormId] if it is part of the pager; `false` otherwise.
  final bool Function(FormId) show;

  /// Shows [id] in the enclosing pager, if there is one and it contains it.
  static bool tryShow(BuildContext context, FormId id) =>
      context.getInheritedWidgetOfExactType<DetailPager>()?.show(id) ?? false;

  @override
  bool updateShouldNotify(DetailPager old) => false;
}

/// Numbers of a species in the regional Pokédexes of the game (ADR 0017),
/// e.g. "Paldea #074".
class _RegionalNumbers extends ConsumerWidget {
  const _RegionalNumbers({required this.species, required this.context});

  final SpeciesId species;
  final GameContext context;

  @override
  Widget build(BuildContext buildContext, WidgetRef ref) {
    final numbers = ref
        .watch(queriesProvider)
        .regionalNumbers(species, context);
    if (numbers.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(buildContext);
    final lang = dataLanguageOf(buildContext, ref);
    final style = Theme.of(buildContext).textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w700,
      fontFeatures: tabularFigures,
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: Space.m,
      runSpacing: Space.xs,
      children: [
        for (final (dex, number) in numbers)
          Semantics(
            label: l10n.regionalNumber(dex.name(lang), number),
            excludeSemantics: true,
            child: Text(
              '${dex.name(lang)} ${DexNumber.format(number, regional: true)}',
              style: style,
            ),
          ),
      ],
    );
  }
}
