/// Represents a scan session's metadata.
class ScanSession {
  final String id;
  final DateTime startedAt;
  final DateTime? completedAt;
  final String status; // 'running' | 'completed' | 'cancelled' | 'failed'
  final String rootPath;

  const ScanSession({
    required this.id,
    required this.startedAt,
    this.completedAt,
    required this.status,
    required this.rootPath,
  });

  ScanSession copyWith({
    String? status,
    DateTime? completedAt,
  }) =>
      ScanSession(
        id: id,
        startedAt: startedAt,
        completedAt: completedAt ?? this.completedAt,
        status: status ?? this.status,
        rootPath: rootPath,
      );

  factory ScanSession.fromMap(Map<String, dynamic> map) => ScanSession(
        id: map['id'] as String,
        startedAt: DateTime.parse(map['started_at'] as String),
        completedAt: map['completed_at'] != null
            ? DateTime.parse(map['completed_at'] as String)
            : null,
        status: map['status'] as String,
        rootPath: map['root_path'] as String,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'started_at': startedAt.toIso8601String(),
        'completed_at': completedAt?.toIso8601String(),
        'status': status,
        'root_path': rootPath,
      };
}
