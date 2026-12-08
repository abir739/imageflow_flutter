import 'dart:async';

import 'package:image_flow/domain/entities/processed_item.dart';
import 'package:image_flow/domain/repositories/history_repository.dart';

/// In-memory history, so the app starts without Hive or plugins.
class FakeHistoryRepository implements HistoryRepository {
  final items = <String, ProcessedItem>{};
  final _changes = StreamController<void>.broadcast();

  @override
  Future<List<ProcessedItem>> getAll() async =>
      items.values.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  @override
  Future<ProcessedItem?> getById(String id) async => items[id];

  @override
  Future<void> save(ProcessedItem item) async {
    items[item.id] = item;
    _changes.add(null);
  }

  @override
  Future<void> delete(String id) async {
    items.remove(id);
    _changes.add(null);
  }

  @override
  Future<void> clear() async {
    items.clear();
    _changes.add(null);
  }

  @override
  Stream<void> watch() => _changes.stream;
}
