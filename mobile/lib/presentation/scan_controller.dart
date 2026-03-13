import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../application/cancel_scan_use_case.dart';
import '../application/get_results_use_case.dart';
import '../application/observe_progress_use_case.dart';
import '../application/run_scan_use_case.dart';
import '../domain/directory_node.dart';
import '../domain/scan_progress.dart';

/// UI state sealed hierarchy for [ScanController].
sealed class ScanState {
  const ScanState();
}

class IdleState extends ScanState {
  const IdleState();
}

class ScanningState extends ScanState {
  final ScanProgress progress;
  const ScanningState(this.progress);
}

class CompletedState extends ScanState {
  final List<DirectoryNode> topDirs;
  const CompletedState(this.topDirs);
}

class FailedState extends ScanState {
  final String message;
  const FailedState(this.message);
}

class CancelledState extends ScanState {
  const CancelledState();
}

/// Manages scan lifecycle and exposes UI state to [ScanScreen].
///
/// Depends on all four use cases and acts as the single point of truth for
/// the presentation layer.
class ScanController extends ChangeNotifier {
  final RunScanUseCase _runScan;
  final ObserveProgressUseCase _observeProgress;
  final GetResultsUseCase _getResults;
  final CancelScanUseCase _cancelScan;

  ScanState _state = const IdleState();
  String? _activeSessionId;
  StreamSubscription<ScanProgress>? _scanSub;

  ScanController({
    required RunScanUseCase runScan,
    required ObserveProgressUseCase observeProgress,
    required GetResultsUseCase getResults,
    required CancelScanUseCase cancelScan,
  })  : _runScan = runScan,
        _observeProgress = observeProgress,
        _getResults = getResults,
        _cancelScan = cancelScan;

  ScanState get state => _state;

  /// Starts scanning [rootPath]. No-op if already scanning.
  Future<void> startScan(String rootPath) async {
    if (_state is ScanningState) return;

    final sessionId = const Uuid().v4();
    _activeSessionId = sessionId;
    _setState(ScanningState(ScanProgress.empty));

    _scanSub = _runScan.execute(rootPath, sessionId: sessionId).listen(
      (progress) {
        _setState(ScanningState(progress));
      },
      onDone: () async {
        final results = await _getResults.execute(sessionId);
        _setState(CompletedState(results));
      },
      onError: (Object e) {
        if (_state is! CancelledState) {
          _setState(FailedState(e.toString()));
        }
      },
    );
  }

  /// Cancels the current scan.
  Future<void> cancelScan() async {
    if (_activeSessionId == null) return;
    await _cancelScan.execute(_activeSessionId!);
    await _scanSub?.cancel();
    _scanSub = null;
    _setState(const CancelledState());
  }

  void _setState(ScanState newState) {
    _state = newState;
    notifyListeners();
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    super.dispose();
  }
}
