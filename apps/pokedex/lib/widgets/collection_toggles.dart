import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../app/motion.dart';
import '../app/providers.dart';
import '../app/theme.dart';
import '../l10n/generated/app_localizations.dart';
import 'motion.dart';

/// "Caught" switch for a form in the current context (game or the
/// International Pokédex). Pops with a little bounce when marked.
class CaughtButton extends ConsumerWidget {
  const CaughtButton({
    super.key,
    required this.form,
    this.shiny = false,
    this.color,
  });

  final FormId form;
  final bool shiny;

  /// Colour on a coloured card instead of the theme's.
  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ctx = ref.watch(gameContextProvider);
    final scheme = Theme.of(context).colorScheme;
    final key = CollectionKey(
      scope: collectionScopeOf(ctx),
      form: form,
      shiny: shiny,
    );
    final caught = ref.watch(
      collectionProvider.select((s) => s.value?[key]?.caught ?? false),
    );
    return IconButton(
      tooltip: l10n.markCaught,
      isSelected: caught,
      icon: PopOnActivate(
        // Fresh per scope: switching the game never plays the pop.
        key: ValueKey(key.scope),
        active: caught,
        child: AnimatedSwitcher(
          duration: Motion.of(context, Motion.short),
          transitionBuilder: (child, animation) =>
              ScaleTransition(scale: animation, child: child),
          child: Icon(
            caught
                ? (shiny ? Icons.auto_awesome : Icons.check_circle)
                : (shiny
                      ? Icons.auto_awesome_outlined
                      : Icons.check_circle_outline),
            key: ValueKey(caught),
            color: color ?? (caught ? scheme.primary : scheme.onSurfaceVariant),
          ),
        ),
      ),
      onPressed: () {
        HapticFeedback.lightImpact();
        ref.read(collectionProvider.notifier).setCaught(key, !caught);
      },
    );
  }
}

/// Heart of a favourite in lists; nothing for other Pokémon. The switch is
/// on the detail page, in lists a long press.
class FavoriteMark extends ConsumerWidget {
  const FavoriteMark({super.key, required this.form, required this.color});

  final FormId form;
  final Color color;

  static void toggle(WidgetRef ref, FormId form) {
    HapticFeedback.mediumImpact();
    final favorite =
        ref.read(collectionProvider).value?[favoriteKey(form)]?.favorite ??
        false;
    ref.read(collectionProvider.notifier).setFavorite(form, !favorite);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorite = ref.watch(
      collectionProvider.select(
        (s) => s.value?[favoriteKey(form)]?.favorite ?? false,
      ),
    );
    if (!favorite) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: Space.xs),
      child: Icon(
        Icons.favorite,
        size: 14,
        color: color,
        semanticLabel: AppLocalizations.of(context).favorite,
      ),
    );
  }
}

/// Collection status on the detail page: seen, caught, shiny, favourite.
class CollectionToggles extends ConsumerWidget {
  const CollectionToggles({super.key, required this.form});

  final FormId form;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ctx = ref.watch(gameContextProvider);
    final entries = ref.watch(collectionProvider).value ?? const {};
    final controller = ref.read(collectionProvider.notifier);
    final scope = collectionScopeOf(ctx);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    CollectionKey k(bool shiny) =>
        CollectionKey(scope: scope, form: form, shiny: shiny);
    final normal = entries[k(false)];
    final shiny = entries[k(true)];

    Widget toggle({
      required String label,
      required IconData icon,
      required IconData selectedIcon,
      required bool selected,
      required ValueChanged<bool> onSelected,
    }) => Expanded(
      child: Semantics(
        button: true,
        toggled: selected,
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.m),
          onTap: () {
            HapticFeedback.lightImpact();
            onSelected(!selected);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.xs),
            child: Column(
              children: [
                // Fresh per scope: switching the game never plays the pop.
                PopOnActivate(
                  key: ValueKey((scope, label)),
                  active: selected,
                  child: AnimatedContainer(
                    duration: Motion.of(context, Motion.short),
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected
                          ? scheme.onSurface
                          : scheme.onSurface.withValues(alpha: 0.08),
                    ),
                    child: Icon(
                      selected ? selectedIcon : icon,
                      size: 22,
                      color: selected ? scheme.surface : scheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: Space.xs),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: textTheme.labelMedium?.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          toggle(
            label: l10n.seen,
            icon: Icons.visibility_outlined,
            selectedIcon: Icons.visibility,
            selected: normal?.seen ?? false,
            onSelected: (v) => controller.setSeen(k(false), v),
          ),
          toggle(
            label: l10n.caught,
            icon: Icons.check_circle_outline,
            selectedIcon: Icons.check_circle,
            selected: normal?.caught ?? false,
            onSelected: (v) => controller.setCaught(k(false), v),
          ),
          toggle(
            label: l10n.shiny,
            icon: Icons.auto_awesome_outlined,
            selectedIcon: Icons.auto_awesome,
            selected: shiny?.caught ?? false,
            onSelected: (v) => controller.setCaught(k(true), v),
          ),
          toggle(
            label: l10n.favorite,
            icon: Icons.favorite_border,
            selectedIcon: Icons.favorite,
            selected: entries[favoriteKey(form)]?.favorite ?? false,
            onSelected: (v) => controller.setFavorite(form, v),
          ),
        ],
      ),
    );
  }
}
