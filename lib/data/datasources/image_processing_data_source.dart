import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import '../../domain/entities/processing_type.dart';

// Data source for ML Kit operations and image processing
class ImageProcessingDataSource {
  // ML Kit detectors
  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableContours: true,
      enableClassification: false,
    ),
  );
  final TextRecognizer _textRecognizer = TextRecognizer();

  // detect content type in image
  Future<ProcessingType> detectContentType(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    // try face detection first
    final faces = await _faceDetector.processImage(inputImage);
    if (faces.isNotEmpty) {
      return ProcessingType.face;
    }
    // try text detection
    final recognizedText = await _textRecognizer.processImage(inputImage);
    if (recognizedText.text.isNotEmpty) {
      return ProcessingType.document;
    }
    // Unknown
    return ProcessingType.unknown;
  }

  // detect faces in image
  Future<List<Face>> detectFaces(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    return await _faceDetector.processImage(inputImage);
  }

  // detect text in image
  Future<RecognizedText> detectText(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    return await _textRecognizer.processImage(inputImage);
  }


  // estimate doc boundaries using union of text bounding boxes with intelligent padding
Future<Rect?> getDocumentBoundaries(String imagePath) async {
  final recognizedText = await detectText(imagePath);
  
  // Early return if no text detected (not a document)
  if (recognizedText.blocks.isEmpty) {
    return null;
  }

  // Find outermost text boundaries
  int left = recognizedText.blocks.map((b) => b.boundingBox.left.toInt()).reduce(math.min);
  int top = recognizedText.blocks.map((b) => b.boundingBox.top.toInt()).reduce(math.min);
  int right = recognizedText.blocks.map((b) => b.boundingBox.right.toInt()).reduce(math.max);
  int bottom = recognizedText.blocks.map((b) => b.boundingBox.bottom.toInt()).reduce(math.max);

  // get original image dimensions for context-aware padding
  final bytes = await File(imagePath).readAsBytes();
  final image = img.decodeImage(bytes);
  if (image == null) return null;
  
  final imageWidth = image.width;
  final imageHeight = image.height;
  
  // Calculate document dimensions
  final docWidth = right - left;
  final docHeight = bottom - top;
  
  // Validate document size
  if (docWidth < 100 || docHeight < 100) {
    return null;
  }

  // INTELLIGENT PADDING STRATEGY:
  // - Use 8-12% of document size for padding (not fixed pixels)
  // - Minimum 30px padding to preserve margins
  // - Maximum 15% of image dimension to avoid over-cropping
  double calculatePadding(int dimension, int docSize, int imageSize) {

    // Base padding: 10% of document size
    double padding = docSize * 0.10;
    
    // minimum padding for small documents
    padding = math.max(padding, 30.0);
    
    // Cap padding to avoid excessive cropping
    padding = math.min(padding, imageSize * 0.15);
    
    return padding;
  }

  final leftPadding = calculatePadding(left, docWidth, imageWidth);
  final topPadding = calculatePadding(top, docHeight, imageHeight);
  final rightPadding = calculatePadding(imageWidth - right, docWidth, imageWidth);
  final bottomPadding = calculatePadding(imageHeight - bottom, docHeight, imageHeight);

  // apply padding with bounds checking
  left = math.max(0, left - leftPadding.toInt());
  top = math.max(0, top - topPadding.toInt());
  right = math.min(imageWidth, right + rightPadding.toInt());
  bottom = math.min(imageHeight, bottom + bottomPadding.toInt());

  // final validation: ensure meaningful crop area
  if ((right - left) < 50 || (bottom - top) < 50) {
    return null;
  }

  return Rect.fromLTRB(
    left.toDouble(), 
    top.toDouble(), 
    right.toDouble(), 
    bottom.toDouble()
  );
}
  // apply black & white (grayscale) filter to image
  Future<String> applyGrayscaleFilter(String imagePath) async {
    // read image
    final bytes = await File(imagePath).readAsBytes();
    final image = img.decodeImage(bytes);
    if (image == null) throw Exception('Failed to decode image');
    // apply grayscale
    final grayscale = img.grayscale(image);
    // save to temp file
    final tempDir = await getTemporaryDirectory();
    final outputPath = path.join(
      tempDir.path,
      'grayscale_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    await File(outputPath).writeAsBytes(img.encodeJpg(grayscale));
    return outputPath;
  }

  // crop image to specified rectangle
  Future<String> cropImage(
    String imagePath,
    int x,
    int y,
    int width,
    int height,
  ) async {
    final bytes = await File(imagePath).readAsBytes();
    final image = img.decodeImage(bytes);
    if (image == null) throw Exception('Failed to decode image');
    // Crop
    final cropped = img.copyCrop(image, x: x, y: y, width: width, height: height);
    // Save
    final tempDir = await getTemporaryDirectory();
    final outputPath = path.join(
      tempDir.path,
      'cropped_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    await File(outputPath).writeAsBytes(img.encodeJpg(cropped));
    return outputPath;
  }

  // generate thumbnail from image
  Future<String> generateThumbnail(String imagePath, {int maxWidth = 200}) async {
    final bytes = await File(imagePath).readAsBytes();
    final image = img.decodeImage(bytes);
    if (image == null) throw Exception('Failed to decode image');
    // resize to thumbnail
    final thumbnail = img.copyResize(image, width: maxWidth);
    // save
    final appDir = await getApplicationDocumentsDirectory();
    final thumbnailsDir = Directory(path.join(appDir.path, 'thumbnails'));
    if (!thumbnailsDir.existsSync()) {
      thumbnailsDir.createSync(recursive: true);
    }
    final outputPath = path.join(
      thumbnailsDir.path,
      'thumb_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    await File(outputPath).writeAsBytes(img.encodeJpg(thumbnail, quality: 85));
    return outputPath;
  }

  // dispose ML Kit resources
  void dispose() {
    _faceDetector.close();
    _textRecognizer.close();
  }
}