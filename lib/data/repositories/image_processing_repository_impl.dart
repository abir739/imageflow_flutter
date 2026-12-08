import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/logger.dart';
import '../../domain/entities/document_detection.dart';
import '../../domain/entities/image_analysis.dart';
import '../../domain/entities/pixel_rect.dart';
import '../../domain/entities/processed_image.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/entities/quad.dart';
import '../../domain/entities/scan_filter.dart';
import '../../domain/errors/processing_exception.dart';
import '../../domain/repositories/history_repository.dart';
import '../../domain/repositories/image_processing_repository.dart';
import '../datasources/ml_kit_data_source.dart';
import '../image/image_jobs.dart';
import '../scanner/scanner_jobs.dart';
import '../storage/storage_cleanup.dart';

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
  Future<DocumentDetection> detectDocument(
    String imagePath,
    List<PixelRect> textBoxes,
  ) async {
    final detection = await detectInBackground(imagePath, textBoxes);
    logDebug('Document corners (${detection.source.name}): ${detection.quad}');
    return detection;
  }

  @override
  Future<String> renderScan(
    String imagePath,
    Quad quad,
    ScanFilter filter,
    String id,
  ) async {
    // A new name per render, so Image.file never shows a cached old preview.
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final outputPath = p.join(
      (await getTemporaryDirectory()).path,
      'scan_${id}_${filter.name}_$stamp.jpg',
    );
    await renderScanInBackground((
      imagePath: imagePath,
      quad: quad,
      filter: filter,
      outputPath: outputPath,
    ));
    return outputPath;
  }

  @override
  Future<ProcessedImage> exportDocument(String scanPath, String id) async {
    final job = (
      scanPath: scanPath,
      pdfPath: p.join(await _appDir('pdfs'), 'doc_$id.pdf'),
      thumbnailPath: p.join(await _appDir('thumbnails'), 'thumb_$id.jpg'),
    );
    await exportInBackground(job);
    return ProcessedImage(
      outputPath: job.pdfPath,
      thumbnailPath: job.thumbnailPath,
    );
  }

  @override
  Future<void> deleteFiles(Iterable<String> paths) async {
    for (final path in paths) {
      await _deleteQuietly(path);
    }
  }

  @override
  Future<void> saveProcessingResult(ProcessedItem result) =>
      _historyRepository.save(result);

  @override
  Future<void> cleanUpStorage() async {
    final startedAt = DateTime.now();
    final items = await _historyRepository.getAll();
    final keep = {
      for (final item in items)
        for (final path in [
          item.originalPath,
          item.outputPath,
          item.thumbnailPath,
        ])
          if (path.isNotEmpty) p.basename(path),
    };
    final docs = (await getApplicationDocumentsDirectory()).path;
    final temp = (await getTemporaryDirectory()).path;
    final deleted = await deleteUnusedFiles(
      directories: [
        for (final name in _storageDirs) Directory(p.join(docs, name)),
        Directory(temp),
      ],
      keepNames: keep,
      olderThan: startedAt,
      // The temp folder is shared with plugins: only touch our own files.
      tempPrefixes: {
        temp: ['scan_', 'enhanced_', 'cropped_', 'grayscale_'],
      },
    );
    if (deleted > 0) logDebug('Storage cleanup: deleted $deleted file(s)');
  }

  static const _storageDirs = ['originals', 'outputs', 'thumbnails', 'pdfs'];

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
      final file = File(path);
      if (await file.exists()) await file.delete();
    } on FileSystemException catch (e) {
      logDebug('Could not delete $path', error: e);
    }
  }
}
