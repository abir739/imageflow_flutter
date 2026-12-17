import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img;
import 'package:image_flow/core/service_locator.dart';
import 'package:image_flow/domain/entities/face_effect.dart';
import 'package:image_flow/domain/entities/face_region.dart';
import 'package:image_flow/domain/entities/pixel_rect.dart';
import 'package:image_flow/domain/entities/rendered_image.dart';
import 'package:image_flow/domain/entities/processing_type.dart';
import 'package:image_flow/domain/repositories/image_processing_repository.dart';
import 'package:image_flow/presentation/common/photo_picker.dart';
import 'package:image_flow/presentation/face_editor/face_editor_args.dart';
import 'package:image_flow/presentation/face_editor/face_editor_binding.dart';
import 'package:image_flow/presentation/face_editor/face_editor_controller.dart';
import 'package:image_flow/presentation/face_editor/face_editor_page.dart';
import 'package:image_flow/presentation/routes/app_routes.dart';
import 'package:image_picker/image_picker.dart';

import 'fake_photo_picker.dart';

/// Records each render (effect and number of faces) and returns a real image.
class FakeRepository implements ImageProcessingRepository {
  FakeRepository(this.imagePath);

  final String imagePath;
  final renders = <(FaceEffect, int)>[];

  @override
  Future<RenderedImage> renderFaces(
    String path,
    List<FaceRegion> faces,
    FaceEffect effect,
    String id,
  ) async {
    renders.add((effect, faces.length));
    return RenderedImage(path: imagePath, width: 40, height: 60);
  }

