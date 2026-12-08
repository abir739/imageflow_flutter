import 'dart:math' as math;

import 'pixel_rect.dart';
import 'quad.dart';

/// A detected face, in upright image pixel coordinates.
class FaceRegion {
  const FaceRegion({required this.bounds, this.outline = const []});

  /// Bounding box reported by the detector.
  final PixelRect bounds;

  /// Face oval from the detector's contour, clockwise; empty when the
  /// detector gave no contour for this face.
  final List<PixelPoint> outline;

  /// Fewer contour points than this are not a usable outline.
  static const minOutlinePoints = 8;

  /// Polygon covering the face, grown by [grow] around its center (1 = as
  /// detected). Uses the contour when available, otherwise an ellipse in the
  /// bounding box, slightly taller because boxes cut off the forehead.
  List<PixelPoint> shape({double grow = 1}) {
    if (outline.length >= minOutlinePoints) {
      final cx =
          outline.map((p) => p.x).reduce((a, b) => a + b) / outline.length;
      final cy =
          outline.map((p) => p.y).reduce((a, b) => a + b) / outline.length;
      return [
        for (final p in outline)
          PixelPoint(cx + (p.x - cx) * grow, cy + (p.y - cy) * grow),
      ];
    }
    final cx = (bounds.left + bounds.right) / 2;
    final cy = (bounds.top + bounds.bottom) / 2 - bounds.height * 0.05;
    final rx = bounds.width / 2 * grow;
    final ry = bounds.height / 2 * 1.15 * grow;
    const steps = 36;
    return [
      for (var i = 0; i < steps; i++)
        PixelPoint(
          cx + rx * math.cos(2 * math.pi * i / steps),
          cy + ry * math.sin(2 * math.pi * i / steps),
        ),
    ];
  }

  /// Longer side of the bounding box: the face's scale.
  int get size => math.max(bounds.width, bounds.height);
}
