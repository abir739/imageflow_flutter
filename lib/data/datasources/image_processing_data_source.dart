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

  // multiple face detectors with different sensitivity levels (petite/grande et proche/éloignée)
  late final FaceDetector _strictFaceDetector;
  late final FaceDetector _relaxedFaceDetector;
  late final TextRecognizer _textRecognizer;

  ImageProcessingDataSource() {
    // strict detector for clear, close faces
    _strictFaceDetector = FaceDetector(
      options: FaceDetectorOptions(
        enableContours: true,
        enableClassification: false,
        performanceMode: FaceDetectorMode.accurate, // detector mode, accurate
        minFaceSize: 0.1, // 10% of img
      ),
    );

    // detector for distant or unclear faces: relaxed detection
    _relaxedFaceDetector = FaceDetector(
      options: FaceDetectorOptions(
        enableContours: false,
        enableClassification: false,
        performanceMode: FaceDetectorMode.fast, // detector mode, more permissive
        minFaceSize: 0.01, // very small - 1% of img
      ),
    );

    _textRecognizer = TextRecognizer();
  }


  // detect content type with cascading face detection
  Future<ProcessingType> detectContentType(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    
    print('DEBUG: ===== Starting Content Type Detection =====');
    
    // start with strict face detection first
    print('DEBUG: Trying strict face detection...');
    var faces = await _strictFaceDetector.processImage(inputImage);
    print('DEBUG: Strict detector found ${faces.length} faces');

    // if no faces found, try relaxed detection
    if (faces.isEmpty) {
      print('DEBUG: No faces with strict detector, trying relaxed detector...');
      faces = await _relaxedFaceDetector.processImage(inputImage);
      print('DEBUG: Relaxed detector found ${faces.length} faces');
    }

    // if still no faces, check image dimensions and try to understand why
    if (faces.isEmpty) {
      final imageFile = File(imagePath);
      final bytes = await imageFile.readAsBytes();
      final image = img.decodeImage(bytes);
      if (image != null) {
        print('DEBUG: Image size: ${image.width}x${image.height}');
        print('DEBUG: Image format: ${imageFile.path.split('.').last}');
      }
    }

    // detect text in parallel
    print('DEBUG: Running text detection...');
    final recognizedText = await _textRecognizer.processImage(inputImage);
    final textLength = recognizedText.text.trim().length;
    final blockCount = recognizedText.blocks.length;

    print('DEBUG: Text detection - length: $textLength, blocks: $blockCount');
    if (textLength > 0) {
      print('DEBUG: Sample text: "${recognizedText.text.substring(0, math.min(50, recognizedText.text.length))}"');
    }

    // detect faces logic, for all face types
    // Priorité 1: if ANY faces detected, classify as face
    if (faces.isNotEmpty) {
      print('DEBUG: ✓ CLASSIFIED AS FACE (${faces.length} face(s) detected)');
      return ProcessingType.face;
    }

    // Priorité 2: check for substantial document text
    final wordCount = recognizedText.text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    print('DEBUG: word count: $wordCount');

    if (textLength >= 20 && (blockCount >= 2 || wordCount >= 5)) {
      print('DEBUG: classified as document (sufficient text structure)');
      return ProcessingType.document;
    }

    // Priorité 3: if there's any text at all (even minimal), default to document
    if (textLength > 0) {
      print('DEBUG: classified as DOC (minimal text found, defaulting to document)');
      return ProcessingType.document;
    }

    print('DEBUG: classified as unknown (no faces or text detected)');
    return ProcessingType.unknown;
  }

  // detect faces using both detectors
  Future<List<Face>> detectFaces(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    
    // try strict first
    var faces = await _strictFaceDetector.processImage(inputImage);
    print('DEBUG: strict face detection found ${faces.length} faces');
    
    // fall back to relaxed if needed
    if (faces.isEmpty) {
      faces = await _relaxedFaceDetector.processImage(inputImage);
      print('DEBUG: relaxed face detection found ${faces.length} faces');
    }
    
    for (int i = 0; i < faces.length; i++) {
      final face = faces[i];
      print('DEBUG: Face ${i + 1} - bounds: ${face.boundingBox}');
    }
    
    return faces;
  }
  
  // detect text in image
  Future<RecognizedText> detectText(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    return await _textRecognizer.processImage(inputImage);
  }

  // I Used color analysis + text detection to find only the paper
  Future<Rect?> getDocumentBoundaries(String imagePath) async {
    final recognizedText = await detectText(imagePath);
    
    if (recognizedText.blocks.isEmpty) {
      return null;
    }

    final bytes = await File(imagePath).readAsBytes();
    final image = img.decodeImage(bytes);
    if (image == null) return null;
    
    final imageWidth = image.width;
    final imageHeight = image.height;

    // STEP 1: Find exact text boundaries (no padding yet)
    int textLeft = imageWidth;
    int textTop = imageHeight;
    int textRight = 0;
    int textBottom = 0;
    
    for (final block in recognizedText.blocks) {
      for (final line in block.lines) {
        for (final element in line.elements) {
          final box = element.boundingBox;
          textLeft = math.min(textLeft, box.left.toInt());
          textTop = math.min(textTop, box.top.toInt());
          textRight = math.max(textRight, box.right.toInt());
          textBottom = math.max(textBottom, box.bottom.toInt());
        }
      }
    }

    if (textLeft >= textRight || textTop >= textBottom) {
      return null;
    }

    final textWidth = textRight - textLeft;
    final textHeight = textBottom - textTop;
    
    if (textWidth < 50 || textHeight < 50) {
      return null;
    }

    // STEP 2: Detect paper color (white/light)
    final paperColor = _detectPaperColor(image, textLeft, textTop, textRight, textBottom);
    print('DEBUG: Detected paper color - R:${paperColor[0]} G:${paperColor[1]} B:${paperColor[2]}');

    // STEP 3: Find paper edges by scanning for color change
    final paperBounds = _findPaperEdgesByColor(
      image, 
      textLeft, 
      textTop, 
      textRight, 
      textBottom,
      paperColor,
    );
    
    // STEP 4: apply minimal padding, for safety margins
    int left = paperBounds.left.toInt();
    int top = paperBounds.top.toInt();
    int right = paperBounds.right.toInt();
    int bottom = paperBounds.bottom.toInt();
    
    // minimal padding - only 10 pixels on each side
    const padding = 10;
    left = math.max(0, left - padding);
    top = math.max(0, top - padding);
    right = math.min(imageWidth, right + padding);
    bottom = math.min(imageHeight, bottom + padding);

    print('DEBUG: Text bounds: [$textLeft,$textTop] to [$textRight,$textBottom]');
    print('DEBUG: Paper bounds: [$left,$top] to [$right,$bottom]');
    print('DEBUG: Final size: ${right - left} x ${bottom - top}');

    return Rect.fromLTRB(
      left.toDouble(),
      top.toDouble(),
      right.toDouble(),
      bottom.toDouble(),
    );
  }

  // detect the dominant paper color by sampling around text
  List<int> _detectPaperColor(
    img.Image image,
    int textLeft,
    int textTop,
    int textRight,
    int textBottom,
  ) {
    // sample colors from areas betzeen text lines (these are paper)
    List<List<int>> samples = [];
    
    // sample from multiple points around the text
    final samplePoints = [
      [textLeft - 10, textTop - 10],  // top-left corner
      [textRight + 10, textTop - 10], // top-right corner
      [textLeft - 10, textBottom + 10], // bottom-left corner
      [textRight + 10, textBottom + 10], // bottom-right corner
      [(textLeft + textRight) ~/ 2, textTop - 10], // top center
      [(textLeft + textRight) ~/ 2, textBottom + 10], // bottom center
      [textLeft - 10, (textTop + textBottom) ~/ 2], // left center
      [textRight + 10, (textTop + textBottom) ~/ 2], // right center
    ];
    
    for (final point in samplePoints) {
      final x = point[0].clamp(0, image.width - 1);
      final y = point[1].clamp(0, image.height - 1);
      final pixel = image.getPixel(x, y);
      samples.add([pixel.r.toInt(), pixel.g.toInt(), pixel.b.toInt()]);
    }
    
    // return average color (should be white/light for paper)
    if (samples.isEmpty) {
      return [255, 255, 255]; // Default to white
    }
    
    int avgR = (samples.map((s) => s[0]).reduce((a, b) => a + b) / samples.length).round();
    int avgG = (samples.map((s) => s[1]).reduce((a, b) => a + b) / samples.length).round();
    int avgB = (samples.map((s) => s[2]).reduce((a, b) => a + b) / samples.length).round();
    
    return [avgR, avgG, avgB];
  }

  // find paper edges by looking for where the paper color changes to background
  Rect _findPaperEdgesByColor(
    img.Image image,
    int textLeft,
    int textTop,
    int textRight,
    int textBottom,
    List<int> paperColor,
  ) {
    final imageWidth = image.width;
    final imageHeight = image.height;
    
    // define what counts as similar to paper color
    bool isSimilarToPaper(img.Pixel pixel) {
      final r = pixel.r.toInt();
      final g = pixel.g.toInt();
      final b = pixel.b.toInt();
      
      // allow 40 units of difference (out of 255) for each channel
      final threshold = 40;
      return (r - paperColor[0]).abs() < threshold &&
             (g - paperColor[1]).abs() < threshold &&
             (b - paperColor[2]).abs() < threshold;
    }
    
    // Scan LEFT: Find where paper starts
    int paperLeft = textLeft;
    for (int x = textLeft - 1; x >= 0; x--) {
      // Sample multiple points vertically
      int similarCount = 0;
      int totalSamples = 0;
      
      for (int y = textTop; y <= textBottom; y += 10) {
        if (y >= imageHeight) break;
        totalSamples++;
        if (isSimilarToPaper(image.getPixel(x, y))) {
          similarCount++;
        }
      }
      
      // If less than 70% of samples are paper color, we've hit the edge
      if (totalSamples > 0 && similarCount / totalSamples < 0.7) {
        break;
      }
      paperLeft = x;
    }
    
    // Scan RIGHT: Find where paper ends
    int paperRight = textRight;
    for (int x = textRight + 1; x < imageWidth; x++) {
      int similarCount = 0;
      int totalSamples = 0;
      
      for (int y = textTop; y <= textBottom; y += 10) {
        if (y >= imageHeight) break;
        totalSamples++;
        if (isSimilarToPaper(image.getPixel(x, y))) {
          similarCount++;
        }
      }
      
      if (totalSamples > 0 && similarCount / totalSamples < 0.7) {
        break;
      }
      paperRight = x;
    }
    
    // Scan TOP: Find where paper starts
    int paperTop = textTop;
    for (int y = textTop - 1; y >= 0; y--) {
      int similarCount = 0;
      int totalSamples = 0;
      
      for (int x = textLeft; x <= textRight; x += 10) {
        if (x >= imageWidth) break;
        totalSamples++;
        if (isSimilarToPaper(image.getPixel(x, y))) {
          similarCount++;
        }
      }
      
      if (totalSamples > 0 && similarCount / totalSamples < 0.7) {
        break;
      }
      paperTop = y;
    }
    
    // Scan BOTTOM: Find where paper ends
    int paperBottom = textBottom;
    for (int y = textBottom + 1; y < imageHeight; y++) {
      int similarCount = 0;
      int totalSamples = 0;
      
      for (int x = textLeft; x <= textRight; x += 10) {
        if (x >= imageWidth) break;
        totalSamples++;
        if (isSimilarToPaper(image.getPixel(x, y))) {
          similarCount++;
        }
      }
      
      if (totalSamples > 0 && similarCount / totalSamples < 0.7) {
        break;
      }
      paperBottom = y;
    }
    
    paperLeft = math.max(paperLeft, textLeft - 150);
    paperTop = math.max(paperTop, textTop - 150);
    paperRight = math.min(paperRight, textRight + 150);
    paperBottom = math.min(paperBottom, textBottom + 150);
    
    return Rect.fromLTRB(
      paperLeft.toDouble(),
      paperTop.toDouble(),
      paperRight.toDouble(),
      paperBottom.toDouble(),
    );
  }

  // apply black & white (grayscale) filter to image
  Future<String> applyGrayscaleFilter(String imagePath) async {
    final bytes = await File(imagePath).readAsBytes();
    final image = img.decodeImage(bytes);
    if (image == null) throw Exception('Failed to decode image');
    
    final grayscale = img.grayscale(image);
    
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
  
  // Ensure all values are valid and within bounds
  final safeX = math.max(0, math.min(x, image.width - 1));
  final safeY = math.max(0, math.min(y, image.height - 1));
  final safeWidth = math.max(1, math.min(width, image.width - safeX));
  final safeHeight = math.max(1, math.min(height, image.height - safeY));
  
  print('DEBUG: Crop params - x:$x, y:$y, w:$width, h:$height');
  print('DEBUG: Safe params - x:$safeX, y:$safeY, w:$safeWidth, h:$safeHeight');
  print('DEBUG: Image size - ${image.width}x${image.height}');
  
  // Validate that we have a valid crop area
  if (safeWidth <= 0 || safeHeight <= 0) {
    throw Exception('Invalid crop dimensions');
  }
  
  final cropped = img.copyCrop(
    image,
    x: safeX,
    y: safeY,
    width: safeWidth,
    height: safeHeight,
  );
  
  final tempDir = await getTemporaryDirectory();
  final outputPath = path.join(
    tempDir.path,
    'cropped_${DateTime.now().millisecondsSinceEpoch}.jpg',
  );
  await File(outputPath).writeAsBytes(img.encodeJpg(cropped, quality: 95));
  return outputPath;
}

  // generate thumbnail from image
  Future<String> generateThumbnail(String imagePath, {int maxWidth = 200}) async {
    final bytes = await File(imagePath).readAsBytes();
    final image = img.decodeImage(bytes);
    if (image == null) throw Exception('Failed to decode image');
    
    final thumbnail = img.copyResize(image, width: maxWidth);
    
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
    _strictFaceDetector.close();
    _relaxedFaceDetector.close();
    _textRecognizer.close();
  }
}