  @override
  Future<void> deleteFiles(Iterable<String> paths) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  late Directory dir;
  late FakeRepository repository;
  late FakePhotoPicker picker;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('imageflow_faces_ui');
    final path = '${dir.path}/photo.png';
    File(
      path,
    ).writeAsBytesSync(img.encodePng(img.Image(width: 40, height: 60)));
    repository = FakeRepository(path);
    getIt.registerSingleton<ImageProcessingRepository>(repository);
    picker = FakePhotoPicker();
    getIt.registerSingleton<PhotoPicker>(picker);
  });

  tearDown(() async {
    Get.reset();
    await getIt.reset();
    dir.deleteSync(recursive: true);
  });

  Future<void> openEditor(WidgetTester tester) async {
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
            name: AppRoutes.faceEditor,
            page: FaceEditorPage.new,
            binding: FaceEditorBinding(),
          ),
        ],
      ),
    );
    Get.toNamed(
      AppRoutes.faceEditor,
      arguments: FaceEditorArgs(
        id: '1',
        imagePath: repository.imagePath,
        faces: const [
          FaceRegion(bounds: PixelRect(2, 2, 18, 20)),
          FaceRegion(bounds: PixelRect(22, 30, 38, 50)),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('all faces start selected and are blurred', (tester) async {
    await openEditor(tester);

    expect(find.text('Protect faces'), findsOneWidget);
    expect(find.textContaining('2 of 2 faces selected'), findsOneWidget);
    for (final e in FaceEffect.values) {
      expect(find.text(e.label), findsOneWidget);
    }
    // First the preview with both faces, then the plain original to compare.
    expect(repository.renders, [(FaceEffect.blur, 2), (FaceEffect.blur, 0)]);
  });

  testWidgets('changing effect and faces re-renders; none disables Save', (
    tester,
  ) async {
    await openEditor(tester);
    final controller = Get.find<FaceEditorController>();

    await tester.tap(find.text('Pixelate'));
    await tester.pumpAndSettle();
    expect(repository.renders.last, (FaceEffect.pixelate, 2));

    controller.toggleFace(0);
    await tester.pumpAndSettle();
    expect(find.textContaining('1 of 2 faces selected'), findsOneWidget);
    expect(repository.renders.last, (FaceEffect.pixelate, 1));

    controller.toggleFace(1);
    await tester.pumpAndSettle();
    expect(find.text('Tap a face to protect it'), findsOneWidget);
    final save = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Save'),
    );
    expect(save.onPressed, isNull);

    // Re-selecting both: the earlier render is reused, not recomputed.
    final before = repository.renders.length;
    controller.toggleFace(0);
    controller.toggleFace(1);
    await tester.pumpAndSettle();
    expect(repository.renders.length, before + 1, reason: 'only {0} is new');
  });

  testWidgets('the privacy note is shown', (tester) async {
    await openEditor(tester);
    expect(find.textContaining('Location, camera and date'), findsOneWidget);
  });

  testWidgets('undo, redo and undo all changes restore earlier choices', (
    tester,
  ) async {
    await openEditor(tester);
    final controller = Get.find<FaceEditorController>();
    IconButton button(String tooltip) => tester.widget<IconButton>(
      find.widgetWithIcon(
        IconButton,
        {'Undo': Icons.undo, 'Redo': Icons.redo}[tooltip]!,
      ),
    );

    expect(button('Undo').onPressed, isNull, reason: 'nothing to undo yet');
    expect(button('Redo').onPressed, isNull);

    await tester.tap(find.text('Pixelate'));
    await tester.pumpAndSettle();
    controller.toggleFace(0);
    await tester.pumpAndSettle();
    expect(controller.isEdited, isTrue);

    await tester.tap(find.byIcon(Icons.undo));
    await tester.pumpAndSettle();
    expect(controller.selected, {0, 1});
    expect(controller.effect.value, FaceEffect.pixelate);

    final rendersBefore = repository.renders.length;
    await tester.tap(find.byIcon(Icons.undo));
    await tester.pumpAndSettle();
    expect(controller.effect.value, FaceEffect.blur);
    expect(controller.isEdited, isFalse);
    expect(button('Undo').onPressed, isNull);
    expect(
      repository.renders.length,
      rendersBefore,
      reason: 'earlier previews are reused',
    );

    await tester.tap(find.byIcon(Icons.redo));
    await tester.pumpAndSettle();
    expect(controller.effect.value, FaceEffect.pixelate);

    // A new change clears redo.
    controller.toggleFace(1);
    await tester.pumpAndSettle();
    expect(button('Redo').onPressed, isNull);

    // Undo all changes from the menu, then undo that too.
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo all changes'));
    await tester.pumpAndSettle();
    expect(controller.effect.value, FaceEffect.blur);
    expect(controller.selected, {0, 1});
    expect(controller.isEdited, isFalse);

    await tester.tap(find.byIcon(Icons.undo));
    await tester.pumpAndSettle();
    expect(controller.effect.value, FaceEffect.pixelate);
    expect(controller.selected, {0});
  });

  testWidgets('back asks first: keep editing stays, discard leaves', (
    tester,
  ) async {
    await openEditor(tester);

    await tester.binding.handlePopRoute(); // system back
    await tester.pumpAndSettle();
    expect(find.text('Leave without saving?'), findsOneWidget);
    expect(find.text('Save'), findsNWidgets(2), reason: 'sheet and button');

    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Leave without saving?'), findsNothing);
    expect(Get.currentRoute, AppRoutes.faceEditor);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, '/start');
  });

  testWidgets('retake starts over with the new photo; cancel stays', (
    tester,
  ) async {
    await openEditor(tester);

    // Cancelled camera: still editing.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retake photo'));
    await tester.pumpAndSettle();
    expect(picker.requests, [ImageSource.camera]);
    expect(Get.currentRoute, AppRoutes.faceEditor);

    // New photo from the gallery via the menu: analysed from scratch.
    picker.next = '/new/photo.jpg';
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose another photo'));
    await tester.pumpAndSettle();
    expect(picker.requests.last, ImageSource.gallery);
    expect(Get.currentRoute, AppRoutes.processing);
    expect(Get.arguments, {
      'imagePath': '/new/photo.jpg',
      'mode': ProcessingType.face,
    });
    expect(find.text('Processing'), findsOneWidget);
  });
}
