import '../domain/directory_node.dart';

/// Port for persisting and retrieving aggregated directory data.
abstract interface class AggregateRepository {
  Future<void> upsertAggregates(String sessionId, List<DirectoryNode> nodes);
  Future<List<DirectoryNode>> getTopDirs(String sessionId, {int limit = 20});
  Future<void> deleteAggregatesForSession(String sessionId);
}
