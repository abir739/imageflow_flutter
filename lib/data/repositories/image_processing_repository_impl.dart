import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:image/image.dart' as img;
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
  Future<ProcessedItem> processFaceImage(String imagePath) async {
    // Step 1: Detect faces
    final faces = await _dataSource.detectFaces(imagePath);
    if (faces.isEmpty) {
      throw Exception('No faces detected in image');
    }

    // Step 2: Read original image
    final bytes = await File(imagePath).readAsBytes();
    final originalImage = img.decodeImage(bytes);
    if (originalImage == null) {
      throw Exception('Failed to decode image');
    }

    // Step 3: Create a copy for composite
    img.Image compositeImage = img.Image.from(originalImage);

    // Step 4: Process each face
    for (final face in faces) {
      final boundingBox = face.boundingBox;

      // Crop face region
      final faceImage = img.copyCrop(
        originalImage,
        x: boundingBox.left.toInt(),
        y: boundingBox.top.toInt(),
        width: boundingBox.width.toInt(),
        height: boundingBox.height.toInt(),
      );

      // Apply grayscale to face
      final grayscaleFace = img.grayscale(faceImage);

      // Composite grayscale face back onto the image
      img.compositeImage(
        compositeImage,
        grayscaleFace,
        dstX: boundingBox.left.toInt(),
        dstY: boundingBox.top.toInt(),
      );
    }

    // Step 5: Save composite result
    final outputPath = await _saveProcessedImage(compositeImage, 'face');

    // Step 6: Generate thumbnail
    final thumbnailPath = await generateThumbnail(outputPath);

    // Step 7: Create processed item
    final item = ProcessedItem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: ProcessingType.face,
      createdAt: DateTime.now(),
      originalPath: imagePath,
      outputPath: outputPath,
      thumbnailPath: thumbnailPath,
      title: 'Face Processed',
      fileSizeBytes: await File(outputPath).length(),
    );

    return item;
  }

  @override
  Future<ProcessedItem> processDocumentImage(String imagePath) async {
    // Step 1: Detect text
    final recognizedText = await _dataSource.detectText(imagePath);

    // Step 2: Read image
    final bytes = await File(imagePath).readAsBytes();
    final image = img.decodeImage(bytes);
    if (image == null) {
      throw Exception('Failed to decode image');
    }

    // Step 3: Apply contrast enhancement
    final enhanced = img.adjustColor(
      image,
      contrast: 1.2,
      brightness: 1.1,
    );

    // Step 4: Save enhanced image temporarily
    final tempPath = await _saveProcessedImage(enhanced, 'doc_temp');

    // Step 5: Generate PDF
    final pdfPath = await _generatePDF(tempPath);

    // Step 6: Generate thumbnail
    final thumbnailPath = await generateThumbnail(tempPath);

    // Step 7: Create processed item
    final item = ProcessedItem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: ProcessingType.document,
      createdAt: DateTime.now(),
      originalPath: imagePath,
      outputPath: pdfPath,
      thumbnailPath: thumbnailPath,
      title: 'Document Scan',
      fileSizeBytes: await File(pdfPath).length(),
    );

    return item;
  }

  @override
  Future<String> generateThumbnail(String imagePath) {
    return _dataSource.generateThumbnail(imagePath);
  }

  @override
  Future<void> saveProcessingResult(ProcessedItem result) async {
    await _historyRepository.save(result);
  }

  // Save processed image to permanent storage.
  Future<String> _saveProcessedImage(img.Image image, String prefix) async {
    final appDir = await getApplicationDocumentsDirectory();
    final outputsDir = Directory(path.join(appDir.path, 'outputs'));
    if (!outputsDir.existsSync()) {
      outputsDir.createSync(recursive: true);
    }

    final outputPath = path.join(
      outputsDir.path,
      '${prefix}_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );

    await File(outputPath).writeAsBytes(img.encodeJpg(image, quality: 90));
    return outputPath;
  }

  /// Generate PDF from image.
  Future<String> _generatePDF(String imagePath) async {
    final pdf = pw.Document();

    // Read image
    final imageBytes = await File(imagePath).readAsBytes();
    final image = pw.MemoryImage(imageBytes);

    // Add page with image
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (context) {
          return pw.Center(
            child: pw.Image(image, fit: pw.BoxFit.contain),
          );
        },
      ),
    );

    // Save PDF
    final appDir = await getApplicationDocumentsDirectory();
    final pdfsDir = Directory(path.join(appDir.path, 'pdfs'));
    if (!pdfsDir.existsSync()) {
      pdfsDir.createSync(recursive: true);
    }

    final pdfPath = path.join(
      pdfsDir.path,
      'doc_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );

    final file = File(pdfPath);
    await file.writeAsBytes(await pdf.save());

    return pdfPath;
  }
}