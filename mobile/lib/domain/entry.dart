/// Represents a single file or directory discovered during a scan.
class Entry {
  final String path;
  final String name;
  final int sizeBytes;
  final bool isDir;
  final String parentPath;

  const Entry({
    required this.path,
    required this.name,
    required this.sizeBytes,
    required this.isDir,
    required this.parentPath,
  });

  factory Entry.fromMap(Map<String, dynamic> map) => Entry(
        path: map['path'] as String,
        name: map['name'] as String,
        sizeBytes: map['size_bytes'] as int,
        isDir: (map['is_dir'] as int) == 1,
        parentPath: map['parent_path'] as String? ?? '',
      );

  Map<String, dynamic> toMap() => {
        'path': path,
        'name': name,
        'size_bytes': sizeBytes,
        'is_dir': isDir ? 1 : 0,
        'parent_path': parentPath,
      };
}
