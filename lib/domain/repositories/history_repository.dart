import '../entities/processed_item.dart';

//Presentation and domain layers will depend on this interface,
abstract class HistoryRepository {

  // Stream of all items ordered by newest first
  Stream<List<ProcessedItem>> watchAll();

  // Synchronously fetch all items
  Future<List<ProcessedItem>> getAll();

  // Fetch a single item by id
  Future<ProcessedItem?> getById(String id);

  // Insert or update an item
  Future<void> upsert(ProcessedItem item);

  // Delete an item
  Future<void> delete(String id);

  // Clear all history (for debug/settings)
  Future<void> clear();
}

