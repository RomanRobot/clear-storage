import '../domain/scan_session.dart';

/// Port for persisting and retrieving [ScanSession] records.
abstract interface class ScanRepository {
  Future<void> insertSession(ScanSession session);
  Future<void> updateSession(ScanSession session);
  Future<ScanSession?> getSession(String id);
  Future<List<ScanSession>> getAllSessions();
}
