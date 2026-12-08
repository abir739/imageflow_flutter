import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_flow/data/scanner/document_scanner.dart';
import 'package:image_flow/data/scanner/scanner_jobs.dart';
import 'package:image_flow/domain/entities/document_detection.dart';
import 'package:image_flow/domain/entities/pixel_rect.dart';
import 'package:image_flow/domain/entities/quad.dart';
import 'package:image_flow/domain/entities/scan_filter.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;
import 'package:path/path.dart' as p;

/// Photo-like test image: a tilted white page on a dark wooden-ish table.
const pageCorners = [
  PixelPoint(200, 150),
  PixelPoint(1000, 250),
  PixelPoint(950, 1400),
  PixelPoint(150, 1300),
];
const textInPage = [
  PixelRect(400, 600, 800, 650),
  PixelRect(400, 700, 750, 750),
];

cv.Mat photoOfPage({int pageGray = 240}) {
  final image = cv.Mat.fromScalar(
    1600,
    1200,
    cv.MatType.CV_8UC3,
    cv.Scalar(40, 60, 90),
  );
  cv.fillPoly(
    image,
    cv.VecVecPoint.fromList([
      [for (final c in pageCorners) cv.Point(c.x.round(), c.y.round())],
    ]),
    cv.Scalar.all(pageGray.toDouble()),
  );
  // Some "text" lines on the page.
  for (final r in textInPage) {
    cv.rectangle(
      image,
      cv.Rect(r.left, r.top, r.width, r.height),
      cv.Scalar.all(20),
      thickness: -1,
    );
  }
  return image;
}

void expectNear(Quad actual, List<PixelPoint> expected, {double tol = 12}) {
  for (var i = 0; i < 4; i++) {
    expect(
      actual.corners[i].distanceTo(expected[i]),
      lessThan(tol),
      reason: 'corner $i: ${actual.corners[i]} vs ${expected[i]}',
    );
  }
}

