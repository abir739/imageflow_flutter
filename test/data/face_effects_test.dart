import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_flow/data/faces/face_effects.dart';
import 'package:image_flow/data/faces/face_jobs.dart';
import 'package:image_flow/domain/entities/face_effect.dart';
import 'package:image_flow/domain/entities/face_region.dart';
import 'package:image_flow/domain/entities/pixel_rect.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;
import 'package:path/path.dart' as p;

const face = FaceRegion(bounds: PixelRect(100, 100, 220, 240));

cv.Mat solidRed() =>
    cv.Mat.fromScalar(400, 400, cv.MatType.CV_8UC3, cv.Scalar(0, 0, 255));

/// 4 px checkerboard: lots of detail that blur and pixelate must destroy.
cv.Mat checkerboard() {
  final m = cv.Mat.fromScalar(400, 400, cv.MatType.CV_8UC3, cv.Scalar.all(0));
  for (var y = 0; y < 400; y += 4) {
    for (var x = (y ~/ 4).isEven ? 0 : 4; x < 400; x += 8) {
      cv.rectangle(m, cv.Rect(x, y, 4, 4), cv.Scalar.all(255), thickness: -1);
    }
  }
  return m;
}

/// Standard deviation of the gray values inside [r]: detail left there.
double detail(cv.Mat image, PixelRect r) {
  final gray = cv.cvtColor(image, cv.COLOR_BGR2GRAY);
  final (_, std) = cv.meanStdDev(
    gray.region(cv.Rect(r.left, r.top, r.width, r.height)),
  );
  return std.val1;
}

List<int> bgr(cv.Mat m, int x, int y) {
  final v = m.at<cv.Vec3b>(y, x);
  return [v.val1, v.val2, v.val3];
}

void main() {
  const center = PixelRect(140, 150, 180, 190);
  const outside = PixelRect(300, 300, 360, 360);

  test('B&W turns the face gray and leaves the rest untouched', () {
    final out = applyFaceEffect(solidRed(), [face], FaceEffect.blackWhite);
    final c = bgr(out, 160, 170);
    expect(c[0], c[2], reason: 'gray: blue == red');
    expect(bgr(out, 350, 350), [0, 0, 255]);
  });

  test('blur removes the detail inside the face only', () {
    final src = checkerboard();
    final out = applyFaceEffect(src, [face], FaceEffect.blur);
    expect(detail(src, center), greaterThan(100));
    expect(detail(out, center), lessThan(10));
    expect(detail(out, outside), detail(src, outside));
  });

  test('pixelate turns the face into flat blocks', () {
    final out = applyFaceEffect(checkerboard(), [face], FaceEffect.pixelate);
    // Block size is 140 ~/ 8 = 17 px: a 6 px square inside a block is flat.
    expect(detail(out, const PixelRect(150, 160, 156, 166)), lessThan(1));
  });

  test('privacy effects also cover the forehead and chin edges', () {
    final src = checkerboard();
    final out = applyFaceEffect(src, [face], FaceEffect.blur);
    // Just inside the top and bottom of the detector box.
    expect(detail(out, const PixelRect(150, 102, 170, 112)), lessThan(30));
    expect(detail(out, const PixelRect(150, 226, 170, 236)), lessThan(30));
  });

  test('the edge is soft, not a hard cut', () {
    final out = applyFaceEffect(solidRed(), [face], FaceEffect.blackWhite);
    // Walking left from the center, red rises gradually, not in one step.
    final reds = [for (var x = 160; x >= 80; x -= 4) bgr(out, x, 170)];
    final partial = reds.where((c) => c[0] > 5 && c[0] < 70).length;
    expect(partial, greaterThan(0));
  });

  test('a face crossing the image edge is processed, not skipped', () {
    final out = applyFaceEffect(solidRed(), const [
      FaceRegion(bounds: PixelRect(-40, -40, 60, 60)),
    ], FaceEffect.blackWhite);
    final c = bgr(out, 5, 5);
    expect(c[0], c[2]);
  });

  test('no faces returns an identical copy', () {
    final src = solidRed();
    final out = applyFaceEffect(src, const [], FaceEffect.blur);
    expect(bgr(out, 10, 10), bgr(src, 10, 10));
  });

  test('saved images carry no location or camera data', () async {
    final dir = Directory.systemTemp.createTempSync('imageflow_faces');
    addTearDown(() => dir.deleteSync(recursive: true));
    String f(String name) => p.join(dir.path, name);

    final photo = img.Image(width: 400, height: 400);
    photo.exif.imageIfd.make = 'TestCam';
    photo.exif.gpsIfd.setGpsLocation(latitude: 36.8, longitude: 10.18);
    File(f('photo.jpg')).writeAsBytesSync(img.encodeJpg(photo));
    expect(
      img.decodeJpgExif(File(f('photo.jpg')).readAsBytesSync())!.gpsIfd.isEmpty,
      isFalse,
      reason: 'the test photo has a location',
    );

    final (w, h) = await renderFacesInBackground((
      imagePath: f('photo.jpg'),
      faces: [face],
      effect: FaceEffect.blur,
      outputPath: f('render.jpg'),
    ));
    await exportImageInBackground((
      renderPath: f('render.jpg'),
      outputPath: f('out.jpg'),
      thumbnailPath: f('thumb.jpg'),
    ));

    expect([w, h], [400, 400]);
    for (final name in ['out.jpg', 'thumb.jpg']) {
      final exif = img.decodeJpgExif(File(f(name)).readAsBytesSync());
      expect(exif == null || exif.isEmpty, isTrue, reason: name);
    }
  });
}
