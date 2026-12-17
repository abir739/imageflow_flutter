import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_flow/domain/entities/document_detection.dart';
import 'package:image_flow/domain/entities/image_analysis.dart';
import 'package:image_flow/domain/entities/pixel_rect.dart';
import 'package:image_flow/domain/entities/processed_image.dart';
import 'package:image_flow/domain/entities/processed_item.dart';
import 'package:image_flow/domain/entities/quad.dart';
import 'package:image_flow/domain/entities/scan_filter.dart';
import 'package:image_flow/domain/repositories/image_processing_repository.dart';
import 'package:image_flow/presentation/document_editor/document_editor_args.dart';
import 'package:image_flow/presentation/document_editor/document_editor_bloc.dart';
import 'package:image_picker/image_picker.dart';

import 'fake_photo_picker.dart';

DocumentDetection detection() => DocumentDetection(
  imageWidth: 100,
  imageHeight: 200,
  quad: Quad.fromRect(const PixelRect(10, 10, 90, 190)),
  source: DetectionSource.edges,
);

/// Every render gets its own path, so tests can tell previews apart.
class FakeRepository implements ImageProcessingRepository {
  final renders = <(String, Quad, ScanFilter)>[];
  final deleted = <String>[];
  List<String>? exported;
  ProcessedItem? saved;

  /// When set, renders wait for it.
  Completer<void>? gate;
  bool failRender = false;
  bool failAnalyze = false;
  String? exportPath;

  @override
  Future<ImageAnalysis> analyze(String path) async {
    if (failAnalyze) throw Exception('unreadable');
    return ImageAnalysis(
      faces: const [],
      textBoxes: const [],
      text: 'text of $path',
    );
  }

  @override
  Future<String> persistOriginal(String path, String id) async =>
      '/stored/$id.jpg';

  @override
  Future<DocumentDetection> detectDocument(
    String path,
    List<PixelRect> textBoxes,
  ) async => detection();

  @override
  Future<String> renderScan(
    String path,
    Quad quad,
    ScanFilter filter,
    String id,
  ) async {
    renders.add((path, quad, filter));
    final name = '/render_${renders.length}.jpg';
    await gate?.future;
    if (failRender) throw Exception('render');
    return name;
  }

