import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../../domain/entities/pixel_rect.dart';
import '../../domain/errors/processing_exception.dart';

// Pure pixel operations: no file IO, no platform channels. They run inside
// background isolates and are unit-tested with synthetic images.

/// Decodes [bytes] and applies the EXIF orientation, so pixel coordinates
/// match the upright image ML Kit analyzed.
img.Image decodeUpright(Uint8List bytes) {
  img.Image? image;
  try {
    image = img.decodeImage(bytes);
  } on RangeError {
    // Truncated or corrupt files make some decoders read past the end.
  }
  if (image == null) throw const ProcessingException.unreadableImage();
  return img.bakeOrientation(image);
}

/// Copy of [source] where every pixel inside [regions] is grayscale.
/// Regions that extend past the image edge are clipped, not shifted.
img.Image grayscaleRegions(img.Image source, List<PixelRect> regions) {
  final result = img.Image.from(source);
  for (final region in regions) {
    final r = region.clampTo(result.width, result.height);
    if (r.isEmpty) continue;
    for (var y = r.top; y < r.bottom; y++) {
      for (var x = r.left; x < r.right; x++) {
        final p = result.getPixel(x, y);
        final l = (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round();
        p
          ..r = l
          ..g = l
          ..b = l;
      }
    }
  }
  return result;
}

/// Thumbnail at most [maxWidth] wide, keeping the aspect ratio.
img.Image makeThumbnail(img.Image image, {int maxWidth = 200}) =>
    img.copyResize(image, width: math.min(maxWidth, image.width));
