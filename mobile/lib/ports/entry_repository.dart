import '../domain/entry.dart';

/// Port for persisting and retrieving [Entry] records.
abstract interface class EntryRepository {
  Future<void> insertEntries(String sessionId, List<Entry> entries);
  Future<List<Entry>> getEntriesForSession(String sessionId);
  Future<void> deleteEntriesForSession(String sessionId);
}
