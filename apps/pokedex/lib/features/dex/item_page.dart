import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/dex_decor.dart';
import '../../widgets/evolution_text.dart';
import '../../widgets/game_context_selector.dart';
import '../../widgets/motion.dart';
import 'detail_sections.dart';
import 'dex_entry_section.dart';

/// Icon of a bag pocket.
IconData itemIcon(String? pocket) => switch (pocket) {
  'pokeballs' => Icons.catching_pokemon,
  'berries' => Icons.eco_outlined,
  'machines' => Icons.album_outlined,
  'medicine' => Icons.medication_outlined,
  'key' => Icons.vpn_key_outlined,
  'mail' => Icons.mail_outline,
  'battle' => Icons.sports_mma_outlined,
  _ => Icons.backpack_outlined,
};

/// An item: description and price in the selected game, who holds it and
/// what it is good for.
class ItemPage extends ConsumerWidget {
  const ItemPage({super.key, required this.itemId});

  final ItemId itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(readyCatalogProvider);
    final details = ref.watch(catalogDetailsProvider);
    final ctx = ref.watch(gameContextProvider);
    final lang = dataLanguageOf(context, ref);
    final item = catalog.items[itemId];
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (item == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.noResults(itemId.value))),
      );
    }
    final national = NationalDex.isNational(ctx.versionId);
    final gameName = ctx.version.name(lang);
    final inGame =
        national ||
        item.generations.isEmpty ||
        item.generations.contains(ctx.generation);
    final prices = details.itemPrices(itemId);
    // Expansions run in their base game, which the source lists the prices of.
    final base = switch (ctx.version.baseVersionId) {
      final id? => catalog.versionById(id)?.versionGroupId,
      null => null,
    };
    final price = national
        ? prices.lastOrNull
        : prices
                  .where((p) => p.versionGroup == ctx.versionGroupId)
                  .firstOrNull ??
              prices.where((p) => p.versionGroup == base).firstOrNull;
    final description = gameDescription(
      ref,
      details.itemDescriptions(itemId),
      lang,
    );
    final holders = details.holdersOf(itemId, ctx.versionId);
    final evolutions = _evolutions(catalog);
    final forms = details.formsOfItem(itemId);
    final machines = _collapseMachines(details.machineMoves(itemId));
    String groupName(VersionGroupId id) =>
        catalog.versionGroups[id]?.name(lang) ?? id.value;
    String money(int? v) =>
        v == null ? l10n.itemPriceNotForSale : l10n.itemPriceValue(v);

    var index = 0;
    final sections = <Widget>[
      if (!inGame)
        Padding(
          padding: const EdgeInsets.only(top: Space.l),
          child: InfoPill(
            icon: Icons.info_outline,
            text: l10n.itemNotInGame(gameName),
          ),
        ),
      if (description != null)
        DetailSection(
          index: index++,
          title: l10n.sectionDescription,
          icon: Icons.menu_book_outlined,
          child: description,
        ),
      if (machines.isNotEmpty)
        DetailSection(
          index: index++,
          title: l10n.itemMachine,
          icon: Icons.album_outlined,
          child: Column(
            children: [
              for (final (from, to, move) in machines)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(catalog.moves[move]?.name(lang) ?? move.value),
                  subtitle: Text(
                    from == to
                        ? groupName(from)
                        : '${groupName(from)} – ${groupName(to)}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openMove(context, move),
                ),
            ],
          ),
        ),
      if (evolutions.isNotEmpty)
        DetailSection(
          index: index++,
          title: l10n.itemEvolutions,
          icon: Icons.auto_graph_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final e in evolutions)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.m),
                  child: Row(
                    children: [
                      FormTile(form: catalog.forms[e.from]!),
                      Expanded(
                        child: Column(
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
                      FormTile(form: catalog.forms[e.to]!),
                    ],
                  ),
                ),
            ],
          ),
        ),
      if (forms.isNotEmpty)
        DetailSection(
          index: index++,
          title: l10n.itemForms,
          icon: Icons.style_outlined,
          child: Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              for (final t in forms)
                if (catalog.forms[t.form] case final form?)
                  FormTile(form: form),
            ],
          ),
        ),
      if (holders.isNotEmpty)
        DetailSection(
          index: index++,
          title: national
              ? l10n.itemHoldersNational
              : l10n.itemHolders(gameName),
          icon: Icons.catching_pokemon,
          child: Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              for (final h in holders)
                if (catalog.forms[h.form] case final form?)
                  ActionChip(
                    avatar: DexThumb(form.id, size: 24),
                    label: Text(
                      '${catalog.displayName(form)(lang)} · '
                      '${l10n.percentValue(h.chance)}',
                    ),
                    onPressed: () => openPokemonOf(context, form.id),
                  ),
            ],
          ),
        )
      else if (ctx.ruleset.hasHeldItems &&
          inGame &&
          item.holdableIn(ctx.generation) &&
          !details.hasHeldItemData(ctx.versionId))
        DetailSection(
          index: index++,
          title: l10n.itemHolders(gameName),
          icon: Icons.catching_pokemon,
          child: Text(l10n.heldItemsGap),
        ),
      if (prices.length > 1)
        DetailSection(
          index: index++,
          title: l10n.itemPrices,
          subtitle: l10n.itemPricesHint,
          icon: Icons.payments_outlined,
          child: Column(
            children: [
              for (final p in prices.reversed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(groupName(p.versionGroup)),
                  subtitle: Text(
                    [
                      '${l10n.itemPriceBuy}: ${money(p.buy)}',
                      if (p.sell case final sell?)
                        '${l10n.itemPriceSell}: ${l10n.itemPriceValue(sell)}',
                    ].join(' · '),
                  ),
                ),
            ],
          ),
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color.lerp(scheme.surface, scheme.tertiary, 0.5),
        actions: const [
          Flexible(child: GameContextSelector()),
          SizedBox(width: Space.s),
        ],
      ),
      body: EntranceScope(
        child: ListView(
          padding: const EdgeInsets.only(bottom: Space.xxxl),
          children: [
            TintBackdrop(
              tint: scheme.tertiary,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(Radii.xl),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.l,
                  Space.s,
                  Space.l,
                  Space.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        item.name(lang),
                        style: textTheme.headlineMedium,
                      ),
                    ),
                    const SizedBox(height: Space.m),
                    Wrap(
                      spacing: Space.s,
                      runSpacing: Space.s,
                      children: [
                        FactTile(
                          l10n.itemPocketLabel,
                          Text(l10n.itemPocket(item.pocket ?? 'misc')),
                        ),
                        if (price != null) ...[
                          FactTile(l10n.itemPriceBuy, Text(money(price.buy))),
                          if (price.sell case final sell?)
                            FactTile(
                              l10n.itemPriceSell,
                              Text(l10n.itemPriceValue(sell)),
                            ),
                        ],
                      ],
                    ),
                    if (national && price != null) ...[
                      const SizedBox(height: Space.m),
                      InfoPill(
                        icon: Icons.history_rounded,
                        text: l10n.dataAsOf(groupName(price.versionGroup)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760 + 2 * Space.l),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.l),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...sections,
                      if (sections.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: Space.xl),
                          child: Text(l10n.itemNoDetails),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Evolutions that need the item, each step once.
  List<EvolutionEdge> _evolutions(CatalogSnapshot catalog) {
    final steps = <(FormId, FormId)>{};
    return [
      for (final e in catalog.national.evolutions)
        if (e.condition.referencedItems.contains(itemId) &&
            steps.add((e.from, e.to)))
          e,
    ];
  }

  /// Merges consecutive games in which the machine teaches the same move,
  /// newest first.
  static List<(VersionGroupId, VersionGroupId, MoveId)> _collapseMachines(
    List<(VersionGroupId, MoveId)> machines,
  ) {
    final result = <(VersionGroupId, VersionGroupId, MoveId)>[];
    for (final (group, move) in machines) {
      if (result.isNotEmpty && result.last.$3 == move) {
        result.last = (result.last.$1, group, move);
      } else {
        result.add((group, group, move));
      }
    }
    return result.reversed.toList();
  }
}

/// Items wild Pokémon of a form hold in the selected game.
class HeldItemsSection extends ConsumerWidget {
  const HeldItemsSection({super.key, required this.form});

  final FormId form;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(readyCatalogProvider);
    final details = ref.watch(catalogDetailsProvider);
    final version = ref.watch(gameContextProvider).versionId;
    final lang = dataLanguageOf(context, ref);
    if (!details.hasHeldItemData(version)) return Text(l10n.heldItemsGap);
    final items = details.heldItemsOf(form, version);
    if (items.isEmpty) return Text(l10n.heldItemsNone);
    final source = NationalDex.isNational(version)
        ? catalog.versions
              .where((v) => v.id == details.newestHeldItemVersion(form))
              .firstOrNull
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final h in items)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: Space.xs),
            leading: Icon(itemIcon(catalog.items[h.item]?.pocket)),
            title: Text(catalog.items[h.item]?.name(lang) ?? h.item.value),
            subtitle: Text(l10n.percentValue(h.chance)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => openItem(context, h.item),
          ),
        if (source != null)
          InfoPill(
            icon: Icons.history_rounded,
            text: l10n.dataAsOf(source.name(lang)),
          ),
      ],
    );
  }
}

