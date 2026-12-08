import 'dart:io';
import 'dart:isolate';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/entities/document_detection.dart';
import '../../domain/entities/pixel_rect.dart';
import '../../domain/entities/quad.dart';
import '../../domain/entities/scan_filter.dart';
import '../opencv/opencv_io.dart';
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

/// [scanPaths] are the pages in order; the thumbnail shows the first one.
typedef ExportJob = ({
  List<String> scanPaths,
  String pdfPath,
  String thumbnailPath,
});

Future<DocumentDetection> detectInBackground(
  String imagePath,
  List<PixelRect> textBoxes,
) => Isolate.run(() => detectDocument(readUpright(imagePath), textBoxes));

Future<void> renderScanInBackground(RenderScanJob job) =>
    Isolate.run(() => runRenderScanJob(job));

Future<void> exportInBackground(ExportJob job) =>
    Isolate.run(() => runExportJob(job));

void runRenderScanJob(RenderScanJob job) {
  final page = warpToRectangle(readUpright(job.imagePath), job.quad);
  writeJpg(job.outputPath, applyScanFilter(page, job.filter), quality: 92);
}

Future<void> runExportJob(ExportJob job) async {
  if (job.scanPaths.isEmpty) throw ArgumentError('A PDF needs a page');
  final first = readUpright(job.scanPaths.first);
  writeJpg(job.thumbnailPath, thumbnailOf(first), quality: 85);

  final pdf = pw.Document();
  for (final path in job.scanPaths) {
    final image = pw.MemoryImage(File(path).readAsBytesSync());
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(16),
        build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
      ),
    );
  }
  File(job.pdfPath).writeAsBytesSync(await pdf.save());
}
