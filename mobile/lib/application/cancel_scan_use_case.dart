import '../ports/scan_repository.dart';
import '../ports/scanner_port.dart';

/// Cancels an in-progress scan and marks the session as cancelled.
class CancelScanUseCase {
  final ScannerPort _scanner;
  final ScanRepository _scanRepo;

  CancelScanUseCase({
    required ScannerPort scanner,
    required ScanRepository scanRepo,
  })  : _scanner = scanner,
        _scanRepo = scanRepo;

  Future<void> execute(String sessionId) async {
    await _scanner.cancelScan(sessionId);
    final session = await _scanRepo.getSession(sessionId);
    if (session != null) {
      await _scanRepo.updateSession(
        session.copyWith(status: 'cancelled', completedAt: DateTime.now()),
      );
    }
  }
}
