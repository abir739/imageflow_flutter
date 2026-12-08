import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/logger.dart';
import '../../domain/entities/image_analysis.dart';
import '../../domain/entities/pixel_rect.dart';
import '../../domain/entities/processed_image.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/errors/processing_exception.dart';
import '../../domain/repositories/history_repository.dart';
import '../../domain/repositories/image_processing_repository.dart';
import '../datasources/ml_kit_data_source.dart';
import '../image/image_jobs.dart';

class ImageProcessingRepositoryImpl implements ImageProcessingRepository {
  ImageProcessingRepositoryImpl(this._mlKit, this._historyRepository);

  final MlKitDataSource _mlKit;
  final HistoryRepository _historyRepository;

  @override
  Future<ImageAnalysis> analyze(String imagePath) => _mlKit.analyze(imagePath);

  @override
  Future<String> persistOriginal(String imagePath, String id) async {
    final ext = p.extension(imagePath).isEmpty
        ? '.jpg'
        : p.extension(imagePath);
    final target = p.join(await _appDir('originals'), 'original_$id$ext');
    await File(imagePath).copy(target);
    return target;
  }

  @override
  Future<ProcessedImage> applyBwFilterToFaces(
    String imagePath,
    List<PixelRect> faces,
    String id,
  ) async {
    if (faces.isEmpty) throw const ProcessingException.noFaces();
    final job = (
      inputPath: imagePath,
      faces: faces,
      outputPath: p.join(await _appDir('outputs'), 'face_$id.jpg'),
      thumbnailPath: p.join(await _appDir('thumbnails'), 'thumb_$id.jpg'),
    );
    await faceFilterInBackground(job);
    return ProcessedImage(
      outputPath: job.outputPath,
      thumbnailPath: job.thumbnailPath,
    );
  }

  @override
  Future<ProcessedImage> enhanceDocument(
    String imagePath,
    List<PixelRect> textBoxes,
    String id,
  ) async {
    final tempDir = await getTemporaryDirectory();
    final job = (
      inputPath: imagePath,
      textBoxes: textBoxes,
      outputPath: p.join(tempDir.path, 'enhanced_$id.jpg'),
      thumbnailPath: p.join(await _appDir('thumbnails'), 'thumb_$id.jpg'),
    );
    final bounds = await documentInBackground(job);
    logDebug('Document crop: ${bounds ?? 'none (full image)'}');
    return ProcessedImage(
      outputPath: job.outputPath,
      thumbnailPath: job.thumbnailPath,
    );
  }

  @override
  Future<String> generatePdf(String enhancedImagePath, String id) async {
    final pdfPath = p.join(await _appDir('pdfs'), 'doc_$id.pdf');
    await pdfInBackground((imagePath: enhancedImagePath, pdfPath: pdfPath));
    await _deleteQuietly(enhancedImagePath);
    return pdfPath;
  }

  @override
  Future<void> saveProcessingResult(ProcessedItem result) =>
      _historyRepository.save(result);

  /// Subfolder of the app documents directory, created on first use.
  Future<String> _appDir(String name) async {
    final dir = Directory(
      p.join((await getApplicationDocumentsDirectory()).path, name),
    );
    if (!dir.existsSync()) await dir.create(recursive: true);
    return dir.path;
  }

  Future<void> _deleteQuietly(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException catch (e) {
      logDebug('Could not delete $path', error: e);
    }
  }
}
