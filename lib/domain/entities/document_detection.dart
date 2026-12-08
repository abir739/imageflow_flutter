import 'quad.dart';

/// How the page corners were found, best first.
enum DetectionSource {
  /// Outline found from edges (page on a contrasting background).
  edges,

  /// Bright paper separated from a darker background.
  paperContrast,

  /// No outline; area around the recognized text.
  text,

  /// Nothing usable; the whole image.
  fullImage;

  /// True when the corners come from an actual page outline.
  bool get foundPage => this == edges || this == paperContrast;
}

/// Page corners proposed for an image, with the image's upright size.
class DocumentDetection {
  const DocumentDetection({
    required this.imageWidth,
    required this.imageHeight,
    required this.quad,
    required this.source,
  });

  final int imageWidth;
  final int imageHeight;
  final Quad quad;
  final DetectionSource source;
}
