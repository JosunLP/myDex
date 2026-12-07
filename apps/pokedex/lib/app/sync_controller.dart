import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mydex_sync/mydex_sync.dart';

import 'providers.dart';
import 'sync_config.dart';

/// The Android flavor "offline" has no internet permission and therefore no
/// sync; all other editions offer it optionally.
final syncSupportedProvider = Provider<bool>((ref) => appFlavor != 'offline');

/// Builds the (unencrypted) connection to the server; replaceable in tests.
final syncTransportFactoryProvider =
    Provider<SyncTransport Function(String serverUrl, String token)>(
      (ref) =>
          (serverUrl, token) => HttpSyncTransport(Uri.parse(serverUrl), token),
    );

/// PBKDF2 iterations for new sync keys (smaller in tests).
final syncKdfIterationsProvider = Provider<int>(
  (ref) => SyncEncryption.defaultIterations,
);

/// Key derivation; outside the web in a background isolate.
final syncKeyDerivationProvider = Provider<KeyDerivation>(
  (ref) => kIsWeb ? SyncKey.derive : _deriveInBackground,
);

/// Minimum length of the sync passphrase.
const syncPassphraseMinLength = 8;

// Standalone so that the isolate captures nothing from the UI.
Future<SyncKey> _deriveInBackground(
  String passphrase,
  List<int> salt,
  int iterations,
) => Isolate.run(() => SyncKey.derive(passphrase, salt, iterations));

/// Timing of automatic sync runs; shorter in tests.
final autoSyncTimingProvider = Provider<AutoSyncTiming>(
  (ref) => const AutoSyncTiming(),
);

@immutable
class SyncStatus {
  const SyncStatus({
    this.config,
    this.syncing = false,
    this.lastSync,
    this.pending = 0,
    this.error,
    this.lastReport,
    this.autoPaused = false,
    this.retryIn,
    this.retryAt,
  });

  /// `null` = not connected.
  final SyncConfig? config;
  final bool syncing;
  final DateTime? lastSync;
  final int pending;

  /// Error code of the last attempt (see [SyncProtocolException.code]).
  final String? error;
  final SyncReport? lastReport;

  /// Automatic sync waits for the user (access key, password, address).
  final bool autoPaused;

  /// Automatic retry after a temporary failure, `null` = none planned.
  final Duration? retryIn;

  /// When that retry starts (for a countdown).
  final DateTime? retryAt;

  bool get connected => config != null;
  bool get autoSync => config?.autoSync ?? false;
}

class SyncController extends Notifier<SyncStatus> {
  StreamSubscription<void>? _changes;
  AppLifecycleListener? _lifecycle;
  late AutoSyncScheduler _scheduler;

  /// Serialises changes of the stored connection (setting saves, disconnect)
  /// so a late save cannot bring back a connection that was just removed.
  Future<void> _connectionOps = Future.value();

