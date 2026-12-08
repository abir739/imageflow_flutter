import 'dart:math' as math;

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../domain/entities/document_detection.dart';
import '../../domain/entities/pixel_rect.dart';
import '../../domain/entities/quad.dart';
import '../../domain/entities/scan_filter.dart';

// Document scanning with OpenCV, on in-memory images (BGR Mats). No file IO,
// so it runs in background isolates and is unit-tested on synthetic pages.

/// Detection works on a downscaled copy: faster, and less paper texture noise.
const detectionMaxSide = 800;

/// A page outline must cover at least this share of the image.
const minPageAreaRatio = 0.15;

/// An outline covering this share of the image is the image frame itself.
const frameAreaRatio = 0.95;

/// Margin around the text when falling back to the text area, as a share of
/// the image's longer side.
const textFallbackMargin = 0.03;

/// Width of the strips compared just inside and just outside an outline, as
/// a share of the image's longer side.
const edgeBandRatio = 0.015;

/// An outline whose inside and outside differ by fewer gray levels than
/// this is not a page edge.
const minEdgeContrast = 12.0;

/// Outlines with less than this share of the best contrast are dropped: they
/// follow table texture (plank gaps, wood grain) rather than the page.
const relativeEdgeContrast = 0.25;

/// Finds the page corners in [image]. Tries, in order: an outline from edges,
/// an outline of bright paper on a darker background, the area around
/// [textBoxes], and finally the whole image.
DocumentDetection detectDocument(cv.Mat image, List<PixelRect> textBoxes) {
  final width = image.cols, height = image.rows;
  final scale = math.min(1.0, detectionMaxSide / math.max(width, height));
  final small = scale < 1
      ? cv.resize(image, (
          (width * scale).round(),
          (height * scale).round(),
        ), interpolation: cv.INTER_AREA)
      : image;

  final gray = cv.cvtColor(small, cv.COLOR_BGR2GRAY);
  final blurred = cv.gaussianBlur(gray, (5, 5), 0);
  final kernel = cv.getStructuringElement(cv.MORPH_RECT, (5, 5));

  final edges = cv.dilate(cv.canny(blurred, 50, 150), kernel);
  final (_, bright) = cv.threshold(
    blurred,
    0,
    255,
    cv.THRESH_BINARY | cv.THRESH_OTSU,
  );
  final paper = cv.morphologyEx(
    bright,
    cv.MORPH_CLOSE,
    kernel,
    iterations: 2,
    // The default pads with black, which would shrink a page filling the frame.
    borderType: cv.BORDER_REPLICATE,
  );

  final textArea = PixelRect.union(textBoxes);
  final textCenter = textArea == null
      ? null
      : PixelPoint(
          (textArea.left + textArea.right) / 2 * scale,
          (textArea.top + textArea.bottom) / 2 * scale,
        );
  final minArea = minPageAreaRatio * small.cols * small.rows;
  var pageFillsFrame = false;

  for (final (binary, source) in [
    (edges, DetectionSource.edges),
    (paper, DetectionSource.paperContrast),
  ]) {
    final quad = _findPageOutline(binary, gray, minArea, textCenter);
    if (quad != null) {
      // Bright paper filling the frame outlines the whole image: that is
      // "the page is the whole photo", not a page found on a background.
      if (quad.area >= frameAreaRatio * small.cols * small.rows) {
        pageFillsFrame = true;
        break;
      }
      return DocumentDetection(
        imageWidth: width,
        imageHeight: height,
        quad: quad.scale(1 / scale).clampTo(width, height),
        source: source,
      );
    }
  }

  if (textArea != null && !pageFillsFrame) {
    final margin = (textFallbackMargin * math.max(width, height)).round();
    return DocumentDetection(
      imageWidth: width,
      imageHeight: height,
      quad: Quad.fromRect(textArea.inflate(margin).clampTo(width, height)),
      source: DetectionSource.text,
    );
  }

  return DocumentDetection(
    imageWidth: width,
    imageHeight: height,
    quad: Quad.fromRect(PixelRect(0, 0, width, height)),
    source: DetectionSource.fullImage,
  );
}

