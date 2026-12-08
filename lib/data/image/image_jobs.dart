import 'dart:io';
import 'dart:isolate';

import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/entities/pixel_rect.dart';
import 'image_ops.dart';

// File-level jobs that each decode the image once, do all their pixel work and
// write the results. The *InBackground helpers run them on a short-lived
// isolate so the UI thread keeps animating.
//
// The helpers are top-level on purpose: a closure created inside an instance
// method can capture `this`, which may not be sendable to an isolate.

typedef FaceFilterJob = ({
  String inputPath,
  List<PixelRect> faces,
  String outputPath,
  String thumbnailPath,
});

typedef DocumentJob = ({
  String inputPath,
  List<PixelRect> textBoxes,
  String outputPath,
  String thumbnailPath,
});

typedef PdfJob = ({String imagePath, String pdfPath});

Future<void> faceFilterInBackground(FaceFilterJob job) =>
    Isolate.run(() => runFaceFilterJob(job));

/// Returns the crop that was applied, or null when the full image was kept.
Future<PixelRect?> documentInBackground(DocumentJob job) =>
    Isolate.run(() => runDocumentJob(job));

Future<void> pdfInBackground(PdfJob job) => Isolate.run(() => runPdfJob(job));

void runFaceFilterJob(FaceFilterJob job) {
  final source = decodeUpright(File(job.inputPath).readAsBytesSync());
  final result = grayscaleRegions(source, job.faces);
  File(job.outputPath).writeAsBytesSync(img.encodeJpg(result, quality: 90));
  File(
    job.thumbnailPath,
  ).writeAsBytesSync(img.encodeJpg(makeThumbnail(result), quality: 85));
}

PixelRect? runDocumentJob(DocumentJob job) {
  final source = decodeUpright(File(job.inputPath).readAsBytesSync());
  final bounds = findDocumentBounds(source, job.textBoxes);
  final enhanced = enhanceForDocument(cropTo(source, bounds));
  File(job.outputPath).writeAsBytesSync(img.encodeJpg(enhanced, quality: 92));
  File(
    job.thumbnailPath,
  ).writeAsBytesSync(img.encodeJpg(makeThumbnail(enhanced), quality: 85));
  return bounds;
}

Future<void> runPdfJob(PdfJob job) async {
  final image = pw.MemoryImage(File(job.imagePath).readAsBytesSync());
  final pdf = pw.Document()
    ..addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
      ),
    );
  File(job.pdfPath).writeAsBytesSync(await pdf.save());
}
