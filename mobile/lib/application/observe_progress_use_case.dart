import '../domain/scan_progress.dart';
import '../ports/scanner_port.dart';

/// Exposes the live progress stream from the scanner.
class ObserveProgressUseCase {
  final ScannerPort _scanner;

  ObserveProgressUseCase({required ScannerPort scanner}) : _scanner = scanner;

  /// Returns the active scan's progress stream.
  /// Clients should subscribe before calling [RunScanUseCase.execute].
  Stream<ScanProgress> execute({
    required String sessionId,
    required String rootPath,
  }) =>
      _scanner.startScan(sessionId: sessionId, rootPath: rootPath);
}
