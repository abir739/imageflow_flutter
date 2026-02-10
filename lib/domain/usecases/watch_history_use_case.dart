import '../entities/processed_item.dart';
import '../repositories/history_repository.dart';

// Show all processed items.
class WatchHistoryUseCase {
  const WatchHistoryUseCase(this._repository);

  final HistoryRepository _repository;

  Stream<List<ProcessedItem>> call() => _repository.watchAll();
}

