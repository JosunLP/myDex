import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/overlay.dart';
import '../../app/providers.dart';
import '../../app/settings.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';

/// Stream overlay for OBS: a local page that shows a team live (ADR 0018).
class OverlayPage extends ConsumerStatefulWidget {
  const OverlayPage({super.key});

  @override
  ConsumerState<OverlayPage> createState() => _OverlayPageState();
}

class _OverlayPageState extends ConsumerState<OverlayPage> {
  late final _port = TextEditingController(
    text: '${ref.read(settingsProvider).overlayPort}',
  );
  var _layout = OverlayLayout.row;
  var _names = true;
  String? _portError;

  @override
  void dispose() {
    _port.dispose();
    super.dispose();
  }

  void _applyPort(AppLocalizations l10n) {
    final port = int.tryParse(_port.text.trim());
    if (port == null || port < 1024 || port > 65535) {
      setState(() => _portError = l10n.overlayPortInvalid);
      return;
    }
    setState(() => _portError = null);
    ref.read(settingsProvider.notifier).setOverlayPort(port);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final status = ref.watch(overlayProvider);
    final teams = ref.watch(teamsProvider).value ?? const [];
    // The automatic choice always follows the latest edited team.
    final latest = overlayTeamOf(teams, null);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    final statusText = switch (status) {
      OverlayStopped() => l10n.overlayStatusStopped,
      OverlayStarting() => l10n.overlayStatusStarting,
      OverlayRunning(:final port) => l10n.overlayStatusRunning(port),
      OverlayFailed(:final error) => l10n.overlayStatusFailed(error),
    };
    final url = status is OverlayRunning
        ? overlayUrl(status.port, _layout, names: _names)
        : null;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.overlayTitle)),
      body: ListView(
        padding: const EdgeInsets.all(Space.l),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.overlayIntro, style: textTheme.bodyMedium),
                  const SizedBox(height: Space.l),
                  Card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          secondary: const Icon(Icons.cast_connected_outlined),
                          title: Text(l10n.overlayEnable),
                          subtitle: Text(statusText),
                          value: settings.overlayEnabled,
                          onChanged: controller.setOverlayEnabled,
                        ),
                        if (url != null)
                          ListTile(
                            leading: const Icon(Icons.link),
                            title: Text(l10n.overlayUrl),
                            subtitle: SelectableText(
                              url,
                              style: textTheme.bodyMedium?.copyWith(
                                fontFamily: AppFonts.mono,
                              ),
                            ),
                            trailing: IconButton(
                              tooltip: l10n.overlayCopy,
                              icon: const Icon(Icons.copy),
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: url),
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context)
                                  ..removeCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(content: Text(l10n.overlayCopied)),
                                  );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.l),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(Space.l),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DropdownButtonFormField<String?>(
                            isExpanded: true,
                            initialValue:
                                teams.any((t) => t.id == settings.overlayTeam)
                                ? settings.overlayTeam
                                : null,
                            decoration: InputDecoration(
                              labelText: l10n.overlayTeam,
                              helperText: teams.isEmpty
                                  ? l10n.overlayNoTeams
                                  : null,
                            ),
                            items: [
                              DropdownMenuItem(
                                value: null,
                                child: Text(
                                  latest == null
                                      ? l10n.overlayTeamLatest
                                      : '${l10n.overlayTeamLatest} (${latest.name})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              for (final t in teams)
                                DropdownMenuItem(
                                  value: t.id,
                                  child: Text(
                                    t.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: controller.setOverlayTeam,
                          ),
                          const SizedBox(height: Space.l),
                          Text(l10n.overlayLayout, style: textTheme.labelLarge),
                          const SizedBox(height: Space.s),
                          SegmentedButton<OverlayLayout>(
                            segments: [
                              ButtonSegment(
                                value: OverlayLayout.row,
                                icon: const Icon(Icons.view_column_outlined),
                                label: Text(l10n.overlayLayoutRow),
                              ),
                              ButtonSegment(
                                value: OverlayLayout.column,
                                icon: const Icon(Icons.view_agenda_outlined),
                                label: Text(l10n.overlayLayoutColumn),
                              ),
                              ButtonSegment(
                                value: OverlayLayout.grid,
                                icon: const Icon(Icons.grid_view_outlined),
                                label: Text(l10n.overlayLayoutGrid),
                              ),
                            ],
                            showSelectedIcon: false,
                            selected: {_layout},
                            onSelectionChanged: (s) =>
                                setState(() => _layout = s.single),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(l10n.overlayShowNames),
                            value: _names,
                            onChanged: (v) => setState(() => _names = v),
                          ),
                          TextField(
                            controller: _port,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              labelText: l10n.overlayPort,
                              helperText: l10n.overlayPortHint(
                                AppSettings.defaultOverlayPort,
                              ),
                              errorText: _portError,
                            ),
                            onSubmitted: (_) => _applyPort(l10n),
                            onTapOutside: (_) => _applyPort(l10n),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.l),
                  Text(
                    l10n.overlaySteps,
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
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
