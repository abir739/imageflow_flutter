import '../entities/document_detection.dart';
import '../entities/face_effect.dart';
import '../entities/face_region.dart';
import '../entities/image_analysis.dart';
import '../entities/pixel_rect.dart';
import '../entities/processed_image.dart';
import '../entities/processed_item.dart';
import '../entities/quad.dart';
import '../entities/rendered_image.dart';
import '../entities/scan_filter.dart';

/// Image processing pipeline. [id] names the files a step writes, so every
/// file of one history item shares it.
abstract class ImageProcessingRepository {
  /// Runs face detection and OCR once on the image.
  Future<ImageAnalysis> analyze(String imagePath);

  /// Copies the input image into app storage so it outlives the picker cache.
  Future<String> persistOriginal(String imagePath, String id);

  /// Applies [effect] to [faces] and writes a temporary preview, which
  /// [exportImage] turns into the saved result.
  Future<RenderedImage> renderFaces(
    String imagePath,
    List<FaceRegion> faces,
    FaceEffect effect,
    String id,
  );

  /// Saves a [renderFaces] preview as the result image, with a thumbnail.
  Future<ProcessedImage> exportImage(String renderPath, String id);

  /// Proposes the page corners. [textBoxes] help pick the right outline and
  /// are the fallback when no outline is found.
  Future<DocumentDetection> detectDocument(
    String imagePath,
    List<PixelRect> textBoxes,
  );

  /// Flattens the page inside [quad] and applies [filter]. Returns a
  /// temporary image for preview and for [exportDocument].
  Future<String> renderScan(
    String imagePath,
    Quad quad,
    ScanFilter filter,
    String id,
  );

  /// Builds one PDF from [renderScan] images, one page each in order, and a
  /// thumbnail of the first page.
  Future<ProcessedImage> exportDocument(List<String> scanPaths, String id);

  /// Deletes files, ignoring ones that are already gone.
  Future<void> deleteFiles(Iterable<String> paths);

  Future<void> saveProcessingResult(ProcessedItem result);

  /// Deletes files no history item uses (e.g. from a scan interrupted by the
  /// app closing). Run at startup.
  Future<void> cleanUpStorage();
}
