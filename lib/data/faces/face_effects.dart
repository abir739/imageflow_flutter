import 'dart:math' as math;

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../domain/entities/face_effect.dart';
import '../../domain/entities/face_region.dart';
import '../../domain/entities/pixel_rect.dart';

// Face effects with OpenCV, on in-memory BGR images. Each face is processed
// in its own region of interest, so cost depends on face size, not photo size.

/// Copy of [image] with [effect] applied inside each face's shape, with a
/// soft edge. Faces are processed in order; overlaps blend naturally.
cv.Mat applyFaceEffect(
  cv.Mat image,
  List<FaceRegion> faces,
  FaceEffect effect,
) {
  final result = image.clone();
  for (final face in faces) {
    _applyToFace(image, result, face, effect);
  }
  return result;
}

/// Width of the soft edge, as a share of the face size.
const featherRatio = 0.12;

void _applyToFace(
  cv.Mat source,
  cv.Mat result,
  FaceRegion face,
  FaceEffect effect,
) {
  final shape = face.shape(grow: effect.coverage);
  final feather = _odd(math.max(3, (face.size * featherRatio).round()));

  // Region around the shape, with room for the soft edge.
  final shapeBox = PixelRect.union([
    for (final p in shape)
      PixelRect(p.x.floor(), p.y.floor(), p.x.ceil(), p.y.ceil()),
  ])!;
  final box = shapeBox.inflate(feather).clampTo(source.cols, source.rows);
  if (box.isEmpty) return;
  final rect = cv.Rect(box.left, box.top, box.width, box.height);

  final effected = _effect(source.region(rect), effect, face.size);

  final mask = cv.Mat.zeros(box.height, box.width, cv.MatType.CV_8UC1);
  cv.fillPoly(
    mask,
    cv.VecVecPoint.fromList([
      [
        for (final p in shape)
          cv.Point((p.x - box.left).round(), (p.y - box.top).round()),
      ],
    ]),
    cv.Scalar.all(255),
  );
  final softMask = cv.gaussianBlur(mask, (feather, feather), 0);

  final target = result.region(rect);
  _blend(target, effected, softMask).copyTo(target);
}

cv.Mat _effect(cv.Mat region, FaceEffect effect, int faceSize) {
  switch (effect) {
    case FaceEffect.blackWhite:
      return cv.cvtColor(
        cv.cvtColor(region, cv.COLOR_BGR2GRAY),
        cv.COLOR_GRAY2BGR,
      );
    case FaceEffect.blur:
      // Kernel about 40% of the face: features are unrecognizable.
      final k = _odd((faceSize * 0.4).round().clamp(3, 301));
      return cv.gaussianBlur(cv.gaussianBlur(region, (k, k), 0), (k, k), 0);
    case FaceEffect.pixelate:
      // About 8 blocks across the face.
      final block = math.max(4, faceSize ~/ 8);
      final small = cv.resize(region, (
        math.max(1, region.cols ~/ block),
        math.max(1, region.rows ~/ block),
      ), interpolation: cv.INTER_AREA);
      return cv.resize(small, (
        region.cols,
        region.rows,
      ), interpolation: cv.INTER_NEAREST);
  }
}

/// base + (effect - base) * mask, with mask in 0..255.
cv.Mat _blend(cv.Mat base, cv.Mat effect, cv.Mat mask) {
  final alpha = mask.convertTo(cv.MatType.CV_32FC1, alpha: 1 / 255);
  final alpha3 = cv.merge(cv.VecMat.fromList([alpha, alpha, alpha]));
  final baseF = base.convertTo(cv.MatType.CV_32FC3);
  final effectF = effect.convertTo(cv.MatType.CV_32FC3);
  final mixed = cv.add(baseF, cv.multiply(cv.subtract(effectF, baseF), alpha3));
  return mixed.convertTo(cv.MatType.CV_8UC3);
}

int _odd(int v) => v.isOdd ? v : v + 1;
