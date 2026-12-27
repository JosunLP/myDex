import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/motion.dart';
import '../../widgets/search_field.dart';
import '../../widgets/stat_bars.dart';
import '../dex/item_page.dart';

/// Entry to everything that can be looked up without a Pokémon.
class ReferencePage extends StatelessWidget {
  const ReferencePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final entries = [
      (
        Icons.compare_arrows_rounded,
        l10n.compareTitle,
        l10n.compareHint,
        'compare',
      ),
      (
        Icons.shield_outlined,
        l10n.typeToolTitle,
        l10n.typeToolHint,
        'reference/types',
      ),
      (
        Icons.backpack_outlined,
        l10n.lexiconItems,
        l10n.lexiconItemsHint,
        'reference/items',
      ),
      (
        Icons.flash_on_outlined,
        l10n.searchMoves,
        l10n.lexiconMovesHint,
        'reference/moves',
      ),
      (
        Icons.bolt,
        l10n.searchAbilities,
        l10n.lexiconAbilitiesHint,
        'reference/abilities',
      ),
      (
        Icons.psychology_outlined,
        l10n.naturesTitle,
        l10n.naturesHint,
        'reference/natures',
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.toolsTitle)),
      body: EntranceScope(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.xxxl),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  children: [
                    for (final (i, (icon, title, hint, path))
                        in entries.indexed)
                      Entrance(
                        index: i,
                        child: Padding(
                          padding: const EdgeInsets.only(top: Space.m),
                          child: Card(
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: Space.l,
                                vertical: Space.s,
                              ),
                              leading: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: scheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(Radii.m),
                                ),
                                child: Icon(
                                  icon,
                                  color: scheme.onPrimaryContainer,
                                ),
                              ),
                              title: Text(title, style: textTheme.titleMedium),
                              subtitle: Text(hint),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => context.push('/dex/$path'),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One line of a [LexiconPage].
typedef _Entry = ({
  String name,
  String search,
  IconData icon,
  String? subtitle,
  void Function(BuildContext) open,
});

/// Every item, move or ability of the catalog, alphabetically.
class LexiconPage extends ConsumerStatefulWidget {
  const LexiconPage({super.key, required this.kind});

  final EntityKind kind;

  @override
  ConsumerState<LexiconPage> createState() => _LexiconPageState();
}

class _LexiconPageState extends ConsumerState<LexiconPage> {
  String _query = '';
  List<_Entry>? _entries;
  (Object, String)? _entriesFor;

  List<_Entry> _build(
    CatalogSnapshot catalog,
    String lang,
    AppLocalizations l10n,
  ) {
    _Entry entry(
      LocalizedText name,
      IconData icon,
      void Function(BuildContext) open, [
      String? subtitle,
    ]) => (
      name: name(lang),
      search: normalizeSearchText(name.allValues.join(' ')),
      icon: icon,
      subtitle: subtitle,
      open: open,
    );

    final entries = switch (widget.kind) {
      EntityKind.item => [
        for (final i in catalog.items.values)
          // Without a name in any language there is nothing to look up.
          if (i.name.values.isNotEmpty)
            entry(
              i.name,
              itemIcon(i.pocket),
              (c) => openItem(c, i.id),
              l10n.itemPocket(i.pocket ?? 'misc'),
            ),
      ],
      EntityKind.move => [
        for (final m in catalog.moves.values)
          entry(
            m.name,
            Icons.flash_on_outlined,
            (c) => openMove(c, m.id),
            l10n.generationLabel(m.generation),
          ),
      ],
      EntityKind.ability => [
        for (final a in catalog.abilities.values)
          entry(a.name, Icons.bolt, (c) => openAbility(c, a.id)),
      ],
    };
    return entries
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(readyCatalogProvider);
    final lang = dataLanguageOf(context, ref);
    final scheme = Theme.of(context).colorScheme;
    final key = (catalog, '$lang ${l10n.localeName}');
    if (_entriesFor != key) {
      _entriesFor = key;
      _entries = _build(catalog, lang, l10n);
    }
    final query = normalizeSearchText(_query);
    final visible = query.isEmpty
        ? _entries!
        : [
            for (final e in _entries!)
              if (e.search.contains(query)) e,
          ];
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (widget.kind) {
          EntityKind.item => l10n.lexiconItems,
          EntityKind.move => l10n.searchMoves,
          EntityKind.ability => l10n.searchAbilities,
        }),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.l,
                  Space.xs,
                  Space.l,
                  Space.s,
                ),
                child: SearchField(
                  hintText: l10n.lexiconSearch,
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.xl),
                child: Text(
                  l10n.lexiconCount(visible.length),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(
                child: visible.isEmpty
                    ? Center(child: Text(l10n.noResults(_query)))
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: Space.xxl),
                        itemCount: visible.length,
                        itemBuilder: (context, i) {
                          final e = visible[i];
                          return ListTile(
                            leading: Icon(e.icon),
                            title: Text(e.name),
                            subtitle: e.subtitle == null
                                ? null
                                : Text(e.subtitle!),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => e.open(context),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// All natures with the stats they change.
class NaturesPage extends ConsumerStatefulWidget {
  const NaturesPage({super.key});

  @override
  ConsumerState<NaturesPage> createState() => _NaturesPageState();
}

class _NaturesPageState extends ConsumerState<NaturesPage> {
  /// Only natures that raise this stat.
  Stat? _raises;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(readyCatalogProvider);
    final lang = dataLanguageOf(context, ref);
    final scheme = Theme.of(context).colorScheme;
    final natures = [
      for (final n in catalog.natures.values)
        if (_raises == null || n.increased == _raises) n,
    ]..sort((a, b) => a.name(lang).compareTo(b.name(lang)));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.naturesTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.xxxl),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.naturesIntro),
                  const SizedBox(height: Space.m),
                  Wrap(
                    spacing: Space.s,
                    runSpacing: Space.s,
                    children: [
                      ChoiceChip(
                        label: Text(l10n.natureAll),
                        selected: _raises == null,
                        onSelected: (_) => setState(() => _raises = null),
                      ),
                      for (final s in Stat.values)
                        if (s != Stat.hp)
                          ChoiceChip(
                            label: Text('+ ${statLabel(l10n, s)}'),
                            selected: _raises == s,
                            onSelected: (_) => setState(() => _raises = s),
                          ),
                    ],
                  ),
                  const SizedBox(height: Space.s),
                  for (final n in natures)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        n.isNeutral ? Icons.remove : Icons.swap_vert_rounded,
                        color: n.isNeutral
                            ? scheme.onSurfaceVariant
                            : scheme.primary,
                      ),
                      title: Text(n.name(lang)),
                      subtitle: Text(
                        n.increased == null || n.decreased == null
                            ? l10n.natureNeutral
                            : l10n.natureEffect(
                                statLabel(l10n, n.increased!),
                                statLabel(l10n, n.decreased!),
                              ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
