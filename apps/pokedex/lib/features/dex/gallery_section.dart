import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mydex_domain/mydex_domain.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widgets/form_artwork.dart';
import '../../widgets/form_sprite.dart';

/// All images of a form: default and per game, normal and shiny.
class GallerySection extends ConsumerWidget {
  const GallerySection({super.key, required this.form, required this.name});

  final FormId form;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final media = ref.watch(mediaProvider).value;
    final catalog = ref.watch(readyCatalogProvider);
    final lang = dataLanguageOf(context, ref);
    if (media == null) return const SizedBox.shrink();
    final keys = media.spritesOf(form);
    if (keys.isEmpty) return Text(l10n.galleryEmpty);

    String slotLabel(String slot) {
      if (slot.isEmpty) return l10n.galleryDefault;
      final names = <String>[];
      for (final v in media.versionsOf(slot)) {
        // Japanese first editions share the sprites with Red/Blue,
        // expansions with their base game.
        if (v.value.endsWith('-japan') ||
            v.value.startsWith('the-') ||
            v.value == 'mega-dimension') {
          continue;
        }
        final version = catalog.versions.where((x) => x.id == v).firstOrNull;
        if (version != null) names.add(version.name(lang));
      }
      return names.isEmpty ? slot : names.join(' / ');
    }

    final slots = [
      for (final k in keys)
        if (!k.shiny && k.slot != artworkSlot) k.slot,
    ];
    final hasArtwork = media.has(form, slot: artworkSlot);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = math.max(1, (width + Space.m) ~/ (150 + Space.m));
        final tile = (width - (columns - 1) * Space.m) / columns;
        final sprite = math.min(96, (tile - 2 * Space.s) / 2).floorToDouble();
        return Wrap(
          spacing: Space.m,
          runSpacing: Space.m,
          children: [
            if (hasArtwork)
              _GalleryTile(
                width: width,
                label: l10n.galleryArtwork,
                children: [
                  FormArtwork(
                    form,
                    size: math.min(260, width - Space.xl),
                    semanticLabel: l10n.gallerySprite(
                      name,
                      l10n.galleryArtwork,
                    ),
                  ),
                ],
              ),
            for (final slot in slots)
              _GalleryTile(
                width: tile.floorToDouble(),
                label: slotLabel(slot),
                children: [
                  FormSprite(
                    form,
                    size: sprite,
                    slot: slot,
                    semanticLabel: l10n.gallerySprite(name, slotLabel(slot)),
                  ),
                  if (media.has(form, slot: slot, shiny: true))
                    FormSprite(
                      form,
                      size: sprite,
                      slot: slot,
                      shiny: true,
                      semanticLabel: l10n.gallerySpriteShiny(
                        name,
                        slotLabel(slot),
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

/// Normal and shiny picture side by side with the games below.
class _GalleryTile extends StatelessWidget {
  const _GalleryTile({
    required this.width,
    required this.label,
    required this.children,
  });

  final double width;
  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: width,
      padding: const EdgeInsets.all(Space.s),
      decoration: BoxDecoration(
        color: Color.lerp(
          scheme.surfaceContainerLow,
          scheme.primaryContainer,
          0.45,
        ),
        borderRadius: BorderRadius.circular(Radii.l),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: children),
          const SizedBox(height: Space.xs),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: scheme.onSurface),
          ),
        ],
      ),
    );
  }
}
