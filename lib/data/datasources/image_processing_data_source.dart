import 'dart:io';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import '../../domain/entities/processing_type.dart';

//data source for ML Kit operations and image processing
class ImageProcessingDataSource {
  // ML Kit detectors
  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableContours: true,
      enableClassification: false,
    ),
  );

  final TextRecognizer _textRecognizer = TextRecognizer();

  // Detect content type in image
  Future<ProcessingType> detectContentType(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);

    // Try face detection first
    final faces = await _faceDetector.processImage(inputImage);
    if (faces.isNotEmpty) {
      return ProcessingType.face;
    }

    // Try text detection
    final recognizedText = await _textRecognizer.processImage(inputImage);
    if (recognizedText.text.isNotEmpty) {
      return ProcessingType.document;
    }

    // Unknown 
    return ProcessingType.unknown;
  }

  // Detect faces in image
  Future<List<Face>> detectFaces(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    return await _faceDetector.processImage(inputImage);
  }

  // Detect text in image
  Future<RecognizedText> detectText(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    return await _textRecognizer.processImage(inputImage);
  }

  // Apply black & white (grayscale) filter to image
  Future<String> applyGrayscaleFilter(String imagePath) async {
    // Read image
    final bytes = await File(imagePath).readAsBytes();
    final image = img.decodeImage(bytes);
    if (image == null) throw Exception('Failed to decode image');

    // Apply grayscale
    final grayscale = img.grayscale(image);

    // Save to temp file
    final tempDir = await getTemporaryDirectory();
    final outputPath = path.join(
      tempDir.path,
      'grayscale_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );

    await File(outputPath).writeAsBytes(img.encodeJpg(grayscale));
    return outputPath;
  }

  // Crop image to specified rectangle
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

  // Generate thumbnail from image
  Future<String> generateThumbnail(String imagePath, {int maxWidth = 200}) async {
    final bytes = await File(imagePath).readAsBytes();
    final image = img.decodeImage(bytes);
    if (image == null) throw Exception('Failed to decode image');

    // Resize to thumbnail
    final thumbnail = img.copyResize(image, width: maxWidth);

    // Save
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

  // Dispose ML Kit resources
  void dispose() {
    _faceDetector.close();
    _textRecognizer.close();
  }
}