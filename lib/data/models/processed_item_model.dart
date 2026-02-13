import 'package:image_flow/domain/entities/processed_item.dart';
import 'package:image_flow/domain/entities/processing_type.dart';

// Data-specific model for Hive storage
// Handles serialization/deserialization to/from Map
class ProcessedItemModel {
  final String id;
  final ProcessingType type;
  final DateTime createdAt;
  final String originalPath;
  final String outputPath;
  final String thumbnailPath;
  final String? title;
  final int? fileSizeBytes;
  final String? extractedText;

  ProcessedItemModel({
    required this.id,
    required this.type,
    required this.createdAt,
    required this.originalPath,
    required this.outputPath,
    required this.thumbnailPath,
    this.title,
    this.fileSizeBytes,
    this.extractedText,
  });

  // De domain entity vers model 
  factory ProcessedItemModel.fromEntity(ProcessedItem entity) {
    return ProcessedItemModel(
      id: entity.id,
      type: entity.type,
      createdAt: entity.createdAt,
      originalPath: entity.originalPath,
      outputPath: entity.outputPath,
      thumbnailPath: entity.thumbnailPath,
      title: entity.title,
      fileSizeBytes: entity.fileSizeBytes,
      extractedText:entity.extractedText,

    );
  }

  // To domain entity , used when reading from Hive
  ProcessedItem toEntity() {
    return ProcessedItem(
      id: id,
      type: type,
      createdAt: createdAt,
      originalPath: originalPath,
      outputPath: outputPath,
      thumbnailPath: thumbnailPath,
      title: title,
      fileSizeBytes: fileSizeBytes,
      extractedText: extractedText,
    );
  }

  // Hive Map serialization
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type.name,
      'createdAt': createdAt.toIso8601String(),
      'originalPath': originalPath,
      'outputPath': outputPath,
      'thumbnailPath': thumbnailPath,
      'title': title,
      'fileSizeBytes': fileSizeBytes,
      'extractedText': extractedText,
    };
  }

  // Hive Map deserialization
  factory ProcessedItemModel.fromMap(Map<dynamic, dynamic> map) {
    return ProcessedItemModel(
      id: map['id'] as String,
      type: ProcessingType.values.firstWhere(
        (t) => t.name == (map['type'] as String),
        orElse: () => ProcessingType.unknown,
      ),
      createdAt: DateTime.parse(map['createdAt'] as String),
      originalPath: map['originalPath'] as String? ?? '',
      outputPath: map['outputPath'] as String,
      thumbnailPath: map['thumbnailPath'] as String,
      title: map['title'] as String?,
      fileSizeBytes: map['fileSizeBytes'] as int?,
      extractedText: map['extractedText'] as String?,
    );
  }
}