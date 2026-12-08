import '../entities/image_analysis.dart';
import '../entities/pixel_rect.dart';
import '../entities/processed_image.dart';
import '../entities/processed_item.dart';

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

  /// Crops to the paper around [textBoxes] and enhances contrast. The output is
  /// a temporary image meant for [generatePdf]; the thumbnail is permanent.
  Future<ProcessedImage> enhanceDocument(
    String imagePath,
    List<PixelRect> textBoxes,
    String id,
  );

  /// Builds a one-page PDF from the image written by [enhanceDocument], then
  /// deletes that temporary image.
  Future<String> generatePdf(String enhancedImagePath, String id);

  Future<void> saveProcessingResult(ProcessedItem result);
}
