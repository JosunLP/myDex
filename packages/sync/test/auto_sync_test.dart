import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:mydex_sync/mydex_sync.dart';
import 'package:test/test.dart';

/// A sync run that can be held open and given an outcome.
class FakeRun {
  final outcomes = <SyncRunOutcome>[];
  int calls = 0;
  int concurrent = 0;
  int maxConcurrent = 0;
  Duration duration = Duration.zero;

  Future<SyncRunOutcome> call() async {
    calls++;
    concurrent++;
    if (concurrent > maxConcurrent) maxConcurrent = concurrent;
    try {
      if (duration > Duration.zero) await Future<void>.delayed(duration);
      return outcomes.isEmpty ? SyncRunOutcome.success : outcomes.removeAt(0);
    } finally {
      concurrent--;
    }
  }
}

const timing = AutoSyncTiming(
  debounce: Duration(seconds: 5),
  interval: Duration(seconds: 60),
  retryBase: Duration(seconds: 15),
  retryMax: Duration(minutes: 2),
);

void main() {
  test('is off by default and starts nothing by itself', () {
    fakeAsync((async) {
      final run = FakeRun();
      final s = AutoSyncScheduler(run: run.call, timing: timing);
      s
        ..localChange()
        ..foreground();
      async.elapse(const Duration(minutes: 10));
      expect(run.calls, 0);
      expect(s.state.enabled, isFalse);
      s.dispose();
    });
  });

  test('enabling syncs at once and then polls on the interval', () {
    fakeAsync((async) {
      final run = FakeRun();
      final s = AutoSyncScheduler(run: run.call, timing: timing)
        ..setEnabled(true);
      async.elapse(Duration.zero);
      expect(run.calls, 1);
      // Nothing changed locally – it still asks the server every interval.
      async.elapse(const Duration(seconds: 59));
      expect(run.calls, 1);
      async.elapse(const Duration(seconds: 1));
      expect(run.calls, 2);
      async.elapse(const Duration(seconds: 120));
      expect(run.calls, 4);
      s.dispose();
    });
  });

  test('bundles quick local changes into one run', () {
    fakeAsync((async) {
      final run = FakeRun();
      final s = AutoSyncScheduler(run: run.call, timing: timing)
        ..setEnabled(true);
      async.elapse(Duration.zero);
      expect(run.calls, 1);
      for (var i = 0; i < 10; i++) {
        s.localChange();
        async.elapse(const Duration(milliseconds: 300));
      }
      // Debounce counts from the first change; later ones do not delay it.
      async.elapse(const Duration(seconds: 2));
      expect(run.calls, 2);
      async.elapse(const Duration(seconds: 10));
      expect(run.calls, 2);
      s.dispose();
    });
  });

  test('never runs twice at once; triggers during a run lead to one '
      'follow-up', () {
    fakeAsync((async) {
      final run = FakeRun()..duration = const Duration(seconds: 3);
      final s = AutoSyncScheduler(run: run.call, timing: timing)
        ..setEnabled(true);
      async.elapse(Duration.zero);
      expect(s.state.running, isTrue);
      // Manual and automatic triggers while the run is going.
      final manual = s.runNow();
      s
        ..localChange()
        ..localChange()
        ..foreground();
      async.elapse(const Duration(seconds: 3));
      expect(run.calls, 1);
      var done = false;
      unawaited(manual.then((_) => done = true));
      async.elapse(Duration.zero);
      expect(done, isTrue);
      // One follow-up for everything that came in meanwhile.
      async.elapse(timing.debounce + const Duration(seconds: 3));
      expect(run.calls, 2);
      expect(run.maxConcurrent, 1);
      s.dispose();
    });
  });

  test('waits longer after each transient failure, up to the maximum', () {
    fakeAsync((async) {
      final run = FakeRun()
        ..outcomes.addAll(List.filled(5, SyncRunOutcome.transient));
      final s = AutoSyncScheduler(run: run.call, timing: timing)
        ..setEnabled(true);
      async.elapse(Duration.zero);
      expect(run.calls, 1);
      expect(s.state.failures, 1);
      expect(s.state.nextRun, const Duration(seconds: 15));
      async.elapse(const Duration(seconds: 15));
      expect(run.calls, 2);
      expect(s.state.nextRun, const Duration(seconds: 30));
      async.elapse(const Duration(seconds: 30));
      expect(run.calls, 3);
      expect(s.state.nextRun, const Duration(seconds: 60));
      async.elapse(const Duration(seconds: 60));
      expect(run.calls, 4);
      expect(s.state.nextRun, const Duration(minutes: 2));
      async.elapse(const Duration(minutes: 2));
      expect(run.calls, 5);
      // Capped.
      expect(s.state.nextRun, const Duration(minutes: 2));
      // Local changes do not shorten the back-off.
      s.localChange();
      async.elapse(const Duration(seconds: 30));
      expect(run.calls, 5);
      async.elapse(const Duration(seconds: 90));
      expect(run.calls, 6);
      // Success resets to the regular interval.
      expect(s.state.failures, 0);
      expect(s.state.nextRun, timing.interval);
      s.dispose();
    });
  });

  test('a restored connection retries at once', () {
    fakeAsync((async) {
      final run = FakeRun()..outcomes.add(SyncRunOutcome.transient);
      final s = AutoSyncScheduler(run: run.call, timing: timing)
        ..setEnabled(true);
      async.elapse(Duration.zero);
      expect(s.state.failures, 1);
      s.connectivityRestored();
      async.elapse(Duration.zero);
      expect(run.calls, 2);
      expect(s.state.failures, 0);
      s.dispose();
    });
  });

  test('pauses after an error that needs the user, until resumed', () {
    fakeAsync((async) {
      final run = FakeRun()..outcomes.add(SyncRunOutcome.needsAttention);
      final s = AutoSyncScheduler(run: run.call, timing: timing)
        ..setEnabled(true);
      async.elapse(Duration.zero);
      expect(s.state.paused, isTrue);
      s
        ..localChange()
        ..foreground()
        ..connectivityRestored();
      async.elapse(const Duration(hours: 1));
      expect(run.calls, 1);
      // "Sync now" still works while paused.
      unawaited(s.runNow());
      async.elapse(Duration.zero);
      expect(run.calls, 2);
      expect(s.state.paused, isFalse);
      async.elapse(timing.interval);
      expect(run.calls, 3);
      s.dispose();
    });
  });

  test('resume() restarts after a pause', () {
    fakeAsync((async) {
      final run = FakeRun()..outcomes.add(SyncRunOutcome.needsAttention);
      final s = AutoSyncScheduler(run: run.call, timing: timing)
        ..setEnabled(true);
      async.elapse(Duration.zero);
      expect(s.state.paused, isTrue);
      s.resume();
      async.elapse(Duration.zero);
      expect(run.calls, 2);
      expect(s.state.paused, isFalse);
      s.dispose();
    });
  });

  test('no polling in the background; syncs on returning', () {
    fakeAsync((async) {
      final run = FakeRun();
      final s = AutoSyncScheduler(run: run.call, timing: timing)
        ..setEnabled(true);
      async.elapse(Duration.zero);
      s.background();
      async.elapse(const Duration(minutes: 10));
      expect(run.calls, 1);
      s.foreground();
      async.elapse(Duration.zero);
      expect(run.calls, 2);
      s.dispose();
    });
  });

  test('disabling stops automatic runs; runNow keeps working', () {
    fakeAsync((async) {
      final run = FakeRun();
      final s = AutoSyncScheduler(run: run.call, timing: timing)
        ..setEnabled(true);
      async.elapse(Duration.zero);
      s
        ..localChange()
        ..setEnabled(false);
      expect(s.state.nextRun, isNull);
      async.elapse(const Duration(minutes: 10));
      expect(run.calls, 1);
      s
        ..localChange()
        ..foreground()
        ..connectivityRestored();
      async.elapse(const Duration(minutes: 10));
      expect(run.calls, 1);
      unawaited(s.runNow());
      async.elapse(Duration.zero);
      expect(run.calls, 2);
      // Still off after a manual run.
      async.elapse(const Duration(minutes: 10));
      expect(run.calls, 2);
      s.dispose();
    });
  });

  test('disabling during a run plans nothing afterwards', () {
    fakeAsync((async) {
      final run = FakeRun()..duration = const Duration(seconds: 2);
      final s = AutoSyncScheduler(run: run.call, timing: timing)
        ..setEnabled(true);
      async.elapse(Duration.zero);
      s
        ..localChange()
        ..setEnabled(false);
      async.elapse(const Duration(minutes: 5));
      expect(run.calls, 1);
      expect(s.state.nextRun, isNull);
      s.dispose();
    });
  });

  test('a throwing run counts as a transient failure', () {
    fakeAsync((async) {
      var calls = 0;
      final s = AutoSyncScheduler(
        run: () async {
          calls++;
          throw StateError('boom');
        },
        timing: timing,
      )..setEnabled(true);
      async.elapse(Duration.zero);
      expect(calls, 1);
      expect(s.state.failures, 1);
      async.elapse(timing.retryBase);
      expect(calls, 2);
      s.dispose();
    });
  });

  test('error codes map to outcomes', () {
    expect(classifySyncError(null), SyncRunOutcome.success);
    expect(classifySyncError('network'), SyncRunOutcome.transient);
    expect(classifySyncError('server'), SyncRunOutcome.transient);
    expect(classifySyncError('unauthorized'), SyncRunOutcome.needsAttention);
    expect(classifySyncError('wrongPassphrase'), SyncRunOutcome.needsAttention);
  });

  test('idle waits for a running run; disabling starts nothing new', () {
    fakeAsync((async) {
      final run = FakeRun()..duration = const Duration(seconds: 3);
      final s = AutoSyncScheduler(run: run.call, timing: timing)
        ..setEnabled(true);
      async.elapse(const Duration(seconds: 1));
      expect(s.state.running, isTrue);
      var idle = false;
      s.setEnabled(false);
      unawaited(s.idle.then((_) => idle = true));
      async.elapse(const Duration(seconds: 1));
      expect(idle, isFalse);
      async.elapse(const Duration(seconds: 2));
      expect(idle, isTrue);
      async.elapse(const Duration(minutes: 5));
      expect(run.calls, 1);
      s.dispose();
    });
  });

  test('a planned retry carries its wall-clock time', () {
    fakeAsync((async) {
      final run = FakeRun()..outcomes.add(SyncRunOutcome.transient);
      final s = AutoSyncScheduler(run: run.call, timing: timing)
        ..setEnabled(true);
      async.flushMicrotasks();
      async.elapse(Duration.zero);
      expect(s.state.failures, 1);
      expect(s.state.nextRun, const Duration(seconds: 15));
      expect(s.state.nextRunAt, isNotNull);
      s.dispose();
      expect(s.state.nextRunAt, isNull);
    });
  });
}
