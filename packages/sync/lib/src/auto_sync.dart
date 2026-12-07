import 'dart:async';
import 'dart:math' as math;

import 'package:meta/meta.dart';

/// How a sync run ended, as the [AutoSyncScheduler] sees it.
enum SyncRunOutcome {
  /// Synced; the next run follows the regular interval.
  success,

  /// Network or server trouble that may go away by itself: retry later,
  /// waiting longer after each failure.
  transient,

  /// The user has to act (access key, sync password, server address):
  /// automatic runs pause until [AutoSyncScheduler.resume].
  needsAttention,
}

/// Maps an error code of the sync protocol to an outcome; `null` = success.
SyncRunOutcome classifySyncError(String? code) => switch (code) {
  null => SyncRunOutcome.success,
  'unauthorized' ||
  'wrongPassphrase' ||
  'insecureConnection' ||
  'invalidRequest' ||
  'notFound' ||
  'unsupportedProtocol' ||
  'notConnected' => SyncRunOutcome.needsAttention,
  _ => SyncRunOutcome.transient,
};

/// Timing of automatic sync runs (issue #21).
@immutable
class AutoSyncTiming {
  const AutoSyncTiming({
    this.debounce = const Duration(seconds: 5),
    this.interval = const Duration(seconds: 60),
    this.retryBase = const Duration(seconds: 15),
    this.retryMax = const Duration(minutes: 5),
  });

  /// Wait after a local change, so several edits travel in one run.
  final Duration debounce;

  /// Poll for changes from other devices while the app is active, even with
  /// an empty outbox.
  final Duration interval;

  /// First wait after a transient failure; doubles with each further one.
  final Duration retryBase;

  /// Upper bound for [retryBase] doubling.
  final Duration retryMax;

  /// Wait before the attempt after [failures] consecutive failures (≥ 1).
  Duration retryAfter(int failures) {
    final factor = math.pow(2, math.min(failures - 1, 20)).toInt();
    final wait = retryBase * factor;
    return wait > retryMax ? retryMax : wait;
  }
}

/// Snapshot of the scheduler for the settings screen.
@immutable
class AutoSyncState {
  const AutoSyncState({
    this.enabled = false,
    this.active = true,
    this.running = false,
    this.failures = 0,
    this.paused = false,
    this.nextRun,
    this.nextRunAt,
  });

  final bool enabled;

  /// App in the foreground.
  final bool active;
  final bool running;

  /// Consecutive transient failures.
  final int failures;

  /// Waiting for the user after [SyncRunOutcome.needsAttention].
  final bool paused;

  /// Delay of the next planned run, `null` = none planned.
  final Duration? nextRun;

  /// Wall-clock time of the next planned run, for a countdown.
  final DateTime? nextRunAt;
}

/// Decides when the existing sync runs by itself (issue #21).
///
/// It only *triggers* [run] – the protocol, outbox, revisions, tombstones,
/// conflict copies and encryption stay with `SyncClient` (ADR 0012/0014).
/// It never starts two runs at once: triggers during a run are remembered
/// and served by one follow-up run. All waiting uses [Timer], so tests drive
/// it with simulated time.
class AutoSyncScheduler {
  AutoSyncScheduler({
    required Future<SyncRunOutcome> Function() run,
    this.timing = const AutoSyncTiming(),
    this.onChange,
  }) : _run = run;

  final Future<SyncRunOutcome> Function() _run;
  final AutoSyncTiming timing;

  /// Called after every change of [state].
  final void Function(AutoSyncState state)? onChange;

  bool _enabled = false;
  bool _active = true;
  bool _paused = false;
  int _failures = 0;
  Future<SyncRunOutcome>? _running;
  bool _again = false;
  Timer? _timer;
  Duration? _next;
  DateTime? _nextAt;
  bool _disposed = false;

  AutoSyncState get state => AutoSyncState(
    enabled: _enabled,
    active: _active,
    running: _running != null,
    failures: _failures,
    paused: _paused,
    nextRun: _next,
    nextRunAt: _nextAt,
  );

