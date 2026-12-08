import 'dart:math' as math;

/// Axis-aligned rectangle in image pixel coordinates (right/bottom exclusive).
///
/// Plain Dart on purpose: the domain layer stays free of ML Kit and dart:ui
/// types, and instances can be sent to background isolates.
class PixelRect {
  const PixelRect(this.left, this.top, this.right, this.bottom);

  const PixelRect.fromLTWH(int left, int top, int width, int height)
    : this(left, top, left + width, top + height);

  final int left;
  final int top;
  final int right;
  final int bottom;

  int get width => right - left;
  int get height => bottom - top;
  bool get isEmpty => width <= 0 || height <= 0;

  /// Part of this rectangle that lies inside a [width] x [height] image.
  /// May be empty when the rectangle is entirely outside.
  PixelRect clampTo(int width, int height) => PixelRect(
    left.clamp(0, width),
    top.clamp(0, height),
    right.clamp(0, width),
    bottom.clamp(0, height),
  );

  /// Grows the rectangle by [delta] pixels on every side.
  PixelRect inflate(int delta) =>
      PixelRect(left - delta, top - delta, right + delta, bottom + delta);

  /// Smallest rectangle containing all [rects], or null when there are none.
  static PixelRect? union(Iterable<PixelRect> rects) {
    PixelRect? result;
    for (final r in rects) {
      result = result == null
          ? r
          : PixelRect(
              math.min(result.left, r.left),
              math.min(result.top, r.top),
              math.max(result.right, r.right),
              math.max(result.bottom, r.bottom),
            );
    }
    return result;
  }

  @override
  bool operator ==(Object other) =>
      other is PixelRect &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);

  @override
  String toString() => 'PixelRect($left, $top, $right, $bottom)';
}
