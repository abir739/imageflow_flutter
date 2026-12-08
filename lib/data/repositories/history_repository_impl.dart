import 'dart:io';
import '../../domain/entities/processed_item.dart';
import '../../domain/repositories/history_repository.dart';
import '../datasources/history_local_data_source.dart';

class HistoryRepositoryImpl implements HistoryRepository {
  HistoryRepositoryImpl(this._localDataSource);

  final HistoryLocalDataSource _localDataSource;

  @override
  Future<List<ProcessedItem>> getAll() async {
    return _localDataSource.getAllItems();
  }

  @override
  Future<ProcessedItem?> getById(String id) async {
    return _localDataSource.getById(id);
  }

  @override
  Future<void> save(ProcessedItem item) async {
    await _localDataSource.save(item);
  }

  @override
  Future<void> delete(String id) async {
    final item = await getById(id);
    if (item != null) {
      // delete associated files
      try {
        await File(item.originalPath).delete();
      } catch (_) {}
      try {
        await File(item.outputPath).delete();
      } catch (_) {}
      try {
        await File(item.thumbnailPath).delete();
      } catch (_) {}
    }
    await _localDataSource.delete(id);
  }

  @override
  Future<void> clear() async {
    await _localDataSource.clear();
  }

  @override
  Stream<void> watch() => _localDataSource.watch();
}
