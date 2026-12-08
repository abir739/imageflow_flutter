import 'face_region.dart';
import 'pixel_rect.dart';
import 'processing_type.dart';

/// Everything the ML step found in one image. Computed once, then reused by
/// every later step so face detection and OCR never run twice.
class ImageAnalysis {
  const ImageAnalysis({
    required this.faces,
    required this.textBoxes,
    required this.text,
  });

  /// Each detected face.
  final List<FaceRegion> faces;

  /// Bounding box of each recognized word.
  final List<PixelRect> textBoxes;

  /// Full recognized text.
  final String text;

  ProcessingType get type => classifyContent(
    faces: [for (final f in faces) f.bounds],
    textBoxes: textBoxes,
  );
}

/// Fewer recognized words than this never outweigh a face.
const minDocumentWords = 5;

/// Text must cover this many times the face area to count as a document.
const textOverFaceAreaRatio = 2;

/// Decides how an image is processed by comparing how much of the picture is
/// faces and how much is text:
/// - faces only -> face, text only -> document;
/// - both -> document when there are at least [minDocumentWords] words covering
///   at least [textOverFaceAreaRatio] times the face area (a screenshot with
///   small avatars), otherwise face (a selfie with a logo on the T-shirt).
ProcessingType classifyContent({
  required List<PixelRect> faces,
  required List<PixelRect> textBoxes,
}) {
  if (faces.isEmpty) {
    return textBoxes.isEmpty ? ProcessingType.unknown : ProcessingType.document;
  }
  if (textBoxes.length < minDocumentWords) return ProcessingType.face;

  final faceArea = _totalArea(faces);
  final textArea = _totalArea(textBoxes);
  return textArea >= faceArea * textOverFaceAreaRatio
      ? ProcessingType.document
      : ProcessingType.face;
}

int _totalArea(List<PixelRect> rects) =>
    rects.fold(0, (sum, r) => sum + (r.isEmpty ? 0 : r.width * r.height));
