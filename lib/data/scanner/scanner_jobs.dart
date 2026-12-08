import 'dart:io';
import 'dart:isolate';

import 'package:opencv_dart/opencv_dart.dart' as cv;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/entities/document_detection.dart';
import '../../domain/entities/pixel_rect.dart';
import '../../domain/entities/quad.dart';
import '../../domain/entities/scan_filter.dart';
import '../../domain/errors/processing_exception.dart';
import 'document_scanner.dart';

// File-level scanner jobs, each run on a short-lived background isolate.
// Top-level on purpose: a closure created in an instance method can capture
// `this`, which may not be sendable to an isolate.

typedef RenderScanJob = ({
  String imagePath,
  Quad quad,
  ScanFilter filter,
  String outputPath,
});

typedef ExportJob = ({String scanPath, String pdfPath, String thumbnailPath});

Future<DocumentDetection> detectInBackground(
  String imagePath,
  List<PixelRect> textBoxes,
) => Isolate.run(() => detectDocument(readUpright(imagePath), textBoxes));

Future<void> renderScanInBackground(RenderScanJob job) =>
    Isolate.run(() => runRenderScanJob(job));

Future<void> exportInBackground(ExportJob job) =>
    Isolate.run(() => runExportJob(job));

/// Reads an image as BGR with its EXIF orientation applied (OpenCV's default),
/// matching the upright coordinates ML Kit reports.
cv.Mat readUpright(String path) {
  final image = cv.imread(path, flags: cv.IMREAD_COLOR);
  if (image.isEmpty) throw const ProcessingException.unreadableImage();
  return image;
}

void runRenderScanJob(RenderScanJob job) {
  final page = warpToRectangle(readUpright(job.imagePath), job.quad);
  _writeJpg(job.outputPath, applyScanFilter(page, job.filter), quality: 92);
}

Future<void> runExportJob(ExportJob job) async {
  final scan = readUpright(job.scanPath);
  _writeJpg(job.thumbnailPath, thumbnailOf(scan), quality: 85);

  final image = pw.MemoryImage(File(job.scanPath).readAsBytesSync());
  final pdf = pw.Document()
    ..addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(16),
        build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
      ),
    );
  File(job.pdfPath).writeAsBytesSync(await pdf.save());
}

void _writeJpg(String path, cv.Mat image, {required int quality}) {
  final ok = cv.imwrite(
    path,
    image,
    params: cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, quality]),
  );
  if (!ok) throw FileSystemException('Could not write image', path);
}