  Future<T> _exclusive<T>(Future<T> Function() op) {
    final result = _connectionOps.then((_) => op());
    _connectionOps = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  /// Set while [disconnect] runs: no sync may start then, not even "Sync
  /// now", so nothing uploads during or after a server wipe.
  int _disconnecting = 0;

  SyncClient get _client => ref.read(appStorageProvider).sync;
  SyncConfigStore get _store => ref.read(appStorageProvider).syncConfig;

  @override
  SyncStatus build() {
    _scheduler = AutoSyncScheduler(
      run: () async => classifySyncError(await _syncOnce()),
      timing: ref.read(autoSyncTimingProvider),
      onChange: _schedulerChanged,
    );
    _lifecycle = AppLifecycleListener(onStateChange: _lifecycleChanged);
    ref.onDispose(() {
      _scheduler.dispose();
      _lifecycle?.dispose();
      _changes?.cancel();
    });
    _changes = _client.localChanges.listen((_) {
      _scheduler.localChange();
      if (ref.mounted && state.connected) {
        state = _status(error: state.error, syncing: state.syncing);
      }
    });
    unawaited(_restore());
    return const SyncStatus();
  }

  void _lifecycleChanged(AppLifecycleState lifecycle) {
    switch (lifecycle) {
      case AppLifecycleState.resumed:
        _scheduler.foreground();
      // "inactive" is only a lost focus on desktops; keep polling then.
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        _scheduler.background();
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  void _schedulerChanged(AutoSyncState auto) {
    if (!ref.mounted || !state.connected) return;
    final retryAt = auto.failures > 0 ? auto.nextRunAt : null;
    if (auto.paused == state.autoPaused && retryAt == state.retryAt) return;
    state = _status(error: state.error, syncing: state.syncing);
  }

  Future<void> _restore() async {
    final config = await _store.load();
    if (!ref.mounted || config == null || !_client.connected) return;
    state = _status(config: config);
    _scheduler.setEnabled(config.autoSync);
  }

  SyncStatus _status({
    SyncConfig? config,
    bool syncing = false,
    String? error,
    SyncReport? report,
  }) {
    final auto = _scheduler.state;
    return SyncStatus(
      config: config ?? state.config,
      syncing: syncing,
      lastSync: _client.lastSync,
      pending: _client.pending,
      error: error,
      lastReport: report ?? state.lastReport,
      autoPaused: auto.paused,
      retryIn: auto.failures > 0 ? auto.nextRun : null,
      retryAt: auto.failures > 0 ? auto.nextRunAt : null,
    );
  }

  /// Switches automatic sync on or off; the outbox and "Sync now" are not
  /// affected. Throws if the setting cannot be saved (state unchanged).
  Future<void> setAutoSync(bool enabled) => _exclusive(() async {
    // Read inside the lock: a disconnect before it leaves nothing to save.
    final config = state.config;
    if (config == null || config.autoSync == enabled) return;
    final updated = config.copyWith(autoSync: enabled);
    await _store.save(updated);
    if (!ref.mounted) return;
    state = _status(
      config: updated,
      error: state.error,
      syncing: state.syncing,
    );
    _scheduler.setEnabled(enabled);
  });

  SyncTransport _base(SyncConfig config) =>
      ref.read(syncTransportFactoryProvider)(config.serverUrl, config.token);

  /// Encrypted connection (ADR 0014).
  EncryptingTransport _transport(SyncConfig config) => EncryptingTransport(
    _base(config),
    config.key,
    ref.read(appStorageProvider).syncAliases,
  );

  /// Connects to a server and unlocks the encryption with the sync
  /// passphrase. If authentication, address or passphrase fail, the app stays
  /// disconnected.
  Future<String?> connect(
    String serverUrl,
    String token,
    String passphrase,
  ) async {
    final url = serverUrl.trim();
    final secret = token.trim();
    try {
      HttpSyncTransport.checkServerUrl(Uri.parse(url));
    } on SyncProtocolException catch (e) {
      return e.code;
    } on FormatException {
      return 'invalidRequest';
    }
    if (passphrase.length < syncPassphraseMinLength) {
      return 'passphraseTooShort';
    }
    state = _status(syncing: true);
    final base = ref.read(syncTransportFactoryProvider)(url, secret);
    final SyncKey key;
    try {
      key = await EncryptingTransport.unlock(
        base,
        passphrase,
        iterations: ref.read(syncKdfIterationsProvider),
        derive: ref.read(syncKeyDerivationProvider),
      );
    } on SyncProtocolException catch (e) {
      if (ref.mounted) state = _status(error: e.code);
      return e.code;
    } finally {
      if (base is HttpSyncTransport) base.close();
    }
    final config = SyncConfig(serverUrl: url, token: secret, key: key);
    await ref.read(appStorageProvider).syncAliases.clear();
    await _client.connect();
    await _store.save(config);
    state = _status(config: config);
    final error = await syncNow();
    if (error case 'unauthorized' || 'insecureConnection' || 'notFound') {
      await disconnect();
      state = _status(error: error);
    }
    return error;
  }

  /// Syncs now ("Sync now"), also when automatic sync is off or paused;
  /// shares a run that is already going. Returns an error code or `null`.
  Future<String?> syncNow() async {
    if (state.config == null || _disconnecting > 0) return 'notConnected';
    await _scheduler.runNow();
    return ref.mounted ? state.error : null;
  }

  /// One run of the existing sync (ADR 0012/0014).
  Future<String?> _syncOnce() async {
    final config = state.config;
    if (config == null) return 'notConnected';
    state = _status(syncing: true, error: state.error);
    final transport = _transport(config);
    try {
      // Automatic sync never sends in the background: a run that is going
      // when the app leaves the foreground stops after its current round.
      final report = await _client.sync(
        transport,
        keepGoing: () => _scheduler.state.active,
      );
      if (!ref.mounted) return null;
      if (report.received > 0 || report.copies > 0 || report.conflicts > 0) {
        ref
          ..invalidate(collectionProvider)
          ..invalidate(teamsProvider)
          ..invalidate(presetsProvider);
      }
      state = _status(report: report);
      return null;
    } on SyncProtocolException catch (e) {
      if (ref.mounted) state = _status(error: e.code);
      return e.code;
    } on Object catch (e) {
      debugPrint('Sync failed: $e');
      if (ref.mounted) state = _status(error: 'server');
      return 'server';
    } finally {
      transport.close();
    }
  }

  /// Disconnects this device; with [wipeServer] all data of the account on
  /// the server is deleted first.
  Future<String?> disconnect({bool wipeServer = false}) async {
    // Counted from the call on (not only once the lock is held), so a
    // "Sync now" right after the call cannot slip in before the wipe.
    _disconnecting++;
    try {
      return await _exclusive(() => _disconnect(wipeServer));
    } finally {
      _disconnecting--;
    }
  }

  Future<String?> _disconnect(bool wipeServer) async {
    final config = state.config;
    // Nothing may upload while (or after) the server data is deleted: stop
    // automatic runs and let a running one finish first.
    _scheduler.setEnabled(false);
    await _scheduler.idle;
    if (wipeServer && config != null) {
      final transport = _base(config);
      try {
        await transport.deleteAccountData();
      } on SyncProtocolException catch (e) {
        if (ref.mounted) {
          state = _status(error: e.code);
          _scheduler.setEnabled(config.autoSync);
        }
        return e.code;
      } finally {
        if (transport is HttpSyncTransport) transport.close();
      }
    }
    await _client.disconnect();
    await _store.clear();
    await ref.read(appStorageProvider).syncAliases.clear();
    state = const SyncStatus();
    return null;
  }
}

final syncProvider = NotifierProvider<SyncController, SyncStatus>(
  SyncController.new,
);
