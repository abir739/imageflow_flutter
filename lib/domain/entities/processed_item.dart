import 'processing_type.dart';

class ProcessedItem {
  final String id;                  
  final ProcessingType type;          // face or document 
  final DateTime createdAt;           
  final String originalPath;          // path to the captured/selected input image
  final String outputPath;            // path to final result (image or PDF)
  final String thumbnailPath;         // small preview for home grid 
  final String? title;                
  final int? fileSizeBytes;
  final String? extractedText;         

  const ProcessedItem({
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

  // helper to check if we have before/after comparison possible
  bool get hasBeforeAfter => originalPath.isNotEmpty && outputPath.isNotEmpty;

 // helper to check if we have extracted text ou non
  bool get hasExtractedText => extractedText != null && extractedText!.isNotEmpty;
}