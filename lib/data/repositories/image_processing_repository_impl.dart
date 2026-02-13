import 'dart:io';
import 'dart:ui';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:image/image.dart' as img;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/entities/processing_type.dart';
import '../../domain/repositories/history_repository.dart';
import '../../domain/repositories/image_processing_repository.dart';
import '../datasources/image_processing_data_source.dart';

class ImageProcessingRepositoryImpl implements ImageProcessingRepository {
  ImageProcessingRepositoryImpl(
    this._dataSource,
    this._historyRepository,
  );

  final ImageProcessingDataSource _dataSource;
  final HistoryRepository _historyRepository;

  @override
  Future<ProcessingType> detectContentType(String imagePath) {
    return _dataSource.detectContentType(imagePath);
  }

  @override
  Future<List<Face>> detectFaces(String imagePath) async {
    return _dataSource.detectFaces(imagePath);
  }

  @override
  Future<String> applyBwFilterToFaces(String imagePath, List<Face> faces) async {
    if (faces.isEmpty) {
      throw Exception('No faces detected in image');
    }
    // read original image
    final bytes = await File(imagePath).readAsBytes();
    final originalImage = img.decodeImage(bytes);
    if (originalImage == null) {
      throw Exception('Failed to decode image');
    }
    // create a copy for composite
    img.Image compositeImage = img.Image.from(originalImage);
    // process each face
    for (final face in faces) {
      final boundingBox = face.boundingBox;
      // crop face region
      final faceImage = img.copyCrop(
        originalImage,
        x: boundingBox.left.toInt(),
        y: boundingBox.top.toInt(),
        width: boundingBox.width.toInt(),
        height: boundingBox.height.toInt(),
      );
      // apply grayscale to face
      final grayscaleFace = img.grayscale(faceImage);
      // composite grayscale face back onto the image
      img.compositeImage(
        compositeImage,
        grayscaleFace,
        dstX: boundingBox.left.toInt(),
        dstY: boundingBox.top.toInt(),
      );
    }
    // save composite result
    final outputPath = await _saveProcessedImage(compositeImage, 'face');
    return outputPath;
  }

  @override
  Future<Rect?> detectDocumentBoundaries(String imagePath) async {
    return _dataSource.getDocumentBoundaries(imagePath);
  }

  @override
  Future<String> cropImage(String imagePath, Rect boundaries) async {
    return _dataSource.cropImage(
      imagePath,
      boundaries.left.toInt(),
      boundaries.top.toInt(),
      boundaries.width.toInt(),
      boundaries.height.toInt(),
    );
  }

  @override
  Future<String> enhanceContrast(String imagePath) async {
    final bytes = await File(imagePath).readAsBytes();
    final image = img.decodeImage(bytes);
    if (image == null) throw Exception('Failed to decode image');
    final enhanced = img.adjustColor(image, contrast: 1.5, brightness: 1.1);
    return _saveProcessedImage(enhanced, 'doc_enhanced');
  }

  @override
  Future<String> generatePdf(String imagePath) async {
    return _generatePDF(imagePath);
  }

  @override
  Future<String> generateThumbnail(String imagePath) {
    return _dataSource.generateThumbnail(imagePath);
  }

  @override
  Future<void> saveProcessingResult(ProcessedItem result) async {
    await _historyRepository.save(result);
  }

  // Legacy methods (throw if called, since refactored)
  @override
  Future<ProcessedItem> processFaceImage(String imagePath) async {
    throw UnimplementedError('Use granular face methods');
  }

  @override
  Future<ProcessedItem> processDocumentImage(String imagePath) async {
    throw UnimplementedError('Use granular document methods');
  }

  // helper: save processed image
  Future<String> _saveProcessedImage(img.Image image, String prefix) async {
    final appDir = await getApplicationDocumentsDirectory();
    final outputsDir = Directory(path.join(appDir.path, 'outputs'));
    if (!outputsDir.existsSync()) outputsDir.createSync(recursive: true);
    final outputPath = path.join(
      outputsDir.path,
      '${prefix}_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    await File(outputPath).writeAsBytes(img.encodeJpg(image, quality: 90));
    return outputPath;
  }

  // helper: generate PDF
  Future<String> _generatePDF(String imagePath) async {
    final pdf = pw.Document();
    final imageBytes = await File(imagePath).readAsBytes();
    final image = pw.MemoryImage(imageBytes);
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (context) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
      ),
    );
    final appDir = await getApplicationDocumentsDirectory();
    final pdfsDir = Directory(path.join(appDir.path, 'pdfs'));
    if (!pdfsDir.existsSync()) pdfsDir.createSync(recursive: true);
    final pdfPath = path.join(
      pdfsDir.path,
      'doc_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
    await File(pdfPath).writeAsBytes(await pdf.save());
    return pdfPath;
  }

    @override
  Future<String> extractText(String imagePath) async {
    final recognizedText = await _dataSource.detectText(imagePath);
    return recognizedText.text; // ML Kit already gives us the full text
  }
  
}