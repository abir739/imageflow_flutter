import 'dart:ui' show Rect;

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../core/logger.dart';
import '../../domain/entities/face_region.dart';
import '../../domain/entities/image_analysis.dart';
import '../../domain/entities/pixel_rect.dart';
import '../../domain/entities/quad.dart';

/// Runs ML Kit face detection and OCR, and converts the results to domain
/// types. ML Kit stays behind this class.
class MlKitDataSource {
  /// Close, clear faces (at least 10% of the image).
  final FaceDetector _strictFaceDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableContours: true,
      performanceMode: FaceDetectorMode.accurate,
      minFaceSize: 0.1,
    ),
  );

  /// Fallback for small, distant or angled faces (down to 1% of the image).
  final FaceDetector _relaxedFaceDetector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.fast,
      minFaceSize: 0.01,
    ),
  );

  final TextRecognizer _textRecognizer = TextRecognizer();

  /// Detects faces and text concurrently, once per image.
  Future<ImageAnalysis> analyze(String imagePath) async {
    final input = InputImage.fromFilePath(imagePath);
    final (faces, recognized) = await (
      _detectFaces(input),
      _textRecognizer.processImage(input),
    ).wait;

    final textBoxes = [
      for (final block in recognized.blocks)
        for (final line in block.lines)
          for (final element in line.elements)
            _toPixelRect(element.boundingBox),
    ];

    final analysis = ImageAnalysis(
      faces: [
        for (final f in faces)
          FaceRegion(
            bounds: _toPixelRect(f.boundingBox),
            outline: [
              for (final p in f.contours[FaceContourType.face]?.points ?? [])
                PixelPoint(p.x.toDouble(), p.y.toDouble()),
            ],
          ),
      ],
      textBoxes: textBoxes,
      text: recognized.text,
    );
    final withOutline = analysis.faces
        .where((f) => f.outline.length >= FaceRegion.minOutlinePoints)
        .length;
    logDebug(
      'Analysis: ${faces.length} face(s) ($withOutline with outline), '
      '${textBoxes.length} word(s) -> ${analysis.type.name}',
    );
    return analysis;
  }

  Future<List<Face>> _detectFaces(InputImage input) async {
    final faces = await _strictFaceDetector.processImage(input);
    if (faces.isNotEmpty) return faces;
    return _relaxedFaceDetector.processImage(input);
  }

  static PixelRect _toPixelRect(Rect r) =>
      PixelRect(r.left.floor(), r.top.floor(), r.right.ceil(), r.bottom.ceil());

  Future<void> dispose() async {
    await _strictFaceDetector.close();
    await _relaxedFaceDetector.close();
    await _textRecognizer.close();
  }
}
