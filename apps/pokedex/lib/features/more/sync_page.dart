import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/sync_controller.dart';
import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';

/// Optional sync with your own server (ADR 0012).
class SyncPage extends ConsumerStatefulWidget {
  const SyncPage({super.key});

  @override
  ConsumerState<SyncPage> createState() => _SyncPageState();
}

class _SyncPageState extends ConsumerState<SyncPage> {
  final _url = TextEditingController();
  final _token = TextEditingController();
  final _passphrase = TextEditingController();
  bool _busy = false;
  bool _showToken = false;

  @override
  void dispose() {
    _url.dispose();
    _token.dispose();
    _passphrase.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> Function() action, String? success) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    final error = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    final message = error == null ? success : l10n.syncError(error);
    if (message != null) {
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _setAutoSync(SyncController controller, bool on) async {
    final l10n = AppLocalizations.of(context);
    try {
      await controller.setAutoSync(on);
    } on Object catch (e) {
      debugPrint('Saving the auto-sync setting failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.syncAutoSaveFailed)));
    }
  }

  Future<void> _wipe() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.syncWipe),
        content: Text(l10n.syncWipeConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(
      () => ref.read(syncProvider.notifier).disconnect(wipeServer: true),
      l10n.syncWiped,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(syncProvider);
    final textTheme = Theme.of(context).textTheme;
    final controller = ref.read(syncProvider.notifier);
    final busy = _busy || status.syncing;

    final note = Card(
      child: ListTile(
        leading: const Icon(Icons.shield_outlined),
        title: Text(l10n.syncPrivacyNote),
      ),
    );

    final List<Widget> body;
    if (!status.connected) {
      body = [
        Text(l10n.syncIntro),
        const SizedBox(height: Space.l),
        note,
        const SizedBox(height: Space.l),
        TextField(
          controller: _url,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: l10n.syncServerUrl,
            hintText: 'https://sync.example.org',
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: Space.m),
        TextField(
          controller: _token,
          obscureText: !_showToken,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: l10n.syncToken,
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              tooltip: l10n.syncShowToken,
              icon: Icon(_showToken ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => _showToken = !_showToken),
            ),
          ),
        ),
        const SizedBox(height: Space.m),
        TextField(
          controller: _passphrase,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: l10n.syncPassphrase,
            helperText: l10n.syncPassphraseHint,
            helperMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
        ),
        if (status.error != null) ...[
          const SizedBox(height: Space.m),
          Text(
            l10n.syncError(status.error!),
            style: textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        ],
        const SizedBox(height: Space.l),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: busy
                ? null
                : () => _run(
                    () => controller.connect(
                      _url.text,
                      _token.text,
                      _passphrase.text,
                    ),
                    l10n.syncConnected,
                  ),
            icon: busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.link),
            label: Text(busy ? l10n.syncUnlocking : l10n.syncConnect),
          ),
        ),
      ];
    } else {
      final last = status.lastSync;
      final report = status.lastReport;
      final scheme = Theme.of(context).colorScheme;
      final locale = Localizations.localeOf(context).toLanguageTag();
      body = [
        _SyncStatusCard(
          server: status.config!.serverUrl,
          syncing: status.syncing,
          error: status.error,
          lines: [
            last == null
                ? l10n.syncNever
                : l10n.syncLastSync(
                    DateFormat.yMd(locale).add_Hm().format(last),
                  ),
            status.pending > 0
                ? l10n.syncPending(status.pending)
                : l10n.syncNothingPending,
            if (report != null)
              [
                l10n.syncReport(report.sent, report.received),
                if (report.copies > 0) l10n.syncCopies(report.copies),
              ].join(' · '),
            // Only a run that ended without error and with nothing left on
            // either side counts as "everything synced".
            if (report != null && !status.syncing)
              report.unreadable > 0
                  ? l10n.syncUnreadable(report.unreadable)
                  : report.complete &&
                        status.error == null &&
                        status.pending == 0
                  ? l10n.syncComplete
                  : l10n.syncIncomplete,
          ],
        ),
        if (status.error != null) ...[
          const SizedBox(height: Space.m),
          _NoticeBox(
            icon: status.autoPaused
                ? Icons.pause_circle_outline
                : Icons.error_outline,
            color: scheme.error,
            text: [
              l10n.syncError(status.error!),
              if (status.autoSync && status.autoPaused) l10n.syncAutoPaused,
            ].join('\n'),
            footer: status.autoSync && status.retryAt != null
                ? _RetryCountdown(at: status.retryAt!)
                : null,
          ),
        ],
        const SizedBox(height: Space.l),
        Card(
          child: SwitchListTile(
            secondary: const Icon(Icons.autorenew),
            title: Text(l10n.syncAuto),
            subtitle: Text(l10n.syncAutoHint),
            value: status.autoSync,
            onChanged: busy && !status.syncing
                ? null
                : (on) => unawaited(_setAutoSync(controller, on)),
          ),
        ),
        const SizedBox(height: Space.l),
        Wrap(
          spacing: Space.m,
          runSpacing: Space.m,
          children: [
            FilledButton.icon(
              onPressed: busy ? null : () => _run(controller.syncNow, null),
              icon: busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync),
              label: Text(busy ? l10n.syncRunning : l10n.syncNow),
            ),
            OutlinedButton.icon(
              onPressed: busy
                  ? null
                  : () => _run(controller.disconnect, l10n.syncDisconnected),
              icon: const Icon(Icons.link_off),
              label: Text(l10n.syncDisconnect),
            ),
          ],
        ),
        const SizedBox(height: Space.xl),
        note,
        const SizedBox(height: Space.l),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: busy ? null : _wipe,
            icon: const Icon(Icons.delete_forever_outlined),
            label: Text(l10n.syncWipe),
          ),
        ),
      ];
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.syncTitle)),
      body: ListView(
        padding: const EdgeInsets.all(Space.l),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: body,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Whole seconds, at least one.
/// Seconds until the next automatic attempt, counting down.
class _RetryCountdown extends StatefulWidget {
  const _RetryCountdown({required this.at});

  final DateTime at;

  @override
  State<_RetryCountdown> createState() => _RetryCountdownState();
}

class _RetryCountdownState extends State<_RetryCountdown> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (widget.at.isAfter(DateTime.now())) {
        setState(() {});
      } else {
        _tick?.cancel();
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.at.difference(DateTime.now());
    final seconds = (left.inMilliseconds / 1000).ceil().clamp(0, 1 << 30);
    return Text(AppLocalizations.of(context).syncRetryIn(seconds));
  }
}

