import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img;
import 'package:image_flow/domain/entities/document_detection.dart';
import 'package:image_flow/domain/entities/pixel_rect.dart';
import 'package:image_flow/domain/entities/quad.dart';
import 'package:image_flow/domain/entities/scan_filter.dart';
import 'package:image_flow/domain/repositories/image_processing_repository.dart';
import 'package:image_flow/presentation/common/photo_picker.dart';
import 'package:image_flow/presentation/document_editor/document_editor_args.dart';
import 'package:image_flow/presentation/document_editor/document_editor_binding.dart';
import 'package:image_flow/presentation/document_editor/document_editor_page.dart';
import 'package:image_flow/presentation/routes/app_routes.dart';
import 'package:image_picker/image_picker.dart';

import 'fake_photo_picker.dart';

/// Records renders and returns a real (tiny) image for every preview.
class FakeRepository implements ImageProcessingRepository {
  FakeRepository(this.imagePath);

  final String imagePath;
  final renders = <ScanFilter>[];

  @override
  Future<String> renderScan(
    String path,
    Quad quad,
    ScanFilter filter,
    String id,
  ) async {
    renders.add(filter);
    return imagePath;
  }

  @override
  Future<void> deleteFiles(Iterable<String> paths) async {}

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
    Get.put<ImageProcessingRepository>(repository);
    picker = FakePhotoPicker();
    Get.put<PhotoPicker>(picker);
  });

  tearDown(() {
    Get.reset();
    dir.deleteSync(recursive: true);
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
    expect(Get.arguments, {'imagePath': '/new/page.jpg'});
  });
}
