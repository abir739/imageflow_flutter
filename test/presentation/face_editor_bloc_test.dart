import 'dart:async';
import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_flow/domain/entities/face_effect.dart';
import 'package:image_flow/domain/entities/face_region.dart';
import 'package:image_flow/domain/entities/pixel_rect.dart';
import 'package:image_flow/domain/entities/processed_image.dart';
import 'package:image_flow/domain/entities/processed_item.dart';
import 'package:image_flow/domain/entities/processing_type.dart';
import 'package:image_flow/domain/entities/rendered_image.dart';
import 'package:image_flow/domain/repositories/image_processing_repository.dart';
import 'package:image_flow/presentation/face_editor/face_editor_args.dart';
import 'package:image_flow/presentation/face_editor/face_editor_bloc.dart';
import 'package:image_picker/image_picker.dart';

import 'fake_photo_picker.dart';

/// Every render gets its own path, so tests can tell previews apart.
class FakeRepository implements ImageProcessingRepository {
  final renders = <(FaceEffect, int)>[];
  final deleted = <String>[];
  final exported = <String>[];
  ProcessedItem? saved;

  /// When set, renders wait for it.
  Completer<void>? gate;
  bool failRender = false;
  String? exportPath;

  @override
  Future<RenderedImage> renderFaces(
    String path,
    List<FaceRegion> faces,
    FaceEffect effect,
    String id,
  ) async {
    renders.add((effect, faces.length));
    final name = '/render_${renders.length}.jpg';
    await gate?.future;
    if (failRender) throw Exception('render');
    return RenderedImage(path: name, width: 40, height: 60);
  }

  @override
  Future<ProcessedImage> exportImage(String renderPath, String id) async {
    exported.add(renderPath);
    final path = exportPath;
    if (path == null) throw Exception('export');
    return ProcessedImage(outputPath: path, thumbnailPath: '/thumb.jpg');
  }

  @override
  Future<void> saveProcessingResult(ProcessedItem item) async => saved = item;

