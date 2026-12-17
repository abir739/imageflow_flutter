import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:image_flow/core/service_locator.dart';
import 'package:image_flow/domain/entities/document_detection.dart';
import 'package:image_flow/domain/entities/face_effect.dart';
import 'package:image_flow/domain/entities/face_region.dart';
import 'package:image_flow/domain/entities/image_analysis.dart';
import 'package:image_flow/domain/entities/pixel_rect.dart';
import 'package:image_flow/domain/entities/processed_image.dart';
import 'package:image_flow/domain/entities/processed_item.dart';
import 'package:image_flow/domain/entities/quad.dart';
import 'package:image_flow/domain/entities/rendered_image.dart';
import 'package:image_flow/domain/entities/scan_filter.dart';
import 'package:image_flow/domain/repositories/history_repository.dart';
import 'package:image_flow/domain/repositories/image_processing_repository.dart';
import 'package:image_flow/presentation/common/photo_picker.dart';
import 'package:image_flow/presentation/routes/app_router.dart';
import 'package:image_flow/presentation/routes/app_routes.dart';

import 'fake_history_repository.dart';
import 'fake_photo_picker.dart';
import 'test_router.dart';

/// The whole pipeline with one face on every photo, without plugins.
class FakePipeline implements ImageProcessingRepository {
  FakePipeline(this.imagePath, this.history);

  final String imagePath;
  final HistoryRepository history;
  final deleted = <String>[];

  @override
  Future<ImageAnalysis> analyze(String path) async => const ImageAnalysis(
    faces: [FaceRegion(bounds: PixelRect(2, 2, 18, 20))],
    textBoxes: [],
    text: 'page text',
  );

  @override
  Future<String> persistOriginal(String path, String id) async => imagePath;

  @override
  Future<RenderedImage> renderFaces(
    String path,
    List<FaceRegion> faces,
    FaceEffect effect,
    String id,
  ) async => RenderedImage(path: imagePath, width: 40, height: 60);

  @override
  Future<ProcessedImage> exportImage(String renderPath, String id) async =>
      ProcessedImage(outputPath: imagePath, thumbnailPath: imagePath);

  @override
  Future<DocumentDetection> detectDocument(
    String path,
    List<PixelRect> textBoxes,
  ) async => DocumentDetection(
    imageWidth: 40,
    imageHeight: 60,
    quad: Quad.fromRect(const PixelRect(2, 2, 38, 58)),
    source: DetectionSource.edges,
  );

  @override
  Future<String> renderScan(
    String path,
    Quad quad,
    ScanFilter filter,
    String id,
  ) async => imagePath;

  @override
  Future<ProcessedImage> exportDocument(List<String> scans, String id) async =>
      ProcessedImage(outputPath: imagePath, thumbnailPath: imagePath);

  @override
  Future<void> saveProcessingResult(ProcessedItem item) => history.save(item);

  @override
  Future<void> deleteFiles(Iterable<String> paths) async =>
      deleted.addAll(paths);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Complete flows through the real routes, with the real Cubits and Blocs.
void main() {
  late Directory dir;
  late FakeHistoryRepository history;
  late FakePhotoPicker picker;
  late GoRouter router;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('imageflow_router');
    final path = '${dir.path}/photo.png';
    File(
      path,
    ).writeAsBytesSync(img.encodePng(img.Image(width: 40, height: 60)));
    history = FakeHistoryRepository();
    picker = FakePhotoPicker()..next = path;
    getIt
      ..registerSingleton<HistoryRepository>(history)
      ..registerSingleton<PhotoPicker>(picker)
      ..registerSingleton<ImageProcessingRepository>(
        FakePipeline(path, history),
      );
  });

  tearDown(() async {
    await getIt.reset();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows can keep a decoded image locked; the system cleans temp.
    }
  });

  Future<void> openApp(WidgetTester tester) async {
    // A tall screen so every list and button is visible.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    router = createRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  }

  /// Saving reads a file size from disk: let real time pass.
  Future<void> waitForDisk(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('photo -> face editor -> result -> home -> details -> delete', (
    tester,
  ) async {
    await openApp(tester);
    await tester.tap(find.text('Gallery'));
    await tester.pumpAndSettle();
    expect(router.path, AppRoutes.faceEditor);

    await tester.tap(find.text('Save'));
    await waitForDisk(tester);
    expect(router.path, AppRoutes.result);
    expect(find.text('Faces protected'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(router.path, AppRoutes.home);
    expect(router.canPop(), isFalse, reason: 'nothing is left behind home');
    expect(find.text('1 face blurred'), findsOneWidget);

    await tester.tap(find.text('1 face blurred'));
    await tester.pumpAndSettle();
    expect(router.path, AppRoutes.historyDetail);
    expect(find.text('Face Processing'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(router.path, AppRoutes.home);
    expect(history.items, isEmpty);
    expect(find.text('No scans or protected photos yet'), findsOneWidget);
  });

  testWidgets('document tool -> look -> PDF result -> home', (tester) async {
    await openApp(tester);
    await tester.tap(find.text('Scan document'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take a photo'));
    await tester.pumpAndSettle();
    expect(router.path, AppRoutes.documentEditor);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save PDF'));
    await waitForDisk(tester);
    expect(router.path, AppRoutes.result);
    expect(find.text('PDF Created'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(router.path, AppRoutes.home);
    expect(find.text('Document Scan'), findsOneWidget);
  });

  testWidgets('retaking starts a fresh editor; discard returns home', (
    tester,
  ) async {
    await openApp(tester);
    await tester.tap(find.text('Camera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pixelate'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute(); // system back
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retake photo'));
    await tester.pumpAndSettle();
    expect(router.path, AppRoutes.faceEditor);
    final blur = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Blur'),
    );
    expect(blur.selected, isTrue, reason: 'earlier choices are gone');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(router.path, AppRoutes.home);
    expect(router.canPop(), isFalse);
    expect(history.items, isEmpty);
  });

  for (final path in [AppRoutes.faceEditor, AppRoutes.documentEditor]) {
    testWidgets('$path without a photo goes home', (tester) async {
      await openApp(tester);
      router.go(path);
      await tester.pumpAndSettle();
      expect(router.path, AppRoutes.home);
      expect(find.text('Smart capture'), findsOneWidget);
    });
  }

  testWidgets('screens opened without their data explain it and lead home', (
    tester,
  ) async {
    await openApp(tester);
    Future<void> goBack() async {
      await tester.pump(const Duration(seconds: 5)); // let the message go
      await tester.pumpAndSettle();
      await tester.tap(find.text('Go Back'));
      await tester.pumpAndSettle();
      expect(router.path, AppRoutes.home);
    }

    router.go(AppRoutes.processing);
    await tester.pumpAndSettle();
    expect(find.text('No image provided'), findsOneWidget);
    await goBack();

    router.go(AppRoutes.result);
    await tester.pumpAndSettle();
    expect(find.text('Failed to Load Result'), findsOneWidget);
    await goBack();

    router.go(AppRoutes.historyDetail);
    await tester.pumpAndSettle();
    expect(find.text('Item Not Found'), findsOneWidget);
    await goBack();
  });
}
