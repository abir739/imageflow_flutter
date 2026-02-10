import 'package:hive_flutter/hive_flutter.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/enums/processing_type.dart';

// Talks to Hive + (saves Map)

// Keys and box names used by Hive for history storage.
class HistoryStorageKeys {
  static const String boxName = 'processed_items';
}

// keeps all direct Hive usage inside the data layer.
class HistoryLocalDataSource {
  HistoryLocalDataSource(this._box);

  final Box<Map<dynamic, dynamic>> _box;

  Iterable<MapEntry<dynamic, Map<dynamic, dynamic>>> get entries =>
      _box.toMap().entries;

  Future<void> upsert(ProcessedItem item) async {
    await _box.put(item.id, _toMap(item));
  }

  Future<void> delete(String id) => _box.delete(id);

  Future<void> clear() => _box.clear();

  Map<dynamic, dynamic>? getRaw(String id) => _box.get(id);
  
// here I used  Map directly instead of a Model class
  Map<String, dynamic> _toMap(ProcessedItem item) {
    return <String, dynamic>{
      'id': item.id,
      'type': item.type.name,
      'createdAt': item.createdAt.toIso8601String(),
      'thumbnailPath': item.thumbnailPath,
      'outputPath': item.outputPath,
      'title': item.title,
      'fileSizeBytes': item.fileSizeBytes,
    };
  }

  ProcessedItem _fromMap(Map<dynamic, dynamic> map) {
    return ProcessedItem(
      id: map['id'] as String,
      type: ProcessingType.values
          .firstWhere((ProcessingType t) => t.name == map['type']),
      createdAt: DateTime.parse(map['createdAt'] as String),
      thumbnailPath: map['thumbnailPath'] as String,
      outputPath: map['outputPath'] as String,
      title: map['title'] as String?,
      fileSizeBytes: map['fileSizeBytes'] as int?,
    );
  }

  List<ProcessedItem> getAllItems() {
    return entries
        .map((MapEntry<dynamic, Map<dynamic, dynamic>> e) => _fromMap(e.value))
        .toList()
      ..sort(
        (ProcessedItem a, ProcessedItem b) =>
            b.createdAt.compareTo(a.createdAt),
      );
  }
}

