import '../entities/processed_item.dart';

// Repository for processing history operations.
abstract class HistoryRepository {
  // Get all items ordered by newest first.
  Future<List<ProcessedItem>> getAll();

  // Get a single item by id.
  Future<ProcessedItem?> getById(String id);

  // Save or update an item.
  Future<void> save(ProcessedItem item);

  // Delete an item.
  Future<void> delete(String id);

  // Clear all history.
  Future<void> clear();

  /// Emits after every change (save, delete, clear), so lists stay current
  /// whichever screen made the change.
  Stream<void> watch();
}
