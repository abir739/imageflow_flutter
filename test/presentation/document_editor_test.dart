import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img;
import 'package:image_flow/core/service_locator.dart';
import 'package:image_flow/domain/entities/document_detection.dart';
import 'package:image_flow/domain/entities/image_analysis.dart';
import 'package:image_flow/domain/entities/pixel_rect.dart';
import 'package:image_flow/domain/entities/processed_image.dart';
import 'package:image_flow/domain/entities/processed_item.dart';
import 'package:image_flow/domain/entities/quad.dart';
import 'package:image_flow/domain/entities/scan_filter.dart';
import 'package:image_flow/domain/entities/processing_type.dart';
import 'package:image_flow/domain/repositories/image_processing_repository.dart';
import 'package:image_flow/presentation/common/photo_picker.dart';
import 'package:image_flow/presentation/document_editor/document_editor_args.dart';
import 'package:image_flow/presentation/document_editor/document_editor_binding.dart';
import 'package:image_flow/presentation/document_editor/document_editor_controller.dart';
import 'package:image_flow/presentation/document_editor/document_editor_page.dart';
import 'package:image_flow/presentation/routes/app_routes.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import 'fake_photo_picker.dart';

/// Records what the editor asks for. Every file it returns is a real copy
/// of the test image, so thumbnails and previews load.
class FakeRepository implements ImageProcessingRepository {
  FakeRepository(this.imagePath);

  final String imagePath;
  final renders = <ScanFilter>[];
  final deleted = <String>[];
  List<String>? exported;
  ProcessedItem? saved;

  String _copy(String name) {
    final target = p.join(p.dirname(imagePath), name);
    File(imagePath).copySync(target);
    return target;
  }

  @override
  Future<String> renderScan(
    String path,
    Quad quad,
    ScanFilter filter,
    String id,
  ) async {
    renders.add(filter);
    return _copy('scan_${p.basenameWithoutExtension(path)}_${filter.name}.png');
  }

  @override
  Future<ImageAnalysis> analyze(String path) async => ImageAnalysis(
    faces: const [],
    textBoxes: const [],
    text: 'text of ${p.basename(path)}',
  );

  @override
  Future<String> persistOriginal(String path, String id) async =>
      _copy('original_$id.png');

  @override
  Future<DocumentDetection> detectDocument(
    String path,
    List<PixelRect> textBoxes,
  ) async => DocumentDetection(
    imageWidth: 40,
    imageHeight: 60,
    quad: Quad.fromRect(const PixelRect(4, 4, 36, 56)),
    source: DetectionSource.edges,
  );

  @override
  Future<ProcessedImage> exportDocument(List<String> scans, String id) async {
    exported = scans;
    return ProcessedImage(
      outputPath: _copy('doc_$id.pdf'),
      thumbnailPath: imagePath,
    );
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

void main() {
  late Directory dir;
  late String imagePath;
  late FakeRepository repository;
  late FakePhotoPicker picker;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('imageflow_editor');
    imagePath = '${dir.path}/page.png';
    File(
      imagePath,
    ).writeAsBytesSync(img.encodePng(img.Image(width: 40, height: 60)));
    repository = FakeRepository(imagePath);
    getIt.registerSingleton<ImageProcessingRepository>(repository);
    picker = FakePhotoPicker();
    getIt.registerSingleton<PhotoPicker>(picker);
  });

