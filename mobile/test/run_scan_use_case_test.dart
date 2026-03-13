import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:clear_storage/application/run_scan_use_case.dart';
import 'package:clear_storage/domain/directory_node.dart';
import 'package:clear_storage/domain/entry.dart';
import 'package:clear_storage/domain/scan_progress.dart';
import 'package:clear_storage/domain/scan_session.dart';
import 'package:clear_storage/domain/tree_aggregator.dart';
import 'package:clear_storage/ports/aggregate_repository.dart';
import 'package:clear_storage/ports/entry_repository.dart';
import 'package:clear_storage/ports/scan_repository.dart';
import 'package:clear_storage/ports/scanner_port.dart';

// ── Mocks ────────────────────────────────────────────────────────────────────

class MockScannerPort extends Mock implements ScannerPort {}
class MockScanRepository extends Mock implements ScanRepository {}
class MockEntryRepository extends Mock implements EntryRepository {}
class MockAggregateRepository extends Mock implements AggregateRepository {}

// ── Fakes ────────────────────────────────────────────────────────────────────

class FakeScanSession extends Fake implements ScanSession {}
class FakeDirectoryNode extends Fake implements DirectoryNode {}

void main() {
  setUpAll(() {
    registerFallbackValue(FakeScanSession());
    registerFallbackValue(FakeDirectoryNode());
    registerFallbackValue(<DirectoryNode>[]);
    registerFallbackValue(<Entry>[]);
  });

  late MockScannerPort scanner;
  late MockScanRepository scanRepo;
  late MockEntryRepository entryRepo;
  late MockAggregateRepository aggregateRepo;
  late TreeAggregator aggregator;
  late RunScanUseCase useCase;

  setUp(() {
    scanner = MockScannerPort();
    scanRepo = MockScanRepository();
    entryRepo = MockEntryRepository();
    aggregateRepo = MockAggregateRepository();
    aggregator = TreeAggregator();

    useCase = RunScanUseCase(
      scanner: scanner,
      scanRepo: scanRepo,
      entryRepo: entryRepo,
      aggregateRepo: aggregateRepo,
      aggregator: aggregator,
    );
  });

  test('RunScanUseCase inserts session and persists aggregates on completion',
      () async {
    const rootPath = '/root';

    // Scanner emits one progress event then closes.
    when(() => scanner.startScan(
          sessionId: any(named: 'sessionId'),
          rootPath: any(named: 'rootPath'),
        )).thenAnswer((_) => Stream.fromIterable([
          const ScanProgress(
            scannedFiles: 1,
            scannedDirs: 1,
            totalBytesFound: 100,
            currentPath: '/root',
          ),
        ]));

    when(() => scanner.entryBatches)
        .thenAnswer((_) => const Stream.empty());

    when(() => scanRepo.insertSession(any())).thenAnswer((_) async {});
    when(() => scanRepo.updateSession(any())).thenAnswer((_) async {});
    when(() => entryRepo.insertEntries(any(), any())).thenAnswer((_) async {});
    when(() => entryRepo.getEntriesForSession(any()))
        .thenAnswer((_) async => []);
    when(() => aggregateRepo.upsertAggregates(any(), any()))
        .thenAnswer((_) async {});
    when(() => aggregateRepo.deleteAggregatesForSession(any()))
        .thenAnswer((_) async {});

    final events = await useCase.execute(rootPath).toList();

    // One progress event was emitted.
    expect(events.length, equals(1));
    expect(events.first.scannedFiles, equals(1));

    // Session was inserted once.
    verify(() => scanRepo.insertSession(any())).called(1);
    // Session was updated to 'completed'.
    verify(() => scanRepo.updateSession(any())).called(1);
    // Aggregates were persisted.
    verify(() => aggregateRepo.upsertAggregates(any(), any())).called(1);
  });

  test('RunScanUseCase marks session as failed on scanner error', () async {
    when(() => scanner.startScan(
          sessionId: any(named: 'sessionId'),
          rootPath: any(named: 'rootPath'),
        )).thenAnswer((_) => Stream.error(Exception('permission denied')));

    when(() => scanner.entryBatches)
        .thenAnswer((_) => const Stream.empty());

    when(() => scanRepo.insertSession(any())).thenAnswer((_) async {});
    when(() => scanRepo.updateSession(any())).thenAnswer((_) async {});
    when(() => entryRepo.insertEntries(any(), any())).thenAnswer((_) async {});

    await expectLater(
      useCase.execute('/root'),
      emitsError(isA<Exception>()),
    );

    verify(() => scanRepo.updateSession(
          any(
            that: predicate<ScanSession>(
              (s) => s.status == 'failed',
              'has failed status',
            ),
          ),
        )).called(1);
  });
}
