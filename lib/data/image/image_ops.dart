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

/// Finds the sheet of paper around the recognized words: starts from the text
/// area and grows outward while the pixels still match the paper color.
///
/// Returns null when the text area is too small to be a document.
PixelRect? findDocumentBounds(img.Image image, List<PixelRect> textBoxes) {
  final union = PixelRect.union(textBoxes);
  if (union == null) return null;
  final text = union.clampTo(image.width, image.height);
  if (text.width < minTextSize || text.height < minTextSize) return null;

  final paper = _averageColorAround(image, text);
  bool isPaper(img.Pixel p) =>
      (p.r - paper[0]).abs() < paperColorTolerance &&
      (p.g - paper[1]).abs() < paperColorTolerance &&
      (p.b - paper[2]).abs() < paperColorTolerance;

  // A column/row counts as paper when >= 70% of its sampled pixels match.
  bool columnIsPaper(int x) => _mostlyPaper(
    [for (var y = text.top; y < text.bottom; y += _sampleStep) (x, y)],
    image,
    isPaper,
  );
  bool rowIsPaper(int y) => _mostlyPaper(
    [for (var x = text.left; x < text.right; x += _sampleStep) (x, y)],
    image,
    isPaper,
  );

  var left = text.left;
  while (left > 0 &&
      text.left - left < maxPaperMargin &&
      columnIsPaper(left - 1)) {
    left--;
  }
  var right = text.right;
  while (right < image.width &&
      right - text.right < maxPaperMargin &&
      columnIsPaper(right)) {
    right++;
  }
  var top = text.top;
  while (top > 0 && text.top - top < maxPaperMargin && rowIsPaper(top - 1)) {
    top--;
  }
  var bottom = text.bottom;
  while (bottom < image.height &&
      bottom - text.bottom < maxPaperMargin &&
      rowIsPaper(bottom)) {
    bottom++;
  }

  return PixelRect(
    left,
    top,
    right,
    bottom,
  ).inflate(cropPadding).clampTo(image.width, image.height);
}

/// Text areas smaller than this (in pixels) are not treated as a document.
const minTextSize = 50;

/// Per-channel difference (0-255) still considered the paper color.
const paperColorTolerance = 40;

/// How far past the text the paper edge search may go.
const maxPaperMargin = 150;

/// Safety margin added around the detected paper.
const cropPadding = 10;

const _sampleStep = 10;

bool _mostlyPaper(
  List<(int, int)> points,
  img.Image image,
  bool Function(img.Pixel) isPaper,
) {
  if (points.isEmpty) return false;
  final matches = points
      .where((pt) => isPaper(image.getPixel(pt.$1, pt.$2)))
      .length;
  return matches / points.length >= 0.7;
}

/// Average color of 8 points just outside the text area (corners and edge
/// midpoints), which is usually the paper.
List<int> _averageColorAround(img.Image image, PixelRect text) {
  const d = 10;
  final cx = (text.left + text.right) ~/ 2;
  final cy = (text.top + text.bottom) ~/ 2;
  final points = [
    (text.left - d, text.top - d),
    (text.right + d, text.top - d),
    (text.left - d, text.bottom + d),
    (text.right + d, text.bottom + d),
    (cx, text.top - d),
    (cx, text.bottom + d),
    (text.left - d, cy),
    (text.right + d, cy),
  ];
  var r = 0, g = 0, b = 0;
  for (final (x, y) in points) {
    final p = image.getPixel(
      x.clamp(0, image.width - 1),
      y.clamp(0, image.height - 1),
    );
    r += p.r.toInt();
    g += p.g.toInt();
    b += p.b.toInt();
  }
  final n = points.length;
  return [(r / n).round(), (g / n).round(), (b / n).round()];
}

/// Crops [image] to [bounds], or returns it unchanged when [bounds] is null.
img.Image cropTo(img.Image image, PixelRect? bounds) {
  if (bounds == null) return image;
  final b = bounds.clampTo(image.width, image.height);
  if (b.isEmpty) return image;
  return img.copyCrop(
    image,
    x: b.left,
    y: b.top,
    width: b.width,
    height: b.height,
  );
}

/// Stronger contrast and slightly brighter, for scanned paper.
img.Image enhanceForDocument(img.Image image) =>
    img.adjustColor(image, contrast: 1.5, brightness: 1.1);

/// Thumbnail at most [maxWidth] wide, keeping the aspect ratio.
img.Image makeThumbnail(img.Image image, {int maxWidth = 200}) =>
    img.copyResize(image, width: math.min(maxWidth, image.width));
