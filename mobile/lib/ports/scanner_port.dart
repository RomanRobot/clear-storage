import '../domain/entry.dart';
import '../domain/scan_progress.dart';

/// Port (interface) for file system scanning.
///
/// The Android implementation is [AndroidScannerAdapter].
/// iOS adapter placeholder: create [IosScannerAdapter] implementing this same
/// interface in `lib/infrastructure/ios_scanner_adapter.dart` and swap it in
/// `lib/di/composition_root.dart` when building for iOS.
abstract interface class ScannerPort {
  /// Starts a scan from [rootPath] with the given [sessionId].
  /// Emits [ScanProgress] updates until the scan completes or is cancelled.
  Stream<ScanProgress> startScan({
    required String sessionId,
    required String rootPath,
  });

  /// Streams [Entry] batches as they are discovered.
  Stream<List<Entry>> get entryBatches;

  /// Cancels the current scan identified by [sessionId].
  Future<void> cancelScan(String sessionId);

  /// Whether a scan is currently active.
  bool get isScanning;
}
