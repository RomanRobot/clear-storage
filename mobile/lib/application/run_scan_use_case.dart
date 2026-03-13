import 'dart:async';
import 'package:uuid/uuid.dart';
import '../domain/scan_progress.dart';
import '../domain/scan_session.dart';
import '../domain/tree_aggregator.dart';
import '../ports/aggregate_repository.dart';
import '../ports/entry_repository.dart';
import '../ports/scan_repository.dart';
import '../ports/scanner_port.dart';

/// Orchestrates a full scan: starts the scanner, persists entries, aggregates
/// directory sizes, and persists aggregates.
class RunScanUseCase {
  final ScannerPort _scanner;
  final ScanRepository _scanRepo;
  final EntryRepository _entryRepo;
  final AggregateRepository _aggregateRepo;
  final TreeAggregator _aggregator;

  RunScanUseCase({
    required ScannerPort scanner,
    required ScanRepository scanRepo,
    required EntryRepository entryRepo,
    required AggregateRepository aggregateRepo,
    required TreeAggregator aggregator,
  })  : _scanner = scanner,
        _scanRepo = scanRepo,
        _entryRepo = entryRepo,
        _aggregateRepo = aggregateRepo,
        _aggregator = aggregator;

  /// Starts a scan of [rootPath] and returns a stream of [ScanProgress].
  /// Caller may supply a [sessionId]; if omitted, one is generated automatically.
  /// Use [sessionId] to cancel via [CancelScanUseCase].
  Stream<ScanProgress> execute(String rootPath, {String? sessionId}) async* {
    final id = sessionId ?? const Uuid().v4();
    final session = ScanSession(
      id: id,
      startedAt: DateTime.now(),
      status: 'running',
      rootPath: rootPath,
    );

    await _scanRepo.insertSession(session);

    // Collect entries in the background.
    final entrySub = _scanner.entryBatches.listen((batch) async {
      await _entryRepo.insertEntries(id, batch);
    });

    try {
      await for (final progress in _scanner.startScan(
        sessionId: id,
        rootPath: rootPath,
      )) {
        yield progress;
      }

      // Scan completed — aggregate and persist results.
      await entrySub.cancel();
      final entries = await _entryRepo.getEntriesForSession(id);
      final tree = _aggregator.aggregate(entries, rootPath);
      final topDirs = _aggregator.topNDirs(tree, 50);
      await _aggregateRepo.upsertAggregates(id, topDirs);

      await _scanRepo.updateSession(
        session.copyWith(status: 'completed', completedAt: DateTime.now()),
      );
    } catch (e) {
      await entrySub.cancel();
      await _scanRepo.updateSession(
        session.copyWith(status: 'failed', completedAt: DateTime.now()),
      );
      rethrow;
    }
  }
}
