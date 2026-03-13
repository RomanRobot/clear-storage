import 'package:flutter_test/flutter_test.dart';
import 'package:clear_storage/domain/entry.dart';
import 'package:clear_storage/domain/tree_aggregator.dart';

void main() {
  late TreeAggregator aggregator;

  setUp(() {
    aggregator = TreeAggregator();
  });

  // Helper that builds the standard test tree:
  //   /root/
  //     a/  (file1=50, file2=50  → 100)
  //     b/  (file3=300           → 300)
  //     top.txt (10)
  List<Entry> buildEntries() => [
        const Entry(
            path: '/root', name: 'root', isDir: true, sizeBytes: 0, parentPath: ''),
        const Entry(
            path: '/root/a', name: 'a', isDir: true, sizeBytes: 0, parentPath: '/root'),
        const Entry(
            path: '/root/b', name: 'b', isDir: true, sizeBytes: 0, parentPath: '/root'),
        const Entry(
            path: '/root/a/file1.txt',
            name: 'file1.txt',
            isDir: false,
            sizeBytes: 50,
            parentPath: '/root/a'),
        const Entry(
            path: '/root/a/file2.txt',
            name: 'file2.txt',
            isDir: false,
            sizeBytes: 50,
            parentPath: '/root/a'),
        const Entry(
            path: '/root/b/file3.txt',
            name: 'file3.txt',
            isDir: false,
            sizeBytes: 300,
            parentPath: '/root/b'),
        const Entry(
            path: '/root/top.txt',
            name: 'top.txt',
            isDir: false,
            sizeBytes: 10,
            parentPath: '/root'),
      ];

  group('TreeAggregator.aggregate', () {
    test('root total size equals sum of all files', () {
      final tree = aggregator.aggregate(buildEntries(), '/root');
      expect(tree.totalSize, equals(410));
    });

    test('child directory sizes are correct', () {
      final tree = aggregator.aggregate(buildEntries(), '/root');
      final a = tree.children.firstWhere((c) => c.name == 'a');
      final b = tree.children.firstWhere((c) => c.name == 'b');
      expect(a.totalSize, equals(100));
      expect(b.totalSize, equals(300));
    });

    test('empty entry list produces zero-size root', () {
      final tree = aggregator.aggregate([], '/empty');
      expect(tree.totalSize, equals(0));
    });
  });

  group('TreeAggregator.topNDirs', () {
    test('returns correct number of dirs', () {
      final tree = aggregator.aggregate(buildEntries(), '/root');
      final top = aggregator.topNDirs(tree, 2);
      expect(top.length, equals(2));
    });

    test('dirs are sorted by total size descending', () {
      final tree = aggregator.aggregate(buildEntries(), '/root');
      final top = aggregator.topNDirs(tree, 3);
      // root=410, b=300, a=100
      expect(top[0].path, equals('/root'));
      expect(top[1].path, equals('/root/b'));
      expect(top[2].path, equals('/root/a'));
    });

    test('limit exceeding total dirs returns all dirs', () {
      final tree = aggregator.aggregate(buildEntries(), '/root');
      final top = aggregator.topNDirs(tree, 100);
      expect(top.length, equals(3));
    });

    test('zero limit returns empty list', () {
      final tree = aggregator.aggregate(buildEntries(), '/root');
      final top = aggregator.topNDirs(tree, 0);
      expect(top, isEmpty);
    });
  });
}
