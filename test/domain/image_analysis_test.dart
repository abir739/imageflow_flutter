import 'package:flutter_test/flutter_test.dart';
import 'package:image_flow/domain/entities/face_region.dart';
import 'package:image_flow/domain/entities/image_analysis.dart';
import 'package:image_flow/domain/entities/pixel_rect.dart';
import 'package:image_flow/domain/entities/processing_type.dart';

/// [count] word boxes of [w] x [h] pixels.
List<PixelRect> words(int count, {int w = 60, int h = 25}) => [
  for (var i = 0; i < count; i++) PixelRect.fromLTWH(0, i * h, w, h),
];

void main() {
  group('classifyContent', () {
    test('nothing found is unknown', () {
      expect(
        classifyContent(faces: const [], textBoxes: const []),
        ProcessingType.unknown,
      );
    });

    test('text only is a document', () {
      expect(
        classifyContent(faces: const [], textBoxes: words(1)),
        ProcessingType.document,
      );
    });

    test('faces only is a face', () {
      expect(
        classifyContent(
          faces: const [PixelRect.fromLTWH(0, 0, 10, 10)],
          textBoxes: const [],
        ),
        ProcessingType.face,
      );
    });

    test('screenshot of a feed: small avatars, lots of text -> document', () {
      // Real case from a phone: 3 avatar faces and 183 words.
      const avatar = 45;
      expect(
        classifyContent(
          faces: const [
            PixelRect.fromLTWH(20, 40, avatar, avatar),
            PixelRect.fromLTWH(20, 200, avatar, avatar),
            PixelRect.fromLTWH(20, 900, avatar, avatar),
          ],
          textBoxes: words(183),
        ),
        ProcessingType.document,
      );
    });

    test('selfie with a logo on the T-shirt -> face', () {
      expect(
        classifyContent(
          faces: const [PixelRect.fromLTWH(300, 200, 500, 600)],
          textBoxes: words(6, w: 120, h: 50),
        ),
        ProcessingType.face,
      );
    });

    test('a few words never outweigh a face, however big', () {
      expect(
        classifyContent(
          faces: const [PixelRect.fromLTWH(0, 0, 10, 10)],
          textBoxes: words(minDocumentWords - 1, w: 1000, h: 200),
        ),
        ProcessingType.face,
      );
    });
  });

  test('ImageAnalysis.type uses its faces and text boxes', () {
    const analysis = ImageAnalysis(
      faces: [
        FaceRegion(bounds: PixelRect(0, 0, 10, 10)),
        FaceRegion(bounds: PixelRect(20, 20, 30, 30)),
      ],
      textBoxes: [],
      text: '',
    );
    expect(analysis.type, ProcessingType.face);
  });
}
