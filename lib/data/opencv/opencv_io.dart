import 'dart:io';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../domain/errors/processing_exception.dart';

/// Reads an image as BGR with its EXIF orientation applied (OpenCV's default),
/// matching the upright coordinates ML Kit reports.
cv.Mat readUpright(String path) {
  final image = cv.imread(path, flags: cv.IMREAD_COLOR);
  if (image.isEmpty) throw const ProcessingException.unreadableImage();
  return image;
}

/// Writes a JPEG. OpenCV writes pixels only: no EXIF, so no GPS location,
/// camera model or capture time leaves the app with a saved image.
void writeJpg(String path, cv.Mat image, {required int quality}) {
  final ok = cv.imwrite(
    path,
    image,
    params: cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, quality]),
  );
  if (!ok) throw FileSystemException('Could not write image', path);
}

/// Copy at most [maxWidth] wide, keeping the aspect ratio.
cv.Mat thumbnailOf(cv.Mat image, {int maxWidth = 200}) {
  if (image.cols <= maxWidth) return image;
  final h = (image.rows * maxWidth / image.cols).round();
  return cv.resize(image, (maxWidth, h), interpolation: cv.INTER_AREA);
}
