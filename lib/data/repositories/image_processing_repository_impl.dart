import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/logger.dart';
import '../../domain/entities/document_detection.dart';
import '../../domain/entities/face_effect.dart';
import '../../domain/entities/face_region.dart';
import '../../domain/entities/image_analysis.dart';
import '../../domain/entities/pixel_rect.dart';
import '../../domain/entities/processed_image.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/entities/quad.dart';
import '../../domain/entities/rendered_image.dart';
import '../../domain/entities/scan_filter.dart';
import '../../domain/repositories/history_repository.dart';
import '../../domain/repositories/image_processing_repository.dart';
import '../datasources/ml_kit_data_source.dart';
import '../faces/face_jobs.dart';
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
  Future<RenderedImage> renderFaces(
    String imagePath,
    List<FaceRegion> faces,
    FaceEffect effect,
    String id,
  ) async {
    final job = (
      imagePath: imagePath,
      faces: faces,
      effect: effect,
      outputPath: await _tempPath('faces_${id}_${effect.name}'),
    );
    final (width, height) = await renderFacesInBackground(job);
    return RenderedImage(path: job.outputPath, width: width, height: height);
  }

  @override
  Future<ProcessedImage> exportImage(String renderPath, String id) async {
    final job = (
      renderPath: renderPath,
      outputPath: p.join(await _appDir('outputs'), 'face_$id.jpg'),
      thumbnailPath: p.join(await _appDir('thumbnails'), 'thumb_$id.jpg'),
    );
    await exportImageInBackground(job);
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
    final outputPath = await _tempPath('scan_${id}_${filter.name}');
    await renderScanInBackground((
      imagePath: imagePath,
      quad: quad,
      filter: filter,
      outputPath: outputPath,
    ));
    return outputPath;
  }

  @override
  Future<ProcessedImage> exportDocument(
    List<String> scanPaths,
    String id,
  ) async {
    final job = (
      scanPaths: scanPaths,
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
        temp: ['scan_', 'faces_', 'enhanced_', 'cropped_', 'grayscale_'],
      },
    );
    if (deleted > 0) logDebug('Storage cleanup: deleted $deleted file(s)');
  }

  /// Unique temporary JPEG path. A new name per render, so Image.file never
  /// shows a cached older preview.
  Future<String> _tempPath(String prefix) async => p.join(
    (await getTemporaryDirectory()).path,
    '${prefix}_${DateTime.now().microsecondsSinceEpoch}.jpg',
  );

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
