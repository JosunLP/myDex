import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:mydex_application/mydex_application.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../features/collection/collection_page.dart';
import '../features/dex/ability_page.dart';
import '../features/dex/dex_page.dart';
import '../features/dex/item_page.dart';
import '../features/dex/move_page.dart';
import '../features/dex/pokemon_detail_page.dart';
import '../features/locations/location_page.dart';
import '../features/locations/locations_page.dart';
import '../features/more/data_page.dart';
import '../features/more/help_page.dart';
import '../features/more/more_page.dart';
import '../features/more/sync_page.dart';
import '../features/overlay/overlay_page.dart';
import '../features/reference/compare_page.dart';
import '../features/reference/reference_page.dart';
import '../features/reference/type_tool_page.dart';
import '../features/teams/member_editor_page.dart';
import '../features/teams/team_editor_page.dart';
import '../features/teams/teams_page.dart';
import 'shell.dart';
import 'theme.dart';

/// Wide windows show list and detail side by side (`/dex?form=…`), narrow
/// ones open the detail as a page of its own (`/dex/pokemon/…`).
GoRouter buildRouter({String initialLocation = '/dex'}) => GoRouter(
  initialLocation: initialLocation,
  routes: [
    StatefulShellRoute(
      builder: (context, state, shell) => AppShell(shell: shell),
      // Sections keep their state (like an IndexedStack) and fade through
      // when switching.
      navigatorContainerBuilder: (context, shell, children) =>
          AnimatedBranches(index: shell.currentIndex, children: children),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/dex',
              builder: (context, state) {
                final form = state.uri.queryParameters['form'];
                return DexPage(selected: form == null ? null : FormId(form));
              },
              routes: [
                GoRoute(
                  path: 'pokemon/:formId',
                  // go_router keys pages by the route pattern: a new key per
                  // form gives a new page state when opening another form,
                  // and one per [openPokemon] when opening the same form again
                  // after swiping away from it.
                  builder: (context, state) {
                    final formId = FormId(state.pathParameters['formId']!);
                    return PokemonDetailPage(
                      key: ValueKey((formId, state.extra)),
                      formId: formId,
                    );
                  },
                ),
                GoRoute(
                  path: 'move/:moveId',
                  builder: (context, state) =>
                      MovePage(moveId: MoveId(state.pathParameters['moveId']!)),
                ),
                // Location from the Pokémon view, without switching sections.
                GoRoute(
                  path: 'location/:locationId',
                  builder: (context, state) => LocationPage(
                    locationId: LocationId(state.pathParameters['locationId']!),
                  ),
                ),
                GoRoute(
                  path: 'ability/:abilityId',
                  builder: (context, state) => AbilityPage(
                    abilityId: AbilityId(state.pathParameters['abilityId']!),
                  ),
                ),
                GoRoute(
                  path: 'item/:itemId',
                  builder: (context, state) =>
                      ItemPage(itemId: ItemId(state.pathParameters['itemId']!)),
                ),
                GoRoute(
                  path: 'compare',
                  builder: (context, state) {
                    final query = state.uri.queryParameters;
                    FormId? form(String key) =>
                        query[key] == null ? null : FormId(query[key]!);
                    return ComparePage(a: form('a'), b: form('b'));
                  },
                ),
                GoRoute(
                  path: 'reference',
                  builder: (_, _) => const ReferencePage(),
                  routes: [
                    GoRoute(
                      path: 'items',
                      builder: (_, _) =>
                          const LexiconPage(kind: EntityKind.item),
                    ),
                    GoRoute(
                      path: 'moves',
                      builder: (_, _) =>
                          const LexiconPage(kind: EntityKind.move),
                    ),
                    GoRoute(
                      path: 'abilities',
                      builder: (_, _) =>
                          const LexiconPage(kind: EntityKind.ability),
                    ),
                    GoRoute(
                      path: 'types',
                      builder: (context, state) => TypeToolPage(
                        initial: [
                          for (final key
                              in (state.uri.queryParameters['types'] ?? '')
                                  .split(','))
                            ?PokemonType.values
                                .where((t) => t.key == key)
                                .firstOrNull,
                        ],
                      ),
                    ),
                    GoRoute(
                      path: 'natures',
                      builder: (_, _) => const NaturesPage(),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/locations',
              builder: (_, _) => const LocationsPage(),
              routes: [
                GoRoute(
                  path: ':locationId',
                  builder: (context, state) => LocationPage(
                    locationId: LocationId(state.pathParameters['locationId']!),
                  ),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/collection',
              builder: (_, _) => const CollectionPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/teams',
              builder: (_, _) => const TeamsPage(),
              routes: [
                GoRoute(
                  path: ':teamId',
                  builder: (context, state) =>
                      TeamEditorPage(teamId: state.pathParameters['teamId']!),
                  routes: [
                    GoRoute(
                      path: 'member/:index',
                      builder: (context, state) => MemberEditorPage(
                        teamId: state.pathParameters['teamId']!,
                        index:
                            int.tryParse(state.pathParameters['index']!) ?? -1,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/more',
              builder: (_, _) => const MorePage(),
              routes: [
                GoRoute(path: 'data', builder: (_, _) => const DataPage()),
                GoRoute(path: 'help', builder: (_, _) => const HelpPage()),
                GoRoute(path: 'sync', builder: (_, _) => const SyncPage()),
                GoRoute(
                  path: 'overlay',
                  builder: (_, _) => const OverlayPage(),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);

/// Opens a Pokémon according to the current window width.
void openPokemon(BuildContext context, FormId id, {required bool wide}) {
  // Inside a swipeable detail page, Pokémon of its list are paged to.
  if (!wide && DetailPager.tryShow(context, id)) return;
  if (wide) {
    context.go('/dex?form=${Uri.encodeQueryComponent(id.value)}');
  } else {
    context.go(
      '/dex/pokemon/${Uri.encodeComponent(id.value)}',
      extra: ++_openedPokemon,
    );
  }
}

var _openedPokemon = 0;

/// [openPokemon] for the current window width.
void openPokemonOf(BuildContext context, FormId id) => openPokemon(
  context,
  id,
  wide: MediaQuery.sizeOf(context).width >= Breakpoints.expanded,
);

void openItem(BuildContext context, ItemId id) =>
    context.push('/dex/item/${Uri.encodeComponent(id.value)}');

void openMove(BuildContext context, MoveId id) =>
    context.push('/dex/move/${Uri.encodeComponent(id.value)}');

void openAbility(BuildContext context, AbilityId id) =>
    context.push('/dex/ability/${Uri.encodeComponent(id.value)}');
