import 'directory_node.dart';
import 'entry.dart';

/// Aggregates a flat list of [Entry] objects into a [DirectoryNode] tree and
/// computes rolled-up directory sizes.
///
/// TODO: Replace Dart implementation with Go binding via dart:ffi / gomobile
///       once the platform binding layer is wired up. The interface boundary is
///       [aggregate] / [topNDirs] — swap body only.
class TreeAggregator {
  /// Builds a directory tree from [entries] rooted at [rootPath].
  DirectoryNode aggregate(List<Entry> entries, String rootPath) {
    final nodes = <String, _MutableNode>{};

    // Ensure root node exists.
    nodes[rootPath] = _MutableNode(path: rootPath, name: _base(rootPath));

    // Create nodes for all directory entries.
    for (final e in entries) {
      if (e.isDir) {
        nodes.putIfAbsent(
            e.path, () => _MutableNode(path: e.path, name: e.name));
      }
    }

    // Link children to parents and accumulate file sizes.
    for (final e in entries) {
      final parentPath = _resolveParent(e.parentPath, rootPath);

      // Skip self-reference (root with no parent).
      if (e.isDir && e.path == parentPath) continue;

      final parent = nodes.putIfAbsent(
          parentPath, () => _MutableNode(path: parentPath, name: _base(parentPath)));

      if (e.isDir) {
        final child = nodes[e.path]!;
        if (!parent.children.any((c) => c.path == e.path)) {
          parent.children.add(child);
        }
      } else {
        parent.size += e.sizeBytes;
      }
    }

    // Roll up child sizes bottom-up.
    _rollUp(nodes[rootPath]!);

    return _toNode(nodes[rootPath]!);
  }

  /// Returns the top [n] [DirectoryNode]s by total size from [root].
  List<DirectoryNode> topNDirs(DirectoryNode root, int n) {
    if (n <= 0) return [];
    final all = <DirectoryNode>[];
    _collectAll(root, all);
    all.sort((a, b) => b.totalSize.compareTo(a.totalSize));
    return all.take(n).toList();
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  int _rollUp(_MutableNode node) {
    // Iterative post-order traversal to avoid stack overflow on deep trees.
    // Two-pass approach: collect all nodes in DFS order, then process leaves first.
    final postOrder = <_MutableNode>[];
    final visited = <String>{};

    final dfsStack = <_MutableNode>[node];
    while (dfsStack.isNotEmpty) {
      final n = dfsStack.removeLast();
      if (visited.contains(n.path)) continue;
      visited.add(n.path);
      postOrder.add(n);
      for (final child in n.children) {
        if (!visited.contains(child.path)) {
          dfsStack.add(child);
        }
      }
    }

    // Process in reverse (leaves first).
    for (var i = postOrder.length - 1; i >= 0; i--) {
      final n = postOrder[i];
      for (final child in n.children) {
        n.size += child.size;
      }
    }

    return node.size;
  }

  void _collectAll(DirectoryNode node, List<DirectoryNode> out) {
    out.add(node);
    for (final child in node.children) {
      _collectAll(child, out);
    }
  }

  DirectoryNode _toNode(_MutableNode n) => DirectoryNode(
        path: n.path,
        name: n.name,
        totalSize: n.size,
        children: n.children.map(_toNode).toList(),
      );

  String _resolveParent(String parentPath, String rootPath) =>
      parentPath.isEmpty ? rootPath : parentPath;

  String _base(String path) {
    if (path.isEmpty) return '.';
    final trimmed = path.endsWith('/') && path.length > 1
        ? path.substring(0, path.length - 1)
        : path;
    final idx = trimmed.lastIndexOf('/');
    return idx < 0 ? trimmed : trimmed.substring(idx + 1);
  }
}

class _MutableNode {
  final String path;
  final String name;
  int size = 0;
  final List<_MutableNode> children = [];

  _MutableNode({required this.path, required this.name});
}