/// What turns the Pokémon into this form, e.g. its Mega Stone.
class FormTriggerSection extends ConsumerWidget {
  const FormTriggerSection({super.key, required this.triggers});

  final List<FormTrigger> triggers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(readyCatalogProvider);
    final lang = dataLanguageOf(context, ref);
    Widget tile(FormTrigger t) {
      final how = l10n.formTrigger(t.kind.replaceAll('-', '_'));
      final (IconData icon, String? name, VoidCallback? open) = switch (t) {
        FormTrigger(:final item?) => (
          itemIcon(catalog.items[item]?.pocket),
          catalog.itemNames[item]?.call(lang) ?? item.value,
          () => openItem(context, item),
        ),
        FormTrigger(:final ability?) => (
          Icons.bolt,
          catalog.abilities[ability]?.name(lang) ?? ability.value,
          () => openAbility(context, ability),
        ),
        FormTrigger(:final move?) => (
          Icons.flash_on_outlined,
          catalog.moves[move]?.name(lang) ?? move.value,
          () => openMove(context, move),
        ),
        _ => (Icons.auto_awesome_outlined, null, null),
      };
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: Space.xs),
        leading: Icon(icon),
        title: Text(name ?? how),
        subtitle: name == null ? null : Text(how),
        trailing: open == null ? null : const Icon(Icons.chevron_right),
        onTap: open,
      );
    }

    return Column(children: [for (final t in triggers) tile(t)]);
  }
}