/// The page outline in [binary]: the largest 4-cornered convex outline that
/// is big enough, contains the text when known, and has a clear edge.
///
/// Inner outlines count too ([cv.RETR_LIST]): on a textured table the page
/// edge can touch the texture lines and merge with them into a bigger outer
/// shape. Edge contrast then tells the page from that shape: paper inside and
/// table outside differ a lot, table on both sides barely does.
Quad? _findPageOutline(
  cv.Mat binary,
  cv.Mat gray,
  double minArea,
  PixelPoint? mustContain,
) {
  final (contours, _) = cv.findContours(
    binary,
    cv.RETR_LIST,
    cv.CHAIN_APPROX_SIMPLE,
  );
  final band = math.max(
    3,
    (edgeBandRatio * math.max(gray.cols, gray.rows)).round(),
  );
  final kernel = cv.getStructuringElement(cv.MORPH_RECT, (
    2 * band + 1,
    2 * band + 1,
  ));

  final candidates = <({Quad quad, double contrast})>[];
  for (final c in contours) {
    final area = cv.contourArea(c);
    if (area < minArea) continue;
    final perimeter = cv.arcLength(c, true);
    final approx = cv.approxPolyDP(c, 0.02 * perimeter, true);
    if (approx.length != 4 || !cv.isContourConvex(approx)) continue;

    final quad = Quad.ordered([
      for (final p in approx) PixelPoint(p.x.toDouble(), p.y.toDouble()),
    ]);
    if (mustContain != null && !quad.contains(mustContain)) continue;
    // An outline of the whole frame has no outside to compare; the caller
    // reads it as "the page fills the photo".
    if (area >= frameAreaRatio * gray.cols * gray.rows) return quad;
    candidates.add((quad: quad, contrast: _edgeContrast(gray, quad, kernel)));
  }
  if (candidates.isEmpty) return null;

  final strongest = candidates.map((c) => c.contrast).reduce(math.max);
  final cutoff = math.max(minEdgeContrast, relativeEdgeContrast * strongest);
  Quad? best;
  for (final c in candidates) {
    if (c.contrast < cutoff) continue;
    if (best == null || c.quad.area > best.area) best = c.quad;
  }
  return best;
}

/// How different the strip just inside [quad]'s edges is from the strip
/// just outside, in gray levels. High for a page on a table (paper inside,
/// table outside); low for outlines that follow table texture.
double _edgeContrast(cv.Mat gray, Quad quad, cv.Mat kernel) {
  final mask = cv.Mat.zeros(gray.rows, gray.cols, cv.MatType.CV_8UC1);
  cv.fillPoly(
    mask,
    cv.VecVecPoint.fromList([
      [for (final p in quad.corners) cv.Point(p.x.round(), p.y.round())],
    ]),
    cv.Scalar.all(255),
  );
  final inner = cv.subtract(mask, cv.erode(mask, kernel));
  final outer = cv.subtract(cv.dilate(mask, kernel), mask);
  final innerCount = cv.countNonZero(inner);
  final outerCount = cv.countNonZero(outer);
  // An outline running along the image border has little outside to compare.
  if (innerCount == 0 || outerCount < innerCount * 0.3) return 0;
  return (cv.mean(gray, mask: inner).val1 - cv.mean(gray, mask: outer).val1)
      .abs();
}

/// Flattens the page inside [quad] to a straight rectangle.
cv.Mat warpToRectangle(cv.Mat image, Quad quad) {
  final (w, h) = quad.outputSize;
  final from = cv.VecPoint2f.fromList([
    for (final p in quad.corners) cv.Point2f(p.x, p.y),
  ]);
  final to = cv.VecPoint2f.fromList([
    cv.Point2f(0, 0),
    cv.Point2f(w - 1.0, 0),
    cv.Point2f(w - 1.0, h - 1.0),
    cv.Point2f(0, h - 1.0),
  ]);
  final transform = cv.getPerspectiveTransform2f(from, to);
  return cv.warpPerspective(image, transform, (
    w,
    h,
  ), borderMode: cv.BORDER_REPLICATE);
}

/// Applies [filter] to a flattened page.
cv.Mat applyScanFilter(cv.Mat page, ScanFilter filter) {
  switch (filter) {
    case ScanFilter.original:
      return page;
    case ScanFilter.magicColor:
      return _evenLighting(page);
    case ScanFilter.grayscale:
      return cv.cvtColor(_evenLighting(page), cv.COLOR_BGR2GRAY);
    case ScanFilter.blackWhite:
      // Lighting is already even, so one global threshold separates ink from
      // paper. Otsu finds it; on a page without ink it would split paper
      // noise, so it is capped.
      final gray = cv.cvtColor(_evenLighting(page), cv.COLOR_BGR2GRAY);
      final (otsu, bw) = cv.threshold(
        gray,
        0,
        255,
        cv.THRESH_BINARY | cv.THRESH_OTSU,
      );
      if (otsu <= maxInkThreshold) return bw;
      return cv.threshold(gray, maxInkThreshold, 255, cv.THRESH_BINARY).$2;
  }
}

/// Highest gray level (0-255) treated as ink in the B&W filter.
const maxInkThreshold = 200.0;

/// Removes shadows and uneven lighting: estimates the paper's brightness
/// everywhere, then divides by it, so the paper becomes white and the ink
/// keeps its color.
///
/// The estimate is made on a quarter-size copy: dilation erases text strokes
/// (up to ~24 px thick at full size), a median blur sized to the page smooths
/// what is left. Scaling with the page keeps bold headings from being
/// mistaken for shadow, at any resolution.
cv.Mat _evenLighting(cv.Mat page) {
  final small = cv.resize(page, (
    math.max(1, page.cols ~/ 4),
    math.max(1, page.rows ~/ 4),
  ), interpolation: cv.INTER_AREA);
  final kernel = cv.getStructuringElement(cv.MORPH_RECT, (7, 7));
  final median = (math.max(small.cols, small.rows) ~/ 10).clamp(5, 99) | 1;
  final background = cv.resize(
    cv.medianBlur(cv.dilate(small, kernel), median),
    (page.cols, page.rows),
    interpolation: cv.INTER_LINEAR,
  );
  return cv.divide(page, background, scale: 255);
}
