import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_flow/domain/entities/document_detection.dart';
import 'package:image_flow/domain/entities/face_region.dart';
import 'package:image_flow/domain/entities/image_analysis.dart';
import 'package:image_flow/domain/entities/pixel_rect.dart';
import 'package:image_flow/domain/entities/processing_status.dart';
import 'package:image_flow/domain/entities/processing_type.dart';
import 'package:image_flow/domain/entities/quad.dart';
import 'package:image_flow/domain/repositories/image_processing_repository.dart';
import 'package:image_flow/presentation/processing/processing_cubit.dart';

const face = FaceRegion(bounds: PixelRect(10, 10, 90, 110));
const portrait = ImageAnalysis(faces: [face], textBoxes: [], text: '');
const letter = ImageAnalysis(
  faces: [],
  textBoxes: [
    PixelRect(0, 0, 50, 10),
    PixelRect(60, 0, 100, 10),
    PixelRect(0, 20, 50, 30),
    PixelRect(60, 20, 100, 30),
    PixelRect(0, 40, 50, 50),
    PixelRect(60, 40, 100, 50),
  ],
  text: 'six words on a small page',
);
const nothing = ImageAnalysis(faces: [], textBoxes: [], text: '');

class FakeRepository implements ImageProcessingRepository {
  FakeRepository(this.analysis);

  final Future<ImageAnalysis> Function() analysis;
  final calls = <String>[];
  final detection = DocumentDetection(
    imageWidth: 100,
    imageHeight: 200,
    quad: Quad.fromRect(const PixelRect(0, 0, 100, 200)),
    source: DetectionSource.edges,
  );

  @override
  Future<ImageAnalysis> analyze(String path) {
    calls.add('analyze $path');
    return analysis();
  }

  @override
  Future<String> persistOriginal(String path, String id) async {
    calls.add('persist $path');
    return '/stored/$id.jpg';
  }

  @override
  Future<DocumentDetection> detectDocument(
    String path,
    List<PixelRect> textBoxes,
  ) async {
    calls.add('detect ${textBoxes.length}');
    return detection;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  late FakeRepository repository;

  ProcessingCubit build(ImageAnalysis analysis) =>
      ProcessingCubit(repository = FakeRepository(() async => analysis));

  List<ProcessingStatus> statuses(List<ProcessingState> states) => [
    for (final s in states) s.status,
  ];

  Future<List<ProcessingState>> run(
    ProcessingCubit cubit,
    String? path, {
    ProcessingType? mode,
  }) async {
    final states = <ProcessingState>[];
    final subscription = cubit.stream.listen(states.add);
    await cubit.process(path, mode: mode);
    await pumpEventQueue();
    await subscription.cancel();
    await cubit.close();
    return states;
  }

  test('a portrait is stored, then handed to the face editor', () async {
    final states = await run(build(portrait), '/in.jpg');
    expect(statuses(states), [
      ProcessingStatus.analyzingImage,
      ProcessingStatus.completed,
    ]);
    expect(states.first.imagePath, '/in.jpg');
    final args = states.last.faceEditor!;
    expect(args.imagePath, '/stored/${args.id}.jpg');
    expect(args.faces, [face]);
    expect(states.last.documentEditor, isNull);
  });

  test('a page goes through page detection to the document editor', () async {
    final states = await run(build(letter), '/in.jpg');
    expect(statuses(states), [
      ProcessingStatus.analyzingImage,
      ProcessingStatus.detectingDocument,
      ProcessingStatus.completed,
    ]);
    final args = states.last.documentEditor!;
    expect(args.imagePath, '/stored/${args.id}.jpg');
    expect(args.detection, same(repository.detection));
    expect(args.extractedText, letter.text);
    expect(states.last.faceEditor, isNull);
    expect(repository.calls, [
      'analyze /in.jpg',
      'persist /in.jpg',
      'detect 6',
    ]);
  });

  test('a chosen tool wins over the analysis', () async {
    final states = await run(
      build(portrait),
      '/in.jpg',
      mode: ProcessingType.document,
    );
    expect(states.last.documentEditor, isNotNull);
  });

  for (final (name, analysis, mode, message) in [
    ('face tool without a face', letter, ProcessingType.face, 'No faces found'),
    ('nothing detected', nothing, null, 'No face or text was found'),
  ]) {
    test('$name: an error, and nothing is stored', () async {
      final states = await run(build(analysis), '/in.jpg', mode: mode);
      expect(states.last.status, ProcessingStatus.error);
      expect(states.last.errorMessage, startsWith(message));
      expect(states.last.errorMessage, isNotEmpty);
      expect(states.last.notice!.message, states.last.errorMessage);
      expect(repository.calls, ['analyze /in.jpg']);
    });
  }

  blocTest<ProcessingCubit, ProcessingState>(
    'an unexpected failure hides its technical details',
    build: () => ProcessingCubit(
      FakeRepository(() async => throw StateError('native crash 0x1')),
    ),
    act: (cubit) => cubit.process('/in.jpg'),
    verify: (cubit) => expect(
      cubit.state.errorMessage,
      'Something went wrong. Please try again.',
    ),
  );

  blocTest<ProcessingCubit, ProcessingState>(
    'without a photo there is an error, not a crash',
    build: () => build(portrait),
    act: (cubit) => cubit.process(null),
    expect: () => [
      const ProcessingState(
        status: ProcessingStatus.error,
        errorMessage: 'No image provided',
      ),
    ],
  );

  test('closing during the analysis is safe and opens no editor', () async {
    final answer = Completer<ImageAnalysis>();
    final cubit = ProcessingCubit(FakeRepository(() => answer.future));
    final processing = cubit.process('/in.jpg');
    await cubit.close();
    answer.complete(portrait);
    await processing; // would throw if the cubit emitted after closing
    expect(cubit.state.faceEditor, isNull);
  });
}
