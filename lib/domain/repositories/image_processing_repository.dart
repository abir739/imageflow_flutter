import 'package:image_flow/domain/entities/processed_item.dart';
import 'package:image_flow/domain/entities/processing_type.dart';


abstract class ImageProcessingRepository {
  // Detect content type (face or document) in an image
  Future<ProcessingType> detectContentType(String imagePath);

  // Process image with face detection and B&W filter
  // Returns path to the processed image
  Future<ProcessedItem> processFaceImage(String imagePath);

  // Process image as a document scan and generate PDF
  // Returns path to the generated PDF
  Future<ProcessedItem> processDocumentImage(String imagePath);

  // Generate thumbnail from an image
  Future<String> generateThumbnail(String imagePath);

  // Save processed item to storage and history
  Future<void> saveProcessingResult(ProcessedItem result);
}