  tearDown(() async {
    Get.reset();
    await getIt.reset();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows keeps a file locked while an image is still being decoded;
      // the system cleans its temp folder anyway.
    }
  });

  Future<void> openEditor(WidgetTester tester, DetectionSource source) async {
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/start',
        getPages: [
          GetPage(name: '/start', page: () => const SizedBox()),
          GetPage(
            name: AppRoutes.processing,
            page: () => const Text('Processing'),
          ),
          GetPage(name: AppRoutes.result, page: () => const Text('Result')),
          GetPage(
            name: AppRoutes.documentEditor,
            page: DocumentEditorPage.new,
            binding: DocumentEditorBinding(),
          ),
        ],
      ),
    );
    Get.toNamed(
      AppRoutes.documentEditor,
      arguments: DocumentEditorArgs(
        id: '1',
        imagePath: imagePath,
        detection: DocumentDetection(
          imageWidth: 40,
          imageHeight: 60,
          quad: Quad.fromRect(const PixelRect(2, 2, 38, 58)),
          source: source,
        ),
        extractedText: 'text',
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('corners step, then filter step with working chips', (
    tester,
  ) async {
    await openEditor(tester, DetectionSource.edges);

    expect(find.text('Adjust corners'), findsOneWidget);
    expect(
      find.text('Page found. Drag the corners to adjust.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.text('Choose a look'), findsOneWidget);
    for (final f in ScanFilter.values) {
      expect(find.text(f.label), findsOneWidget);
    }
    expect(repository.renders, [ScanFilter.magicColor]);

    await tester.tap(find.text('B&W Scan'));
    await tester.pumpAndSettle();
    expect(repository.renders, [ScanFilter.magicColor, ScanFilter.blackWhite]);

    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'B&W Scan'),
    );
    expect(chip.selected, isTrue);

    // Going back keeps rendered previews: no new render for magic color.
    await tester.tap(find.text('Magic Color'));
    await tester.pumpAndSettle();
    expect(repository.renders.length, 2);
  });

  testWidgets('hint asks for manual corners when no page was found', (
    tester,
  ) async {
    await openEditor(tester, DetectionSource.text);
    expect(
      find.text('Page edges not found. Drag the corners onto the page.'),
      findsOneWidget,
    );
  });

  testWidgets('back on the corners step offers a new photo, no save', (
    tester,
  ) async {
    await openEditor(tester, DetectionSource.edges);

    await tester.binding.handlePopRoute(); // system back
    await tester.pumpAndSettle();
    expect(find.text('Leave without saving?'), findsOneWidget);
    expect(find.text('Save'), findsNothing, reason: 'nothing rendered yet');

    picker.next = '/new/page.jpg';
    await tester.tap(find.text('Choose another photo'));
    await tester.pumpAndSettle();
    expect(picker.requests, [ImageSource.gallery]);
    expect(Get.currentRoute, AppRoutes.processing);
    expect(Get.arguments, {
      'imagePath': '/new/page.jpg',
      'mode': ProcessingType.document,
    });
  });

  Future<void> addPage(
    WidgetTester tester,
    String photo, {
    String source = 'Take a photo',
  }) async {
    picker.next = photo;
    await tester.tap(find.text('Add page'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(source));
    await tester.pumpAndSettle();
  }

  testWidgets('adds, reorders and removes pages, then saves one PDF', (
    tester,
  ) async {
    await openEditor(tester, DetectionSource.edges);
    final controller = Get.find<DocumentEditorController>();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('B&W Scan'));
    await tester.pumpAndSettle();
    expect(find.text('Save PDF'), findsOneWidget);

    // Page 2 from the camera: corners first, with the current look.
    await addPage(tester, '/picked/second.jpg');
    expect(picker.requests, [ImageSource.camera]);
    expect(find.text('Adjust page 2'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(controller.filter.value, ScanFilter.blackWhite);
    expect(find.text('Save PDF · 2 pages'), findsOneWidget);

    // Page 3 from the gallery, then removed again.
    await addPage(tester, '/picked/third.jpg', source: 'Choose from gallery');
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(controller.pages.length, 3);
    final third = controller.pages[2].imagePath;
    await tester.tap(find.byTooltip('Remove page'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(controller.pages.length, 2);
    expect(controller.current.value, 1, reason: 'the last page is shown');
    expect(repository.deleted, contains(third));

    // Moving page 2 to the front keeps it selected.
    final second = controller.pages[1].imagePath;
    controller.movePage(1, 0);
    await tester.pumpAndSettle();
    expect(controller.pages.first.imagePath, second);
    expect(controller.current.value, 0);

    await tester.tap(find.text('Save PDF · 2 pages'));
    // Saving reads the PDF size from disk: let real time pass.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    expect(repository.exported, hasLength(2));
    expect(p.basename(repository.exported!.first), contains('original_1_1'));
    final item = repository.saved!;
    expect(item.title, 'Scan · 2 pages');
    expect(item.originalPath, second);
    expect(
      item.extractedText,
      '--- Page 1 ---\ntext of second.jpg\n\n--- Page 2 ---\ntext',
    );
    expect(Get.currentRoute, AppRoutes.result);
  });

  testWidgets('back on a page just added cancels it; then asks to save', (
    tester,
  ) async {
    await openEditor(tester, DetectionSource.edges);
    final controller = Get.find<DocumentEditorController>();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    await addPage(tester, '/picked/second.jpg');
    final added = controller.page.imagePath;
    await tester.binding.handlePopRoute(); // system back
    await tester.pumpAndSettle();
    expect(find.text('Choose a look'), findsOneWidget);
    expect(controller.pages.length, 1);
    expect(repository.deleted, contains(added));
    expect(find.text('Leave without saving?'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Leave without saving?'), findsOneWidget);
    expect(find.text("This scan hasn't been saved yet."), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Save'), findsOneWidget);
  });

  testWidgets('a cancelled picker adds nothing', (tester) async {
    await openEditor(tester, DetectionSource.edges);
    final controller = Get.find<DocumentEditorController>();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    picker.next = null;
    await tester.tap(find.text('Add page'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take a photo'));
    await tester.pumpAndSettle();
    expect(controller.pages.length, 1);
    expect(find.text('Choose a look'), findsOneWidget);
  });
}
