import 'dart:io';
import 'dart:isolate';

import '../../domain/entities/face_effect.dart';
import '../../domain/entities/face_region.dart';
import '../opencv/opencv_io.dart';
import 'face_effects.dart';

// File-level face jobs, each run on a short-lived background isolate.
// Top-level on purpose: a closure created in an instance method can capture
// `this`, which may not be sendable to an isolate.

typedef FaceRenderJob = ({
  String imagePath,
  List<FaceRegion> faces,
  FaceEffect effect,
  String outputPath,
});

typedef ImageExportJob = ({
  String renderPath,
  String outputPath,
  String thumbnailPath,
});

/// Returns the (width, height) of the written image.
Future<(int, int)> renderFacesInBackground(FaceRenderJob job) =>
    Isolate.run(() => runFaceRenderJob(job));

Future<void> exportImageInBackground(ImageExportJob job) =>
    Isolate.run(() => runImageExportJob(job));

(int, int) runFaceRenderJob(FaceRenderJob job) {
  final image = readUpright(job.imagePath);
  writeJpg(
    job.outputPath,
    applyFaceEffect(image, job.faces, job.effect),
    quality: 92,
  );
  return (image.cols, image.rows);
}

void runImageExportJob(ImageExportJob job) {
  File(job.renderPath).copySync(job.outputPath);
  writeJpg(
    job.thumbnailPath,
    thumbnailOf(readUpright(job.renderPath)),
    quality: 85,
  );
}
