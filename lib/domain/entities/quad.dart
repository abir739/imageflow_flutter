import 'dart:math' as math;

import 'pixel_rect.dart';

/// Point in image pixel coordinates.
class PixelPoint {
  const PixelPoint(this.x, this.y);

  final double x;
  final double y;

  double distanceTo(PixelPoint o) => math.sqrt(_sq(x - o.x) + _sq(y - o.y));

  @override
  bool operator ==(Object other) =>
      other is PixelPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() =>
      'PixelPoint(${x.toStringAsFixed(1)}, ${y.toStringAsFixed(1)})';
}

double _sq(double v) => v * v;

/// The four corners of a document page, in image pixel coordinates,
/// clockwise from the top-left.
class Quad {
  const Quad(this.topLeft, this.topRight, this.bottomRight, this.bottomLeft);

  factory Quad.fromRect(PixelRect r) => Quad(
    PixelPoint(r.left.toDouble(), r.top.toDouble()),
    PixelPoint(r.right.toDouble(), r.top.toDouble()),
    PixelPoint(r.right.toDouble(), r.bottom.toDouble()),
    PixelPoint(r.left.toDouble(), r.bottom.toDouble()),
  );

  /// Orders 4 unordered corners: top-left has the smallest x+y, bottom-right
  /// the largest; top-right has the largest x-y, bottom-left the smallest.
  factory Quad.ordered(List<PixelPoint> points) {
    assert(points.length == 4, 'a quad needs 4 points');
    PixelPoint by(double Function(PixelPoint) key, {required bool max}) =>
        points.reduce((a, b) => (key(a) > key(b)) == max ? a : b);
    return Quad(
      by((p) => p.x + p.y, max: false),
      by((p) => p.x - p.y, max: true),
      by((p) => p.x + p.y, max: true),
      by((p) => p.x - p.y, max: false),
    );
  }

  final PixelPoint topLeft;
  final PixelPoint topRight;
  final PixelPoint bottomRight;
  final PixelPoint bottomLeft;

  List<PixelPoint> get corners => [topLeft, topRight, bottomRight, bottomLeft];

  /// Copy with corner [index] (see [corners]) moved to [point].
  Quad withCorner(int index, PixelPoint point) {
    final c = corners..[index] = point;
    return Quad(c[0], c[1], c[2], c[3]);
  }

  Quad scale(double factor) => Quad._fromList([
    for (final p in corners) PixelPoint(p.x * factor, p.y * factor),
  ]);

  /// Keeps every corner inside a [width] x [height] image.
  Quad clampTo(int width, int height) => Quad._fromList([
    for (final p in corners)
      PixelPoint(
        p.x.clamp(0, width.toDouble()),
        p.y.clamp(0, height.toDouble()),
      ),
  ]);

  Quad._fromList(List<PixelPoint> c) : this(c[0], c[1], c[2], c[3]);

  /// Area enclosed by the corners (shoelace formula).
  double get area {
    final c = corners;
    var sum = 0.0;
    for (var i = 0; i < 4; i++) {
      final a = c[i], b = c[(i + 1) % 4];
      sum += a.x * b.y - b.x * a.y;
    }
    return sum.abs() / 2;
  }

  /// True when every turn goes the same way, i.e. the page is not twisted
  /// or folded inward. Perspective correction needs a convex quad.
  bool get isConvex {
    final signs = _turns().map((t) => t.sign).toSet()..remove(0.0);
    return signs.length == 1 && area > 0;
  }

  /// Whether [p] lies inside this (convex) quad.
  bool contains(PixelPoint p) {
    final c = corners;
    final signs = <double>{};
    for (var i = 0; i < 4; i++) {
      final a = c[i], b = c[(i + 1) % 4];
      final cross = (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x);
      if (cross != 0) signs.add(cross.sign);
    }
    return signs.length <= 1;
  }

  /// Size of the flattened page: the longer of each pair of opposite edges.
  (int, int) get outputSize => (
    math
        .max(topLeft.distanceTo(topRight), bottomLeft.distanceTo(bottomRight))
        .round()
        .clamp(1, 1 << 14),
    math
        .max(topLeft.distanceTo(bottomLeft), topRight.distanceTo(bottomRight))
        .round()
        .clamp(1, 1 << 14),
  );

  Iterable<double> _turns() sync* {
    final c = corners;
    for (var i = 0; i < 4; i++) {
      final a = c[i], b = c[(i + 1) % 4], d = c[(i + 2) % 4];
      yield (b.x - a.x) * (d.y - b.y) - (b.y - a.y) * (d.x - b.x);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Quad &&
      other.topLeft == topLeft &&
      other.topRight == topRight &&
      other.bottomRight == bottomRight &&
      other.bottomLeft == bottomLeft;

  @override
  int get hashCode => Object.hash(topLeft, topRight, bottomRight, bottomLeft);

  @override
  String toString() => 'Quad($topLeft, $topRight, $bottomRight, $bottomLeft)';
}
