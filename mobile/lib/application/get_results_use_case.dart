import '../domain/directory_node.dart';
import '../ports/aggregate_repository.dart';

/// Retrieves the aggregated directory results for a completed scan.
class GetResultsUseCase {
  final AggregateRepository _aggregateRepo;

  GetResultsUseCase({required AggregateRepository aggregateRepo})
      : _aggregateRepo = aggregateRepo;

  Future<List<DirectoryNode>> execute(String sessionId, {int limit = 20}) =>
      _aggregateRepo.getTopDirs(sessionId, limit: limit);
}
