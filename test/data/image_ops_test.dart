import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_flow/data/image/image_ops.dart';
import 'package:image_flow/domain/entities/pixel_rect.dart';
import 'package:image_flow/domain/errors/processing_exception.dart';

img.Image solid(int w, int h, int r, int g, int b) => img.fill(
  img.Image(width: w, height: h),
  color: img.ColorRgb8(r, g, b),
);

List<int> rgb(img.Image image, int x, int y) {
  final p = image.getPixel(x, y);
  return [p.r.toInt(), p.g.toInt(), p.b.toInt()];
}

void main() {
  group('grayscaleRegions', () {
    test('turns only the face region gray', () {
      final source = solid(100, 100, 255, 0, 0);
      final result = grayscaleRegions(source, const [
        PixelRect(20, 20, 40, 40),
      ]);

      expect(rgb(result, 20, 20), [76, 76, 76]);
      expect(rgb(result, 39, 39), [76, 76, 76]);
      expect(rgb(result, 40, 40), [255, 0, 0]);
      expect(rgb(result, 19, 20), [255, 0, 0]);
      expect(rgb(source, 20, 20), [
        255,
        0,
        0,
      ], reason: 'source is not modified');
    });

    test('a face crossing the left/top edge is clipped, not shifted', () {
      final source = solid(100, 100, 255, 0, 0);
      final result = grayscaleRegions(source, const [
        PixelRect(-20, -10, 30, 50),
      ]);

      expect(rgb(result, 0, 0), [76, 76, 76]);
      expect(rgb(result, 29, 49), [76, 76, 76]);
      expect(rgb(result, 30, 0), [255, 0, 0]);
      expect(rgb(result, 0, 50), [255, 0, 0]);
    });

    test('a region fully outside the image is ignored', () {
      final result = grayscaleRegions(solid(10, 10, 0, 0, 255), const [
        PixelRect(50, 50, 60, 60),
      ]);
      expect(rgb(result, 5, 5), [0, 0, 255]);
    });
  });

  test('makeThumbnail keeps aspect ratio and never upscales', () {
    final thumb = makeThumbnail(solid(1000, 500, 0, 0, 0));
    expect([thumb.width, thumb.height], [200, 100]);
    expect(makeThumbnail(solid(120, 60, 0, 0, 0)).width, 120);
  });

  group('decodeUpright', () {
    test('applies EXIF orientation so coordinates match ML Kit', () {
      final image = solid(40, 20, 0, 0, 0);
      image.exif.imageIfd.orientation = 6; // rotate 90° clockwise
      final decoded = decodeUpright(img.encodeJpg(image));
      expect([decoded.width, decoded.height], [20, 40]);
    });

    test('throws a user-facing error for unreadable bytes', () {
      expect(
        () => decodeUpright(Uint8List.fromList([1, 2, 3, 4])),
        throwsA(isA<ProcessingException>()),
      );
    });
  });
}
