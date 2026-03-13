import 'package:sqflite/sqflite.dart';
import '../domain/directory_node.dart';
import '../domain/entry.dart';
import '../domain/scan_session.dart';
import '../ports/aggregate_repository.dart';
import '../ports/entry_repository.dart';
import '../ports/scan_repository.dart';

/// Single SQLite-backed storage class that implements all three repository
/// interfaces for V1 simplicity.
///
/// Schema:
///   scan_sessions    — scan metadata
///   entries          — raw file/dir entries per session
///   directory_aggregates — rolled-up directory sizes per session
class SqliteStorage
    implements ScanRepository, EntryRepository, AggregateRepository {
  final Database _db;

  SqliteStorage._(this._db);

  /// Opens (or creates) the database and runs migrations.
  static Future<SqliteStorage> open({String name = 'clear_storage.db'}) async {
    final db = await openDatabase(
      name,
      version: 1,
      onCreate: _onCreate,
    );
    return SqliteStorage._(db);
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE scan_sessions (
        id          TEXT PRIMARY KEY,
        started_at  TEXT NOT NULL,
        completed_at TEXT,
        status      TEXT NOT NULL,
        root_path   TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE entries (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id  TEXT NOT NULL,
        path        TEXT NOT NULL,
        name        TEXT NOT NULL,
        size_bytes  INTEGER NOT NULL DEFAULT 0,
        is_dir      INTEGER NOT NULL DEFAULT 0,
        parent_path TEXT NOT NULL DEFAULT '',
        FOREIGN KEY (session_id) REFERENCES scan_sessions(id)
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_entries_session ON entries(session_id)
    ''');

    await db.execute('''
      CREATE TABLE directory_aggregates (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id  TEXT NOT NULL,
        path        TEXT NOT NULL,
        name        TEXT NOT NULL,
        total_size  INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (session_id) REFERENCES scan_sessions(id)
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_aggregates_session ON directory_aggregates(session_id)
    ''');
  }

  // ── ScanRepository ────────────────────────────────────────────────────────

  @override
  Future<void> insertSession(ScanSession session) async {
    await _db.insert(
      'scan_sessions',
      session.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> updateSession(ScanSession session) async {
    await _db.update(
      'scan_sessions',
      session.toMap(),
      where: 'id = ?',
      whereArgs: [session.id],
    );
  }

  @override
  Future<ScanSession?> getSession(String id) async {
    final rows = await _db.query(
      'scan_sessions',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return ScanSession.fromMap(rows.first);
  }

  @override
  Future<List<ScanSession>> getAllSessions() async {
    final rows =
        await _db.query('scan_sessions', orderBy: 'started_at DESC');
    return rows.map(ScanSession.fromMap).toList();
  }

  // ── EntryRepository ───────────────────────────────────────────────────────

  @override
  Future<void> insertEntries(String sessionId, List<Entry> entries) async {
    final batch = _db.batch();
    for (final e in entries) {
      batch.insert('entries', {'session_id': sessionId, ...e.toMap()});
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<List<Entry>> getEntriesForSession(String sessionId) async {
    final rows = await _db.query(
      'entries',
      where: 'session_id = ?',
      whereArgs: [sessionId],
    );
    return rows.map(Entry.fromMap).toList();
  }

  @override
  Future<void> deleteEntriesForSession(String sessionId) async {
    await _db.delete(
      'entries',
      where: 'session_id = ?',
      whereArgs: [sessionId],
    );
  }

  // ── AggregateRepository ───────────────────────────────────────────────────

  @override
  Future<void> upsertAggregates(
      String sessionId, List<DirectoryNode> nodes) async {
    // Remove old aggregates for this session first.
    await deleteAggregatesForSession(sessionId);
    final batch = _db.batch();
    for (final n in nodes) {
      batch.insert('directory_aggregates', {
        'session_id': sessionId,
        ...n.toMap(),
      });
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<List<DirectoryNode>> getTopDirs(String sessionId,
      {int limit = 20}) async {
    final rows = await _db.query(
      'directory_aggregates',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'total_size DESC',
      limit: limit,
    );
    return rows.map(DirectoryNode.fromMap).toList();
  }

  @override
  Future<void> deleteAggregatesForSession(String sessionId) async {
    await _db.delete(
      'directory_aggregates',
      where: 'session_id = ?',
      whereArgs: [sessionId],
    );
  }

  Future<void> close() => _db.close();
}