void main() {
  group('detectDocument', () {
    test('finds the tilted page corners on a dark table', () {
      final detection = detectDocument(photoOfPage(), textInPage);

      expect(detection.source.foundPage, isTrue);
      expect([detection.imageWidth, detection.imageHeight], [1200, 1600]);
      expectNear(detection.quad, pageCorners);
    });

    test('finds the page on a wooden table, not the plank gaps', () {
      // A photo-like fixture: a printed page on weathered planks, with a
      // shadow and uneven light. The plank gaps touch the page edges and
      // used to merge with them into a bigger outline reaching the border.
      final image = cv.imread('test/fixtures/page_on_wood.jpg');
      final detection = detectDocument(image, const []);

      expect(detection.source, DetectionSource.edges);
      // The page corners as placed when the fixture was made, at this size.
      const s = 900 / 1536;
      expectNear(detection.quad, const [
        PixelPoint(250 * s, 300 * s),
        PixelPoint(1290 * s, 250 * s),
        PixelPoint(1370 * s, 1760 * s),
        PixelPoint(190 * s, 1830 * s),
      ], tol: 15);
    });

    test('falls back to the text area when no page outline is found', () {
      // A small white label on a dark surface: too small to be a page.
      final image = cv.Mat.fromScalar(
        1000,
        800,
        cv.MatType.CV_8UC3,
        cv.Scalar.all(40),
      );
      cv.rectangle(
        image,
        cv.Rect(280, 280, 240, 140),
        cv.Scalar.all(240),
        thickness: -1,
      );
      final detection = detectDocument(image, const [
        PixelRect(300, 300, 500, 400),
      ]);

      expect(detection.source, DetectionSource.text);
      const m = 30; // 3% of the 1000 px long side
      expect(
        detection.quad,
        Quad.fromRect(const PixelRect(300 - m, 300 - m, 500 + m, 400 + m)),
      );
    });

    test('a page filling the whole photo is the whole image', () {
      final plain = cv.Mat.fromScalar(
        1000,
        800,
        cv.MatType.CV_8UC3,
        cv.Scalar.all(235),
      );
      final detection = detectDocument(plain, const [
        PixelRect(300, 300, 500, 400),
      ]);
      expect(detection.source, DetectionSource.fullImage);
      expect(detection.quad, Quad.fromRect(const PixelRect(0, 0, 800, 1000)));
    });

    test('uses the whole image when there is nothing to go on', () {
      final plain = cv.Mat.fromScalar(
        300,
        400,
        cv.MatType.CV_8UC3,
        cv.Scalar.all(235),
      );
      final detection = detectDocument(plain, const []);
      expect(detection.source, DetectionSource.fullImage);
      expect(detection.quad, Quad.fromRect(const PixelRect(0, 0, 400, 300)));
    });
  });

  test('warpToRectangle flattens the page to its output size', () {
    final quad = Quad(
      pageCorners[0],
      pageCorners[1],
      pageCorners[2],
      pageCorners[3],
    );
    final page = warpToRectangle(photoOfPage(), quad);
    final (w, h) = quad.outputSize;

    expect([page.cols, page.rows], [w, h]);
    // Near the corners we see paper, not the table.
    for (final (x, y) in [
      (15, 15),
      (w - 15, 15),
      (w - 15, h - 15),
      (15, h - 15),
    ]) {
      final px = page.at<cv.Vec3b>(y, x);
      expect(px.val1, greaterThan(200), reason: 'pixel at ($x, $y)');
    }
  });

  group('applyScanFilter', () {
    // A page that is darker on the left, like a shadow from the phone.
    cv.Mat shadedPage() {
      final page = cv.Mat.fromScalar(
        400,
        300,
        cv.MatType.CV_8UC3,
        cv.Scalar.all(230),
      );
      cv.rectangle(
        page,
        cv.Rect(0, 0, 150, 400),
        cv.Scalar.all(140),
        thickness: -1,
      );
      cv.rectangle(
        page,
        cv.Rect(40, 180, 220, 20),
        cv.Scalar.all(15),
        thickness: -1,
      );
      return page;
    }

    test('original keeps the page as is', () {
      final page = shadedPage();
      expect(
        identical(applyScanFilter(page, ScanFilter.original), page),
        isTrue,
      );
    });

    test('magic color evens out the shadow and keeps 3 channels', () {
      final out = applyScanFilter(shadedPage(), ScanFilter.magicColor);
      expect(out.channels, 3);
      final shadow = out.at<cv.Vec3b>(50, 75).val1;
      final lit = out.at<cv.Vec3b>(50, 225).val1;
      expect((shadow - lit).abs(), lessThan(15), reason: '$shadow vs $lit');
      expect(
        out.at<cv.Vec3b>(190, 150).val1,
        lessThan(100),
        reason: 'text stays dark',
      );
    });

    test('grayscale has one channel', () {
      expect(applyScanFilter(shadedPage(), ScanFilter.grayscale).channels, 1);
    });

    test('B&W gives pure black text on white paper', () {
      final out = applyScanFilter(shadedPage(), ScanFilter.blackWhite);
      expect(out.channels, 1);
      expect(out.at<int>(50, 75), 255, reason: 'shadowed paper is white');
      expect(out.at<int>(50, 225), 255);
      expect(out.at<int>(190, 150), 0, reason: 'text is black');
    });
  });

  test('render and export jobs write scans, a thumbnail and a PDF', () async {
    final dir = Directory.systemTemp.createTempSync('imageflow_scan');
    addTearDown(() => dir.deleteSync(recursive: true));
    String f(String name) => p.join(dir.path, name);
    cv.imwrite(f('photo.jpg'), photoOfPage());

    final detection = await detectInBackground(f('photo.jpg'), textInPage);
    await renderScanInBackground((
      imagePath: f('photo.jpg'),
      quad: detection.quad,
      filter: ScanFilter.blackWhite,
      outputPath: f('scan.jpg'),
    ));
    await renderScanInBackground((
      imagePath: f('photo.jpg'),
      quad: detection.quad,
      filter: ScanFilter.original,
      outputPath: f('scan2.jpg'),
    ));
    await exportInBackground((
      scanPaths: [f('scan.jpg'), f('scan2.jpg')],
      pdfPath: f('doc.pdf'),
      thumbnailPath: f('thumb.jpg'),
    ));

    expect(cv.imread(f('thumb.jpg')).cols, 200);
    final pdf = String.fromCharCodes(File(f('doc.pdf')).readAsBytesSync());
    expect(pdf.substring(0, 5), '%PDF-');
    expect(
      RegExp(r'/Type\s*/Page(?!s)').allMatches(pdf).length,
      2,
      reason: 'one PDF page per scan, in order',
    );
  });
}