  @override
  Future<ProcessedImage> exportDocument(List<String> scans, String id) async {
    exported = scans;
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
  late FakeRepository repository;
  late FakePhotoPicker picker;

  setUp(() {
    repository = FakeRepository();
    picker = FakePhotoPicker();
  });

  DocumentEditorBloc build({FakePhotoPicker? withPicker}) {
    final bloc = DocumentEditorBloc(
      repository,
      withPicker ?? picker,
      DocumentEditorArgs(
        id: '1',
        imagePath: '/first.jpg',
        detection: detection(),
        extractedText: 'first text',
      ),
    );
    addTearDown(bloc.close);
    return bloc;
  }

  Future<void> send(DocumentEditorBloc bloc, DocumentEditorEvent event) async {
    bloc.add(event);
    await pumpEventQueue();
  }

  /// An editor on the look step of its first page.
  Future<DocumentEditorBloc> open() async {
    final bloc = build();
    await send(bloc, const DocumentCornersAccepted());
    return bloc;
  }

  /// Adds a page and accepts its corners.
  Future<void> addPage(DocumentEditorBloc bloc, String photo) async {
    picker.next = photo;
    await send(bloc, const DocumentPageAdded(ImageSource.camera));
    await send(bloc, const DocumentCornersAccepted());
  }

  List<String> order(DocumentEditorBloc bloc) => [
    for (final p in bloc.state.pages) p.imagePath,
  ];

  group('corners', () {
    test('a corner stays inside the photo', () async {
      final bloc = build();
      await send(bloc, const DocumentCornerMoved(0, PixelPoint(-50, 9999)));
      expect(bloc.state.quad.topLeft, const PixelPoint(0, 200));
    });

    test('crossed corners cannot be accepted, and can be reset', () async {
      final bloc = build();
      await send(bloc, const DocumentCornerMoved(0, PixelPoint(95, 195)));
      expect(bloc.state.cornersValid, isFalse);
      expect(bloc.state.hint, startsWith('Corners are crossed'));
      await send(bloc, const DocumentCornersAccepted());
      expect(bloc.state.step, EditorStep.corners);
      expect(repository.renders, isEmpty);

      await send(bloc, const DocumentCornersReset());
      expect(bloc.state.quad, detection().quad);
      expect(bloc.state.cornersValid, isTrue);
    });

    test('full image covers the whole photo', () async {
      final bloc = build();
      await send(bloc, const DocumentFullImageUsed());
      expect(bloc.state.quad, Quad.fromRect(const PixelRect(0, 0, 100, 200)));
    });

    test('new corners make old previews stale', () async {
      final bloc = await open();
      await send(bloc, const DocumentCornersReopened());
      await send(bloc, const DocumentFullImageUsed());
      await send(bloc, const DocumentCornersAccepted());
      expect(repository.renders, hasLength(2));
      expect(bloc.state.previewPath, '/render_2.jpg');
      expect(bloc.state.page.renders, {ScanFilter.magicColor: '/render_2.jpg'});
    });

    test('back from broken corners restores the last good ones', () async {
      final bloc = await open();
      await send(bloc, const DocumentCornersReopened());
      await send(bloc, const DocumentCornerMoved(0, PixelPoint(95, 195)));
      expect(bloc.state.backLeaves, isFalse);
      await send(bloc, const DocumentStepBack());
      expect(bloc.state.step, EditorStep.filter);
      expect(bloc.state.quad, detection().quad);
      expect(repository.renders, hasLength(1), reason: 'preview is reused');
    });
  });

  group('look', () {
    test('each look is rendered once', () async {
      final bloc = await open();
      await send(bloc, const DocumentFilterSelected(ScanFilter.blackWhite));
      await send(bloc, const DocumentFilterSelected(ScanFilter.magicColor));
      expect(repository.renders.map((r) => r.$3), [
        ScanFilter.magicColor,
        ScanFilter.blackWhite,
      ]);
      expect(bloc.state.previewPath, '/render_1.jpg');
    });

    test('while busy the old preview stays and taps are refused', () async {
      final bloc = await open();
      repository.gate = Completer();
      await send(bloc, const DocumentFilterSelected(ScanFilter.blackWhite));
      expect(bloc.state.busyMessage, 'Flattening the page...');
      expect(bloc.state.previewPath, '/render_1.jpg');

      await send(bloc, const DocumentFilterSelected(ScanFilter.original));
      await send(bloc, const DocumentCornersReopened());
      await send(bloc, const DocumentEditorSaved());
      expect(bloc.state.filter, ScanFilter.blackWhite);
      expect(bloc.state.step, EditorStep.filter);
      expect(repository.exported, isNull);

      repository.gate!.complete();
      await pumpEventQueue();
      expect(bloc.state.busy, isFalse);
      expect(bloc.state.previewPath, '/render_2.jpg');
    });

    test('a failed render returns to the corners and says so', () async {
      repository.failRender = true;
      final bloc = await open();
      expect(bloc.state.step, EditorStep.corners);
      expect(bloc.state.notice!.title, 'Scan failed');
      expect(bloc.state.busy, isFalse);
    });
  });

  group('pages', () {
    test('a new page opens on its corners with the current look', () async {
      final bloc = await open();
      await send(bloc, const DocumentFilterSelected(ScanFilter.grayscale));
      picker.next = '/second.jpg';
      await send(bloc, const DocumentPageAdded(ImageSource.gallery));
      expect(picker.requests, [ImageSource.gallery]);
      expect(bloc.state.current, 1);
      expect(bloc.state.step, EditorStep.corners);
      expect(bloc.state.filter, ScanFilter.grayscale);
      expect(bloc.state.canSave, isFalse, reason: 'corners not accepted yet');
    });

    test('back on a page just added removes it and its file', () async {
      final bloc = await open();
      picker.next = '/second.jpg';
      await send(bloc, const DocumentPageAdded(ImageSource.camera));
      expect(bloc.state.backLeaves, isFalse);
      await send(bloc, const DocumentStepBack());
      expect(order(bloc), ['/first.jpg']);
      expect(bloc.state.step, EditorStep.filter);
      expect(bloc.state.backLeaves, isTrue);
      expect(repository.deleted, ['/stored/1_1.jpg']);
    });

    test('moving pages keeps the edited one selected, with its look', () async {
      final bloc = await open();
      await addPage(bloc, '/second.jpg');
      await addPage(bloc, '/third.jpg');
      await send(bloc, const DocumentFilterSelected(ScanFilter.blackWhite));

      await send(bloc, const DocumentPageMoved(2, 0));
      expect(order(bloc), ['/stored/1_2.jpg', '/first.jpg', '/stored/1_1.jpg']);
      expect(bloc.state.current, 0);
      expect(bloc.state.filter, ScanFilter.blackWhite);

      await send(bloc, const DocumentPageMoved(1, 2));
      expect(order(bloc), ['/stored/1_2.jpg', '/stored/1_1.jpg', '/first.jpg']);
      expect(bloc.state.current, 0);
      expect(bloc.state.pages.last.filter, ScanFilter.magicColor);
    });

    test('removing pages keeps a sensible one selected', () async {
      final bloc = await open();
      await addPage(bloc, '/second.jpg');
      await addPage(bloc, '/third.jpg');
      final third = bloc.state.page.imagePath;

      await send(bloc, const DocumentPageRemoved(0)); // before the current one
      expect(bloc.state.page.imagePath, third);
      expect(bloc.state.current, 1);
      await send(bloc, const DocumentPageRemoved(1)); // the current, last one
      expect(order(bloc), ['/stored/1_1.jpg']);
      expect(bloc.state.current, 0);
      await send(bloc, const DocumentPageRemoved(0)); // never the only one
      expect(bloc.state.pages, hasLength(1));
    });

    test('selecting a page shows its own preview without a render', () async {
      final bloc = await open();
      await addPage(bloc, '/second.jpg');
      await send(bloc, const DocumentPageSelected(0));
      expect(bloc.state.previewPath, '/render_1.jpg');
      expect(repository.renders, hasLength(2));
    });

    test('problems adding a page are reported, also when repeated', () async {
      final bloc = await open();
      picker.next = '/bad.jpg';
      repository.failAnalyze = true;
      await send(bloc, const DocumentPageAdded(ImageSource.camera));
      final first = bloc.state.notice;
      expect(first!.title, 'Page not added');
      await send(bloc, const DocumentPageAdded(ImageSource.camera));
      expect(bloc.state.notice, isNot(same(first)));
      expect(bloc.state.pages, hasLength(1));
      expect(bloc.state.busy, isFalse);
    });

    test('there is a page limit', () async {
      final bloc = await open();
      for (var i = 1; i < DocumentEditorState.maxPages; i++) {
        await addPage(bloc, '/page_$i.jpg');
      }
      expect(bloc.state.canAddPage, isFalse);
      final asked = picker.requests.length;
      await send(bloc, const DocumentPageAdded(ImageSource.camera));
      expect(bloc.state.pages, hasLength(DocumentEditorState.maxPages));
      expect(bloc.state.notice!.title, 'Page limit');
      expect(picker.requests, hasLength(asked));
    });
  });

  group('saving', () {
    late Directory dir;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('imageflow_doc_bloc');
      repository.exportPath = '${dir.path}/out.pdf';
      File(repository.exportPath!).writeAsBytesSync([1, 2, 3, 4]);
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('one PDF in page order; only the first photo is kept', () async {
      final bloc = await open();
      await addPage(bloc, '/second.jpg');
      await send(bloc, const DocumentPageMoved(1, 0));

      bloc.add(const DocumentEditorSaved());
      final done = await bloc.stream.firstWhere((s) => s.savedItemId != null);
      expect(done.busy, isFalse);
      expect(repository.exported, ['/render_2.jpg', '/render_1.jpg']);
      final item = repository.saved!;
      expect(item.title, 'Scan · 2 pages');
      expect(item.originalPath, '/stored/1_1.jpg');
      expect(item.fileSizeBytes, 4);
      expect(
        item.extractedText,
        '--- Page 1 ---\ntext of /second.jpg\n\n--- Page 2 ---\nfirst text',
      );

      await bloc.close();
      expect(repository.deleted.toSet(), {
        '/render_1.jpg',
        '/render_2.jpg',
        '/first.jpg',
      });
    });

    test('a failed save is reported and can be tried again', () async {
      final good = repository.exportPath;
      repository.exportPath = null;
      final bloc = await open();
      await send(bloc, const DocumentEditorSaved());
      expect(bloc.state.notice!.title, 'Save failed');
      expect(bloc.state.busy, isFalse);

      repository.exportPath = good;
      bloc.add(const DocumentEditorSaved());
      await bloc.stream.firstWhere((s) => s.savedItemId != null);
      expect(repository.saved!.title, 'Document Scan');
      expect(repository.saved!.extractedText, 'first text');
    });
  });

  test('leaving without saving deletes every photo and preview', () async {
    final bloc = await open();
    await addPage(bloc, '/second.jpg');
    await bloc.close();
    expect(repository.deleted.toSet(), {
      '/render_1.jpg',
      '/render_2.jpg',
      '/first.jpg',
      '/stored/1_1.jpg',
    });
  });

  test('leaving during a render is safe', () async {
    final bloc = await open();
    repository.gate = Completer();
    await send(bloc, const DocumentFilterSelected(ScanFilter.blackWhite));
    await bloc.close();
    final last = bloc.state;
    repository.gate!.complete();
    await pumpEventQueue(); // would throw if the bloc emitted after closing
    expect(bloc.state, last);
  });

  test('a new photo is handed over; cancelling keeps editing', () async {
    final bloc = build();
    await send(bloc, const DocumentPhotoReplaced(ImageSource.camera));
    expect(bloc.state.newPhotoPath, isNull);
    picker.next = '/new.jpg';
    await send(bloc, const DocumentPhotoReplaced(ImageSource.gallery));
    expect(bloc.state.newPhotoPath, '/new.jpg');
  });

  test('a picker that fails is reported', () async {
    final bloc = build(withPicker: BrokenPicker());
    await send(bloc, const DocumentPhotoReplaced(ImageSource.camera));
    expect(bloc.state.notice!.message, 'Could not open the camera or gallery.');
    await send(bloc, const DocumentCornersAccepted());
    await send(bloc, const DocumentPageAdded(ImageSource.camera));
    expect(bloc.state.pages, hasLength(1));
    expect(bloc.state.busy, isFalse);
  });
}
