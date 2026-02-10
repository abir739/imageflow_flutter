import 'dart:async';
import '../../domain/entities/processed_item.dart';
import '../../domain/repositories/history_repository.dart';
import '../datasources/history_local_data_source.dart';

// Implements the interface using Hive

class HistoryRepositoryImpl implements HistoryRepository {
  HistoryRepositoryImpl(this._localDataSource);

  final HistoryLocalDataSource _localDataSource;

  final StreamController<List<ProcessedItem>> _controller =
      StreamController<List<ProcessedItem>>.broadcast();

  bool _initialized = false;

  void _ensureInitialized() {
    if (_initialized) return;
    _initialized = true;
    _emitCurrent();
  }

  void _emitCurrent() {
    _controller.add(_localDataSource.getAllItems());
  }

  @override
  Stream<List<ProcessedItem>> watchAll() {
    _ensureInitialized();
    return _controller.stream;
  }

  @override
  Future<List<ProcessedItem>> getAll() async {
    _ensureInitialized();
    return _localDataSource.getAllItems();
  }

  @override
  Future<ProcessedItem?> getById(String id) async {
    final raw = _localDataSource.getRaw(id);
    if (raw == null) return null;
    return _localDataSource.getAllItems().firstWhere(
          (ProcessedItem item) => item.id == id,
          orElse: () => throw StateError('Item not found after fetch'),
        );
  }

  @override
  Future<void> upsert(ProcessedItem item) async {
    await _localDataSource.upsert(item);
    _emitCurrent();
  }

  @override
  Future<void> delete(String id) async {
    await _localDataSource.delete(id);
    _emitCurrent();
  }

  @override
  Future<void> clear() async {
    await _localDataSource.clear();
    _emitCurrent();
  }
}

