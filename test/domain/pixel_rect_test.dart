import 'package:flutter_test/flutter_test.dart';
import 'package:image_flow/domain/entities/pixel_rect.dart';

void main() {
  test('fromLTWH and size getters', () {
    const r = PixelRect.fromLTWH(10, 20, 30, 40);
    expect(r, const PixelRect(10, 20, 40, 60));
    expect(r.width, 30);
    expect(r.height, 40);
    expect(r.isEmpty, isFalse);
  });

  test('clampTo clips a rectangle that crosses the image edge', () {
    expect(
      const PixelRect(-20, -5, 50, 120).clampTo(100, 100),
      const PixelRect(0, 0, 50, 100),
    );
  });

  test('clampTo gives an empty rectangle when fully outside', () {
    expect(const PixelRect(150, 10, 200, 20).clampTo(100, 100).isEmpty, isTrue);
  });

  test('inflate grows every side', () {
    expect(
      const PixelRect(10, 10, 20, 20).inflate(5),
      const PixelRect(5, 5, 25, 25),
    );
  });

  test('union covers all rectangles, null for none', () {
    expect(PixelRect.union([]), isNull);
    expect(
      PixelRect.union(const [
        PixelRect(10, 50, 20, 60),
        PixelRect(40, 5, 45, 15),
      ]),
      const PixelRect(10, 5, 45, 60),
    );
  });
}
