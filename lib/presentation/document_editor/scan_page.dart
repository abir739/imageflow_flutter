import 'package:equatable/equatable.dart';

import '../../domain/entities/document_detection.dart';
import '../../domain/entities/quad.dart';
import '../../domain/entities/scan_filter.dart';

/// One page of a scan being edited: its photo, corners, look and previews.
/// Immutable: every change makes a new page, so the Bloc can compare states.
class ScanPage extends Equatable {
  const ScanPage({
    required this.imagePath,
    required this.detection,
    required this.text,
    required this.quad,
    required this.filter,
    this.confirmed = false,
    this.renders = const {},
    this.renderedQuad,
  });

  /// A page as found on its photo, before the user changes anything.
  ScanPage.detected({
    required this.imagePath,
    required this.detection,
    required this.text,
    required this.filter,
  }) : quad = detection.quad,
       confirmed = false,
       renders = const {},
       renderedQuad = null;

  /// The page photo, copied into app storage. Also identifies the page.
  final String imagePath;
  final DocumentDetection detection;

  /// Text recognized on the photo.
  final String text;

  final Quad quad;
  final ScanFilter filter;

  /// True once the user accepted the corners at least once.
  final bool confirmed;

  /// Rendered previews for [renderedQuad], by filter.
  final Map<ScanFilter, String> renders;
  final Quad? renderedQuad;

  /// The preview matching the current corners and look, if rendered.
  String? get scanPath => renderedQuad == quad ? renders[filter] : null;

  /// Best image to show as a thumbnail: the current look, else any preview,
  /// else the photo.
  String get thumbnailPath =>
      scanPath ?? (renders.isEmpty ? imagePath : renders.values.first);

  ScanPage copyWith({Quad? quad, ScanFilter? filter, bool? confirmed}) =>
      ScanPage(
        imagePath: imagePath,
        detection: detection,
        text: text,
        quad: quad ?? this.quad,
        filter: filter ?? this.filter,
        confirmed: confirmed ?? this.confirmed,
        renders: renders,
        renderedQuad: renderedQuad,
      );

  /// This page with a new preview of its current corners and look. Previews
  /// made with other corners are dropped.
  ScanPage withRender(String path) => ScanPage(
    imagePath: imagePath,
    detection: detection,
    text: text,
    quad: quad,
    filter: filter,
    confirmed: confirmed,
    renders: {if (renderedQuad == quad) ...renders, filter: path},
    renderedQuad: quad,
  );

  @override
  List<Object?> get props => [
    imagePath,
    detection,
    text,
    quad,
    filter,
    confirmed,
    renders,
    renderedQuad,
  ];
}
