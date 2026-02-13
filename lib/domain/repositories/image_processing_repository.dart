import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'dart:ui'; // For Rect
import 'package:image_flow/domain/entities/processed_item.dart';
import 'package:image_flow/domain/entities/processing_type.dart';

abstract class ImageProcessingRepository {
  // detect content type face or doc in an image
  Future<ProcessingType> detectContentType(String imagePath);

  // face-specific methods
  Future<List<Face>> detectFaces(String imagePath);
  Future<String> applyBwFilterToFaces(String imagePath, List<Face> faces);

  // document-specific methods
  Future<Rect?> detectDocumentBoundaries(String imagePath);
  Future<String> cropImage(String imagePath, Rect boundaries);
  Future<String> enhanceContrast(String imagePath);
  Future<String> generatePdf(String imagePath);

  // Common
  Future<String> generateThumbnail(String imagePath);

  // Save processed item to storage and history
  Future<void> saveProcessingResult(ProcessedItem result);


  Future<ProcessedItem> processFaceImage(String imagePath);
  Future<ProcessedItem> processDocumentImage(String imagePath);

// methode to extract text from document file
   Future<String> extractText(String imagePath);
}