/// Connection, last sync and what is waiting, at a glance.
class _SyncStatusCard extends StatelessWidget {
  const _SyncStatusCard({
    required this.server,
    required this.syncing,
    required this.error,
    required this.lines,
  });

  final String server;
  final bool syncing;
  final String? error;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final (icon, label, color) = switch ((syncing, error)) {
      (true, _) => (Icons.sync, l10n.syncRunning, scheme.primary),
      (_, null) => (
        Icons.cloud_done_outlined,
        l10n.syncStateOk,
        scheme.tertiary,
      ),
      _ => (Icons.cloud_off_outlined, l10n.syncStateProblem, scheme.error),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.l),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(Radii.m),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: Space.l),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status in words, not only by colour.
                  Text(label, style: text.labelLarge?.copyWith(color: color)),
                  const SizedBox(height: Space.xs),
                  Text(server, style: text.titleMedium),
                  const SizedBox(height: Space.s),
                  for (final line in lines)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(line, style: text.bodyMedium),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoticeBox extends StatelessWidget {
  const _NoticeBox({
    required this.icon,
    required this.color,
    required this.text,
    this.footer,
  });

  final IconData icon;
  final Color color;
  final String text;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(Space.m),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      border: Border.all(color: color.withValues(alpha: 0.4)),
      borderRadius: BorderRadius.circular(Radii.m),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color),
        const SizedBox(width: Space.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(text), ?footer],
          ),
        ),
      ],
    ),
  );
}
