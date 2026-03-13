/// Represents an aggregated directory node with total rolled-up size.
class DirectoryNode {
  final String path;
  final String name;
  final int totalSize;
  final List<DirectoryNode> children;

  const DirectoryNode({
    required this.path,
    required this.name,
    required this.totalSize,
    this.children = const [],
  });

  factory DirectoryNode.fromMap(Map<String, dynamic> map) => DirectoryNode(
        path: map['path'] as String,
        name: map['name'] as String,
        totalSize: map['total_size'] as int,
      );

  Map<String, dynamic> toMap() => {
        'path': path,
        'name': name,
        'total_size': totalSize,
      };
}
