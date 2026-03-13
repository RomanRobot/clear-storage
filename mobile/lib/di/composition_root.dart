import '../application/cancel_scan_use_case.dart';
import '../application/get_results_use_case.dart';
import '../application/observe_progress_use_case.dart';
import '../application/run_scan_use_case.dart';
import '../domain/tree_aggregator.dart';
import '../infrastructure/android_scanner_adapter.dart';
import '../infrastructure/sqlite_storage.dart';
import '../presentation/scan_controller.dart';

/// Composition root — wires up the full dependency graph for V1.
///
/// Dependency graph:
///   ScanScreen -> ScanController
///   ScanController -> RunScanUseCase, ObserveProgressUseCase,
///                     GetResultsUseCase, CancelScanUseCase
///   RunScanUseCase -> ScannerPort, ScanRepository, EntryRepository,
///                     AggregateRepository, TreeAggregator
///   ObserveProgressUseCase -> ScannerPort
///   GetResultsUseCase -> AggregateRepository
///   CancelScanUseCase -> ScannerPort, ScanRepository
///   ScannerPort -> AndroidScannerAdapter
///   ScanRepository, EntryRepository, AggregateRepository -> SqliteStorage
///
/// iOS adapter swap point: replace [AndroidScannerAdapter] with
/// [IosScannerAdapter] here when building for iOS.
class CompositionRoot {
  CompositionRoot._();

  static Future<ScanController> create() async {
    // Infrastructure
    final storage = await SqliteStorage.open();
    final scanner = AndroidScannerAdapter();
    final aggregator = TreeAggregator();

    // Use cases
    final runScan = RunScanUseCase(
      scanner: scanner,
      scanRepo: storage,
      entryRepo: storage,
      aggregateRepo: storage,
      aggregator: aggregator,
    );
    final observeProgress = ObserveProgressUseCase(scanner: scanner);
    final getResults = GetResultsUseCase(aggregateRepo: storage);
    final cancelScan = CancelScanUseCase(
      scanner: scanner,
      scanRepo: storage,
    );

    // Presentation
    return ScanController(
      runScan: runScan,
      observeProgress: observeProgress,
      getResults: getResults,
      cancelScan: cancelScan,
    );
  }
}
