import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_flow/data/image/image_jobs.dart';
import 'package:image_flow/domain/entities/pixel_rect.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory dir;
  String file(String name) => p.join(dir.path, name);

  setUp(() => dir = Directory.systemTemp.createTempSync('imageflow_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  void writeJpg(String path, img.Image image) =>
      File(path).writeAsBytesSync(img.encodeJpg(image, quality: 100));

  test(
    'face job writes the filtered image and a thumbnail, in an isolate',
    () async {
      final input = img.fill(
        img.Image(width: 400, height: 300),
        color: img.ColorRgb8(255, 0, 0),
      );
      writeJpg(file('in.jpg'), input);

      await faceFilterInBackground((
        inputPath: file('in.jpg'),
        faces: const [PixelRect(0, 0, 100, 100)],
        outputPath: file('out.jpg'),
        thumbnailPath: file('thumb.jpg'),
      ));

      final out = img.decodeJpg(File(file('out.jpg')).readAsBytesSync())!;
      final face = out.getPixel(50, 50);
      final rest = out.getPixel(300, 200);
      expect((face.r - face.g).abs(), lessThan(10), reason: 'face is gray');
      expect(rest.r - rest.g, greaterThan(200), reason: 'background stays red');

      final thumb = img.decodeJpg(File(file('thumb.jpg')).readAsBytesSync())!;
      expect(thumb.width, 200);
    },
  );
}
