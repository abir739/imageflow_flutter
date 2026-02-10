import '../enums/processing_type.dart';

//Domain entity representing one processed image/document in history.

class ProcessedItem {
  final String id;
  final ProcessingType type; // 'face' or 'document'
  final DateTime createdAt;
  final String thumbnailPath; // Path to a small image used in the home grid/list.
  final String outputPath;   //Path to the final output (image or PDF).
  final String? title;
  final int? fileSizeBytes;   //file size in bytes.

  const ProcessedItem({
    required this.id,
    required this.type, 
    required this.createdAt,
    required this.thumbnailPath,
    required this.outputPath,
    this.fileSizeBytes,
    this.title,
  });

}

