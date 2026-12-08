import '../entities/document_detection.dart';
import '../entities/image_analysis.dart';
import '../entities/pixel_rect.dart';
import '../entities/processed_image.dart';
import '../entities/processed_item.dart';
import '../entities/quad.dart';
import '../entities/scan_filter.dart';

/// Image processing pipeline. [id] names the files a step writes, so every
/// file of one history item shares it.
abstract class ImageProcessingRepository {
  /// Runs face detection and OCR once on the image.
  Future<ImageAnalysis> analyze(String imagePath);

  /// Copies the input image into app storage so it outlives the picker cache.
  Future<String> persistOriginal(String imagePath, String id);

  /// Turns every face region black & white; writes the result and a thumbnail.
  Future<ProcessedImage> applyBwFilterToFaces(
    String imagePath,
    List<PixelRect> faces,
    String id,
  );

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

  /// Builds the PDF and thumbnail from a [renderScan] image.
  Future<ProcessedImage> exportDocument(String scanPath, String id);

  /// Deletes files, ignoring ones that are already gone.
  Future<void> deleteFiles(Iterable<String> paths);

  Future<void> saveProcessingResult(ProcessedItem result);

  /// Deletes files no history item uses (e.g. from a scan interrupted by the
  /// app closing). Run at startup.
  Future<void> cleanUpStorage();
}
