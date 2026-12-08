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

  group('findDocumentBounds', () {
    test('finds the white sheet around the text on a dark table', () {
      final image = solid(400, 400, 40, 40, 40);
      img.fillRect(
        image,
        x1: 100,
        y1: 100,
        x2: 299,
        y2: 299,
        color: img.ColorRgb8(250, 250, 250),
      );

      final bounds = findDocumentBounds(image, const [
        PixelRect(150, 150, 250, 200),
        PixelRect(150, 200, 230, 250),
      ]);

      // Paper is x/y 100..299 (right/bottom exclusive 300), plus padding.
      expect(bounds, const PixelRect(90, 90, 310, 310));
    });

    test('never grows more than maxPaperMargin past the text', () {
      final image = solid(800, 800, 255, 255, 255);
      final bounds = findDocumentBounds(image, const [
        PixelRect(300, 300, 500, 500),
      ]);

      const m = maxPaperMargin + cropPadding;
      expect(bounds, const PixelRect(300 - m, 300 - m, 500 + m, 500 + m));
    });

    test('stays inside the image when the paper touches the edges', () {
      final image = solid(200, 200, 255, 255, 255);
      final bounds = findDocumentBounds(image, const [
        PixelRect(20, 20, 180, 180),
      ]);
      expect(bounds, const PixelRect(0, 0, 200, 200));
    });

    test('returns null without text or for a tiny text area', () {
      final image = solid(200, 200, 255, 255, 255);
      expect(findDocumentBounds(image, const []), isNull);
      expect(
        findDocumentBounds(image, const [PixelRect(10, 10, 30, 30)]),
        isNull,
      );
    });
  });

  test('cropTo crops, and keeps the image when bounds are null', () {
    final image = solid(100, 80, 0, 0, 0);
    final cropped = cropTo(image, const PixelRect(10, 10, 60, 30));
    expect([cropped.width, cropped.height], [50, 20]);
    expect(identical(cropTo(image, null), image), isTrue);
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
