import 'dart:io';
import 'dart:isolate';

import 'package:image/image.dart' as img;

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

Future<void> faceFilterInBackground(FaceFilterJob job) =>
    Isolate.run(() => runFaceFilterJob(job));

void runFaceFilterJob(FaceFilterJob job) {
  final source = decodeUpright(File(job.inputPath).readAsBytesSync());
  final result = grayscaleRegions(source, job.faces);
  File(job.outputPath).writeAsBytesSync(img.encodeJpg(result, quality: 90));
  File(
    job.thumbnailPath,
  ).writeAsBytesSync(img.encodeJpg(makeThumbnail(result), quality: 85));
}
