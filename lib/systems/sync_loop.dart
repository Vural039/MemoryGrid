import 'package:flutter/foundation.dart';

/// Runs a task that sends waiting data to the server, never twice at once.
///
/// A request during a run repeats the task afterwards, so data added in the
/// meantime is not missed. Errors end the run; the next [run] tries again.
class SyncLoop {
  final Future<void> Function() _task;

  Future<void>? _running;
  bool _runAgain = false;

  SyncLoop(this._task);

  Future<void> run() {
    if (_running != null) {
      _runAgain = true;
      return _running!;
    }
    return _running = _run();
  }

  Future<void> _run() async {
    // Let run() store the future before this can finish
    await null;
    do {
      _runAgain = false;
      try {
        await _task();
      } catch (error) {
        debugPrint('Sync stopped, will be retried: $error');
      }
    } while (_runAgain);
    // Directly after the last check, so no request in between gets lost
    _running = null;
  }
}
