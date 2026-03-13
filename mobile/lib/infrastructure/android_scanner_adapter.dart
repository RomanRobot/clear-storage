import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import '../domain/entry.dart';
import '../domain/scan_progress.dart';
import '../ports/scanner_port.dart';

/// Android implementation of [ScannerPort].
///
/// Uses a [MethodChannel] to invoke native Kotlin code that walks the file
/// system using Android storage APIs, and an [EventChannel] to stream progress
/// and entry batches back to Dart.
///
/// Android storage permissions required:
///   - READ_EXTERNAL_STORAGE (API ≤ 32) or READ_MEDIA_* (API 33+)
///   - MANAGE_EXTERNAL_STORAGE for full-filesystem traversal (must be granted
///     by the user in Settings → Special app access → All files access).
///
/// iOS adapter placeholder: implement [ScannerPort] in
/// `lib/infrastructure/ios_scanner_adapter.dart` using NSFileManager / POSIX
/// APIs, then swap it in `lib/di/composition_root.dart`.
class AndroidScannerAdapter implements ScannerPort {
  static const _methodChannel =
      MethodChannel('com.example.clearstorage/scanner');
  static const _progressChannel =
      EventChannel('com.example.clearstorage/scanner_progress');
  static const _entryChannel =
      EventChannel('com.example.clearstorage/scanner_entries');

  final _entryController = StreamController<List<Entry>>.broadcast();
  StreamSubscription<dynamic>? _entrySub;
  bool _isScanning = false;

  @override
  bool get isScanning => _isScanning;

  @override
  Stream<List<Entry>> get entryBatches => _entryController.stream;

  @override
  Stream<ScanProgress> startScan({
    required String sessionId,
    required String rootPath,
  }) async* {
    _isScanning = true;

    // Subscribe to entry batches from the native side.
    _entrySub = _entryChannel.receiveBroadcastStream().listen((dynamic raw) {
      if (raw is List) {
        final entries = raw
            .cast<Map<Object?, Object?>>()
            .map((m) => Entry.fromMap(Map<String, dynamic>.fromEntries(
                  m.entries.map((e) => MapEntry(e.key.toString(), e.value)),
                )))
            .toList();
        _entryController.add(entries);
      }
    });

    try {
      await _methodChannel.invokeMethod<void>('startScan', {
        'sessionId': sessionId,
        'rootPath': rootPath,
      });

      await for (final dynamic event
          in _progressChannel.receiveBroadcastStream()) {
        if (event is Map) {
          final m = Map<String, dynamic>.fromEntries(
            event.entries.map((e) => MapEntry(e.key.toString(), e.value)),
          );
          yield ScanProgress(
            scannedFiles: (m['scannedFiles'] as int?) ?? 0,
            scannedDirs: (m['scannedDirs'] as int?) ?? 0,
            totalBytesFound: (m['totalBytesFound'] as int?) ?? 0,
            currentPath: (m['currentPath'] as String?) ?? '',
          );
        }
      }
    } finally {
      _isScanning = false;
      await _entrySub?.cancel();
      _entrySub = null;
    }
  }

  @override
  Future<void> cancelScan(String sessionId) async {
    await _methodChannel.invokeMethod<void>('cancelScan', {
      'sessionId': sessionId,
    });
    _isScanning = false;
  }

  void dispose() {
    _entrySub?.cancel();
    _entryController.close();
  }
}
