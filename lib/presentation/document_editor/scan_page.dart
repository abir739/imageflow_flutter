import '../../domain/entities/document_detection.dart';
import '../../domain/entities/quad.dart';
import '../../domain/entities/scan_filter.dart';

/// One page of a scan being edited: its photo, corners, look and previews.
class ScanPage {
  ScanPage({
    required this.imagePath,
    required this.detection,
    required this.text,
    required this.filter,
  }) : quad = detection.quad;

  /// The page photo, copied into app storage.
  final String imagePath;
  final DocumentDetection detection;

  /// Text recognized on the photo.
  final String text;

  Quad quad;
  ScanFilter filter;

  /// True once the user accepted the corners at least once.
  bool confirmed = false;

  /// Rendered previews for [renderedQuad], by filter.
  final renders = <ScanFilter, String>{};
  Quad? renderedQuad;

  /// The preview matching the current corners and look, if rendered.
  String? get scanPath => renderedQuad == quad ? renders[filter] : null;

  /// Best image to show as a thumbnail: the current look, else any preview,
  /// else the photo.
  String get thumbnailPath =>
      scanPath ?? (renders.isEmpty ? imagePath : renders.values.first);
}
