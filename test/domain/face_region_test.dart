import 'package:flutter_test/flutter_test.dart';
import 'package:image_flow/domain/entities/face_region.dart';
import 'package:image_flow/domain/entities/pixel_rect.dart';
import 'package:image_flow/domain/entities/quad.dart';

void main() {
  const box = PixelRect(100, 100, 200, 220);

  test('without a contour, the shape is an ellipse around the box', () {
    final shape = const FaceRegion(bounds: box).shape();
    expect(shape, hasLength(36));
    final xs = shape.map((p) => p.x);
    expect(xs.reduce((a, b) => a < b ? a : b), closeTo(100, 0.5));
    expect(xs.reduce((a, b) => a > b ? a : b), closeTo(200, 0.5));
    // Taller than the box: covers the forehead the box cuts off.
    final ys = shape.map((p) => p.y);
    expect(ys.reduce((a, b) => a < b ? a : b), lessThan(100));
  });

  test('the contour is used when there are enough points', () {
    final outline = [
      for (var i = 0; i < 10; i++) PixelPoint(100.0 + i * 10, 150),
    ];
    final face = FaceRegion(bounds: box, outline: outline);
    expect(face.shape(), outline);
  });

  test('a too short contour falls back to the ellipse', () {
    final face = FaceRegion(
      bounds: box,
      outline: const [PixelPoint(0, 0), PixelPoint(1, 1)],
    );
    expect(face.shape(), hasLength(36));
  });

  test('grow scales the shape around its center', () {
    const outline = [
      PixelPoint(0, 0),
      PixelPoint(10, 0),
      PixelPoint(20, 0),
      PixelPoint(20, 10),
      PixelPoint(20, 20),
      PixelPoint(10, 20),
      PixelPoint(0, 20),
      PixelPoint(0, 10),
    ];
    final grown = const FaceRegion(
      bounds: PixelRect(0, 0, 20, 20),
      outline: outline,
    ).shape(grow: 2);
    expect(grown.first, const PixelPoint(-10, -10));
    expect(grown[4], const PixelPoint(30, 30));
  });

  test('size is the longer box side', () {
    expect(const FaceRegion(bounds: box).size, 120);
  });
}