  @override
  Future<void> deleteFiles(Iterable<String> paths) async =>
      deleted.addAll(paths);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class BrokenPicker extends FakePhotoPicker {
  @override
  Future<String?> pick(ImageSource source) async => throw Exception('denied');
}

void main() {
  const args = FaceEditorArgs(
    id: '1',
    imagePath: '/original.jpg',
    faces: [
      FaceRegion(bounds: PixelRect(2, 2, 18, 20)),
      FaceRegion(bounds: PixelRect(22, 30, 38, 50)),
    ],
  );

  late FakeRepository repository;
  late FakePhotoPicker picker;

  setUp(() {
    repository = FakeRepository();
    picker = FakePhotoPicker();
  });

  FaceEditorBloc build() => FaceEditorBloc(repository, picker, args);

  /// An open editor with its first preview ready.
  Future<FaceEditorBloc> open() async {
    final bloc = build()..add(const FaceEditorStarted());
    addTearDown(bloc.close);
    await pumpEventQueue();
    return bloc;
  }

  Future<void> send(FaceEditorBloc bloc, FaceEditorEvent event) async {
    bloc.add(event);
    await pumpEventQueue();
  }

  test('starts with every face blurred, then renders the original', () async {
    final bloc = await open();
    expect(repository.renders, [(FaceEffect.blur, 2), (FaceEffect.blur, 0)]);
    expect(bloc.state.selected, {0, 1});
    expect(bloc.state.preview!.path, '/render_1.jpg');
    expect(bloc.state.original!.path, '/render_2.jpg');
    expect(bloc.state.rendering, isFalse);
    expect(bloc.state.isEdited, isFalse);
    expect(bloc.state.canSave, isTrue);
  });

  blocTest<FaceEditorBloc, FaceEditorState>(
    'a change updates the choice at once, then the preview',
    build: build,
    act: (bloc) => bloc.add(const FaceEffectSelected(FaceEffect.pixelate)),
    expect: () => [
      isA<FaceEditorState>()
          .having((s) => s.effect, 'effect', FaceEffect.pixelate)
          .having((s) => s.canUndo, 'canUndo', isTrue)
          .having((s) => s.preview, 'preview', isNull),
      isA<FaceEditorState>().having((s) => s.rendering, 'rendering', isTrue),
      isA<FaceEditorState>()
          .having((s) => s.preview?.path, 'preview', '/render_1.jpg')
          .having((s) => s.rendering, 'rendering', isTrue),
      isA<FaceEditorState>().having((s) => s.rendering, 'rendering', isFalse),
    ],
  );

  test('choosing the same effect again is not a change', () async {
    final bloc = await open();
    await send(bloc, const FaceEffectSelected(FaceEffect.blur));
    expect(bloc.state.canUndo, isFalse);
    expect(repository.renders, hasLength(2));
  });

  test(
    'undo and redo walk through the changes; a new one drops redo',
    () async {
      final bloc = await open();
      await send(bloc, const FaceEffectSelected(FaceEffect.pixelate));
      await send(bloc, const FaceToggled(0));
      expect(bloc.state.selected, {1});

      await send(bloc, const FaceEditUndone());
      expect(bloc.state.selected, {0, 1});
      expect(bloc.state.effect, FaceEffect.pixelate);
      await send(bloc, const FaceEditUndone());
      expect(bloc.state.effect, FaceEffect.blur);
      expect(bloc.state.canUndo, isFalse);
      expect(bloc.state.isEdited, isFalse);
      await send(bloc, const FaceEditUndone()); // nothing left: no effect
      expect(bloc.state.effect, FaceEffect.blur);

      await send(bloc, const FaceEditRedone());
      expect(bloc.state.effect, FaceEffect.pixelate);
      expect(bloc.state.canRedo, isTrue);
      await send(bloc, const FaceToggled(1));
      expect(bloc.state.canRedo, isFalse);
    },
  );

  test('undo all changes is one step that can be undone', () async {
    final bloc = await open();
    await send(bloc, const FaceEffectSelected(FaceEffect.blackWhite));
    await send(bloc, const FaceToggled(1));
    await send(bloc, const FaceEditsReset());
    expect(bloc.state.isEdited, isFalse);
    await send(bloc, const FaceEditUndone());
    expect(bloc.state.effect, FaceEffect.blackWhite);
    expect(bloc.state.selected, {0});
  });

  test('taps during a slow render are not lost: the last one wins', () async {
    final bloc = await open();
    repository.gate = Completer();
    await send(bloc, const FaceEffectSelected(FaceEffect.pixelate));
    await send(bloc, const FaceToggled(0));
    await send(bloc, const FaceEffectSelected(FaceEffect.blackWhite));
    expect(bloc.state.rendering, isTrue);
    expect(repository.renders.skip(2), [(FaceEffect.pixelate, 2)]);

    repository.gate!.complete();
    await pumpEventQueue();
    // One render for the first tap, one for the final choice, none between.
    expect(repository.renders.skip(2), [
      (FaceEffect.pixelate, 2),
      (FaceEffect.blackWhite, 1),
    ]);
    expect(bloc.state.preview!.path, '/render_4.jpg');
    expect(bloc.state.rendering, isFalse);
  });

  test('a failed render is reported and the editor stays usable', () async {
    final bloc = await open();
    repository.failRender = true;
    await send(bloc, const FaceEffectSelected(FaceEffect.pixelate));
    expect(bloc.state.notice!.title, 'Preview failed');
    expect(bloc.state.rendering, isFalse);

    repository.failRender = false;
    await send(bloc, const FaceEffectSelected(FaceEffect.blackWhite));
    expect(bloc.state.preview!.path, '/render_4.jpg');
  });

  test('holding the photo shows the original', () async {
    final bloc = await open();
    await send(bloc, const FaceCompareChanged(holding: true));
    expect(bloc.state.showOriginal, isTrue);
    await send(bloc, const FaceCompareChanged(holding: false));
    expect(bloc.state.showOriginal, isFalse);
  });

  group('saving', () {
    late Directory dir;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('imageflow_face_bloc');
      repository.exportPath = '${dir.path}/out.jpg';
      File(repository.exportPath!).writeAsBytesSync([1, 2, 3]);
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('saves the preview shown, and keeps the original photo', () async {
      final bloc = await open();
      await send(bloc, const FaceEffectSelected(FaceEffect.pixelate));
      await send(bloc, const FaceToggled(0));
      final shown = bloc.state.preview!.path;

      bloc.add(const FaceEditorSaved());
      final done = await bloc.stream.firstWhere((s) => s.savedItemId != null);
      expect(done.savedItemId, '1');
      expect(repository.exported, [shown]);
      final item = repository.saved!;
      expect(item.type, ProcessingType.face);
      expect(item.title, '1 face pixelated');
      expect(item.originalPath, '/original.jpg');
      expect(item.fileSizeBytes, 3);

      await bloc.close();
      expect(repository.deleted, isNot(contains('/original.jpg')));
      expect(repository.deleted, containsAll(['/render_1.jpg', shown]));
    });

    test('changes are ignored while saving', () async {
      final bloc = await open();
      bloc
        ..add(const FaceEditorSaved())
        ..add(const FaceToggled(0));
      await bloc.stream.firstWhere((s) => s.savedItemId != null);
      expect(bloc.state.selected, {0, 1});
      expect(repository.saved!.title, '2 faces blurred');
    });

    test('a failed save is reported and can be tried again', () async {
      final good = repository.exportPath;
      repository.exportPath = null;
      final bloc = await open();
      await send(bloc, const FaceEditorSaved());
      expect(bloc.state.notice!.title, 'Save failed');
      expect(bloc.state.saving, isFalse);
      expect(bloc.state.savedItemId, isNull);

      repository.exportPath = good;
      bloc.add(const FaceEditorSaved());
      await bloc.stream.firstWhere((s) => s.savedItemId != null);
      expect(repository.saved, isNotNull);
    });
  });

  test('leaving without saving deletes the photo and every preview', () async {
    final bloc = await open();
    await send(bloc, const FaceEffectSelected(FaceEffect.pixelate));
    await bloc.close();
    expect(repository.deleted.toSet(), {
      '/render_1.jpg',
      '/render_2.jpg',
      '/render_3.jpg',
      '/original.jpg',
    });
  });

  test('leaving during a render is safe', () async {
    final bloc = await open();
    repository.gate = Completer();
    await send(bloc, const FaceEffectSelected(FaceEffect.pixelate));
    await bloc.close();
    final last = bloc.state;
    repository.gate!.complete();
    await pumpEventQueue(); // would throw if the bloc emitted after closing
    expect(bloc.state, last);
  });

  test('a new photo is handed over; cancelling keeps editing', () async {
    final bloc = await open();
    await send(bloc, const FacePhotoReplaced(ImageSource.camera));
    expect(bloc.state.newPhotoPath, isNull);
    picker.next = '/new.jpg';
    await send(bloc, const FacePhotoReplaced(ImageSource.gallery));
    expect(bloc.state.newPhotoPath, '/new.jpg');
    expect(picker.requests, [ImageSource.camera, ImageSource.gallery]);
  });

  test('a picker that fails is reported', () async {
    final bloc = FaceEditorBloc(repository, BrokenPicker(), args);
    addTearDown(bloc.close);
    await send(bloc, const FacePhotoReplaced(ImageSource.camera));
    expect(bloc.state.notice!.message, 'Could not open the camera or gallery.');
  });
}
