import 'package:hive_flutter/hive_flutter.dart';
import '../models/processed_item_model.dart';
import '../../domain/entities/processed_item.dart';

// Keys for Hive storage
class HistoryStorageKeys {
  static const String boxName = 'processed_items';
}

// Hive operations for history
class HistoryLocalDataSource {
  HistoryLocalDataSource(this._box);

  final Box<Map<dynamic, dynamic>> _box;

  // Save or update an item
  Future<void> save(ProcessedItem item) async {
    final model = ProcessedItemModel.fromEntity(item);
    await _box.put(item.id, model.toMap());
  }

  // Delete an item by id
  Future<void> delete(String id) async {
    await _box.delete(id);
  }

  // Clear all items
  Future<void> clear() async {
    await _box.clear();
  }

  // Get a single item by id
  ProcessedItem? getById(String id) {
    final raw = _box.get(id);
    if (raw == null) return null;
    return ProcessedItemModel.fromMap(raw).toEntity();
  }

  /// One event per change to the stored items.
  Stream<void> watch() => _box.watch().map((_) {});

  // Get all items sorted by newest first
  List<ProcessedItem> getAllItems() {
    return _box.values
        .map((map) => ProcessedItemModel.fromMap(map).toEntity())
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }
}
