import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:image_flow/core/service_locator.dart';
import 'package:image_flow/domain/entities/processed_item.dart';
import 'package:image_flow/domain/entities/processing_type.dart';
import 'package:image_flow/domain/repositories/history_repository.dart';
import 'package:image_flow/presentation/common/photo_picker.dart';
import 'package:image_flow/presentation/home/home_binding.dart';
import 'package:image_flow/presentation/home/home_page.dart';
import 'package:image_flow/presentation/result/result_cubit.dart';
import 'package:image_flow/presentation/result/result_page.dart';
import 'package:image_flow/presentation/routes/app_routes.dart';
import 'package:image_picker/image_picker.dart';

import 'fake_history_repository.dart';
import 'fake_photo_picker.dart';

ProcessedItem item(String id, ProcessingType type, String title, int day) =>
    ProcessedItem(
      id: id,
      type: type,
      createdAt: DateTime(2026, 1, day),
      originalPath: '/none/$id.jpg',
      outputPath: '/none/$id.out',
      thumbnailPath: '/none/$id.thumb.jpg', // missing: the card shows an icon
      title: title,
    );

void main() {
  late FakeHistoryRepository history;
  late FakePhotoPicker picker;

  setUp(() {
    history = FakeHistoryRepository();
    picker = FakePhotoPicker();
    getIt.registerSingleton<HistoryRepository>(history);
    getIt.registerSingleton<PhotoPicker>(picker);
  });

  tearDown(() async {
    Get.reset();
    await getIt.reset();
  });

  Future<void> openHome(WidgetTester tester) async {
    // A tall screen so the whole history fits.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: AppRoutes.home,
        getPages: [
          GetPage(
            name: AppRoutes.home,
            page: HomePage.new,
            binding: HomeBinding(),
          ),
          GetPage(
            name: AppRoutes.processing,
            page: () => const Text('Processing'),
          ),
          GetPage(
            name: AppRoutes.result,
            page: () => BlocProvider(
              create: (_) => ResultCubit(history)..load('x'),
              child: const ResultPage(),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('history shows newest first and filters by type', (tester) async {
    history.items
      ..['a'] = item('a', ProcessingType.document, 'Document Scan', 1)
      ..['b'] = item('b', ProcessingType.face, '2 faces blurred', 2)
      ..['c'] = item('c', ProcessingType.document, 'Scan · 3 pages', 3);
    await openHome(tester);

    expect(find.text('3 items'), findsOneWidget);
    expect(find.text('All  3'), findsOneWidget);
    expect(find.text('Documents  2'), findsOneWidget);
    expect(find.text('Faces  1'), findsOneWidget);
    final newest = tester.getTopLeft(find.text('Scan · 3 pages'));
    final oldest = tester.getTopLeft(find.text('Document Scan'));
    expect(newest.dy <= oldest.dy, isTrue, reason: 'newest is first');

    await tester.tap(find.text('Faces  1'));
    await tester.pumpAndSettle();
    expect(find.text('2 faces blurred'), findsOneWidget);
    expect(find.text('Document Scan'), findsNothing);

    await tester.tap(find.text('All  3'));
    await tester.pumpAndSettle();
    expect(find.text('Document Scan'), findsOneWidget);
  });

  testWidgets('the list follows history changes from any screen', (
    tester,
  ) async {
    await openHome(tester);
    expect(find.text('No scans or protected photos yet'), findsOneWidget);

    await history.save(item('x', ProcessingType.face, '1 face pixelated', 5));
    await tester.pumpAndSettle();
    expect(find.text('1 face pixelated'), findsOneWidget);

    // Long-press deletes after confirming.
    await tester.longPress(find.text('1 face pixelated'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(history.items, isEmpty);
    expect(find.text('No scans or protected photos yet'), findsOneWidget);
  });

  testWidgets('the list still follows changes after Done on a result', (
    tester,
  ) async {
    await openHome(tester);
    Get.toNamed(AppRoutes.processing);
    await tester.pumpAndSettle();
    // Like the editors: save first, then show the real result screen.
    await history.save(item('x', ProcessingType.face, '8 faces pixelated', 5));
    Get.offNamed(AppRoutes.result);
    await tester.pumpAndSettle();
    expect(find.text('Faces protected'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.home);
    expect(find.text('8 faces pixelated'), findsOneWidget);

    await tester.longPress(find.text('8 faces pixelated'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(history.items, isEmpty);
    expect(find.text('8 faces pixelated'), findsNothing);
  });

  testWidgets('smart capture lets the analysis decide', (tester) async {
    await openHome(tester);

    // Cancelled camera: nothing happens.
    await tester.tap(find.text('Camera'));
    await tester.pumpAndSettle();
    expect(picker.requests, [ImageSource.camera]);
    expect(Get.currentRoute, AppRoutes.home);

    picker.next = '/picked/photo.jpg';
    await tester.tap(find.text('Gallery'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.processing);
    expect(Get.arguments, {'imagePath': '/picked/photo.jpg'});
  });

  testWidgets('a tool opens its editor directly', (tester) async {
    await openHome(tester);

    picker.next = '/picked/page.jpg';
    await tester.tap(find.text('Scan document'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take a photo'));
    await tester.pumpAndSettle();
    expect(picker.requests, [ImageSource.camera]);
    expect(Get.arguments, {
      'imagePath': '/picked/page.jpg',
      'mode': ProcessingType.document,
    });
  });
}
