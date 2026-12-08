import 'package:flutter_test/flutter_test.dart';
import 'package:image_flow/domain/entities/pixel_rect.dart';
import 'package:image_flow/domain/entities/quad.dart';

const p = PixelPoint.new;

void main() {
  const square = Quad(
    PixelPoint(0, 0),
    PixelPoint(100, 0),
    PixelPoint(100, 100),
    PixelPoint(0, 100),
  );

  test('ordered sorts shuffled corners clockwise from top-left', () {
    final q = Quad.ordered([
      p(950, 1400),
      p(200, 150),
      p(150, 1300),
      p(1000, 250),
    ]);
    expect(q, Quad(p(200, 150), p(1000, 250), p(950, 1400), p(150, 1300)));
  });

  test('fromRect, area and outputSize', () {
    final q = Quad.fromRect(const PixelRect(10, 20, 110, 70));
    expect(q.area, 100 * 50);
    expect(q.outputSize, (100, 50));
  });

  test('outputSize uses the longer of opposite edges', () {
    final trapezoid = Quad(p(20, 0), p(80, 0), p(100, 200), p(0, 200));
    final (w, h) = trapezoid.outputSize;
    expect(w, 100);
    expect(h, closeTo(201, 1));
  });

  test('convexity: a twisted quad is rejected', () {
    expect(square.isConvex, isTrue);
    final twisted = square.withCorner(2, p(0, 100)).withCorner(3, p(100, 100));
    expect(twisted.isConvex, isFalse);
  });

  test('a collapsed quad (zero area) is not convex', () {
    final flat = Quad(p(0, 0), p(50, 0), p(100, 0), p(10, 0));
    expect(flat.isConvex, isFalse);
  });

  test('contains', () {
    expect(square.contains(p(50, 50)), isTrue);
    expect(square.contains(p(150, 50)), isFalse);
  });

  test('scale and clampTo', () {
    expect(square.scale(2).bottomRight, p(200, 200));
    final out = Quad(p(-5, -5), p(120, 0), p(120, 130), p(0, 100));
    expect(out.clampTo(100, 100).corners, [
      p(0, 0),
      p(100, 0),
      p(100, 100),
      p(0, 100),
    ]);
  });
}