  /// Completes when no run is going (at once if none is).
  Future<void> get idle async {
    final running = _running;
    if (running != null) await running;
  }

  /// Switches automatic runs on (with an immediate run, as at app start) or
  /// off. When off, nothing starts by itself; [runNow] still works.
  void setEnabled(bool enabled) {
    if (_disposed || enabled == _enabled) return;
    _enabled = enabled;
    _failures = 0;
    _paused = false;
    if (enabled) {
      _plan(Duration.zero);
    } else {
      _again = false;
      _cancel();
    }
    _notify();
  }

  /// A local change was recorded: bundle it with further changes.
  void localChange() {
    if (!_canPlan) return;
    if (_running != null) {
      _again = true;
      return;
    }
    // Back-off after failures stays in force; a change does not hammer the
    // server.
    if (_failures > 0) return;
    _plan(timing.debounce, onlyIfSooner: true);
  }

  /// The app returned to the foreground (or started): sync soon.
  void foreground() {
    if (_disposed) return;
    final wasActive = _active;
    _active = true;
    if (!_canPlan) {
      _notify();
      return;
    }
    if (!wasActive) _failures = 0;
    _plan(Duration.zero);
    _notify();
  }

  /// The app went to the background: no polling until [foreground].
  void background() {
    if (_disposed || !_active) return;
    _active = false;
    _cancel();
    _notify();
  }

  /// The network is back: try right away, regardless of back-off.
  void connectivityRestored() {
    if (!_canPlan) return;
    _failures = 0;
    _plan(Duration.zero);
  }

  /// The user fixed what [SyncRunOutcome.needsAttention] asked for.
  void resume() {
    if (_disposed || !_paused) return;
    _paused = false;
    _failures = 0;
    if (_canPlan) _plan(Duration.zero);
    _notify();
  }

  /// Runs once now, also when automatic runs are off or paused ("Sync
  /// now"). Shares a run that is already going.
  Future<SyncRunOutcome> runNow() {
    final running = _running;
    if (running != null) return running;
    _cancel();
    return _start();
  }

  bool get _canPlan => !_disposed && _enabled && _active && !_paused;

  void _plan(Duration delay, {bool onlyIfSooner = false}) {
    if (_running != null) {
      _again = true;
      return;
    }
    if (onlyIfSooner && _next != null && _next! <= delay) return;
    _cancel();
    _next = delay;
    _nextAt = DateTime.now().add(delay);
    _timer = Timer(delay, () {
      _timer = null;
      _next = null;
      _nextAt = null;
      unawaited(_start());
    });
    _notify();
  }

  void _cancel() {
    _timer?.cancel();
    _timer = null;
    _next = null;
    _nextAt = null;
  }

  Future<SyncRunOutcome> _start() {
    _again = false;
    final run = _guarded();
    _running = run;
    _notify();
    return run.whenComplete(() {
      _running = null;
      if (!_disposed) _after(run);
    });
  }

  Future<SyncRunOutcome> _guarded() async {
    try {
      return await _run();
    } on Object {
      return SyncRunOutcome.transient;
    }
  }

  Future<void> _after(Future<SyncRunOutcome> run) async {
    final outcome = await run;
    if (_disposed) return;
    switch (outcome) {
      case SyncRunOutcome.success:
        _failures = 0;
        _paused = false;
      case SyncRunOutcome.transient:
        _failures++;
      case SyncRunOutcome.needsAttention:
        _paused = true;
        _again = false;
    }
    if (_canPlan) {
      if (_failures > 0) {
        _plan(timing.retryAfter(_failures));
      } else if (_again) {
        _plan(timing.debounce);
      } else {
        _plan(timing.interval);
      }
    }
    _again = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) onChange?.call(state);
  }

  /// Stops all timers; the scheduler is unusable afterwards.
  void dispose() {
    _cancel();
    _disposed = true;
  }
}
