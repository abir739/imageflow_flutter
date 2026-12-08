import '../../domain/entities/document_detection.dart';

/// What the processing screen hands to the document editor.
class DocumentEditorArgs {
  const DocumentEditorArgs({
    required this.id,
    required this.imagePath,
    required this.detection,
    required this.extractedText,
  });

  /// History item id; names every file of this scan.
  final String id;

  /// The original photo, already copied into app storage.
  final String imagePath;

  final DocumentDetection detection;
  final String extractedText;
}
