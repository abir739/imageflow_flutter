import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img;
import 'package:image_flow/core/service_locator.dart';
import 'package:image_flow/domain/entities/processed_item.dart';
import 'package:image_flow/domain/entities/processing_type.dart';
import 'package:image_flow/domain/repositories/history_repository.dart';
import 'package:image_flow/presentation/history_detail/history_detail_binding.dart';
import 'package:image_flow/presentation/history_detail/history_detail_page.dart';
import 'package:image_flow/presentation/routes/app_routes.dart';

import 'fake_history_repository.dart';

/// Fails on delete, like a full or locked disk.
class FailingDeleteRepository extends FakeHistoryRepository {
  @override
  Future<void> delete(String id) async => throw Exception('disk error');
}

void main() {
  late Directory dir;
  late String imagePath;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('imageflow_detail');
    imagePath = '${dir.path}/photo.png';
    File(
      imagePath,
    ).writeAsBytesSync(img.encodePng(img.Image(width: 40, height: 60)));
  });

  tearDown(() async {
    Get.reset();
    await getIt.reset();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows can keep a decoded image locked; the system cleans temp.
    }
  });

  ProcessedItem item(
    ProcessingType type, {
    String? title = 'My item',
    int? bytes = 2048,
  }) => ProcessedItem(
    id: 'a',
    type: type,
    createdAt: DateTime(2026, 3, 4, 15, 7),
    originalPath: imagePath,
    outputPath: imagePath,
    thumbnailPath: imagePath,
    title: title,
    fileSizeBytes: bytes,
  );

  Future<void> openDetail(
    WidgetTester tester,
    FakeHistoryRepository history,
  ) async {
    getIt.registerSingleton<HistoryRepository>(history);
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/start',
        getPages: [
          GetPage(name: '/start', page: () => const Text('Start')),
          GetPage(
            name: AppRoutes.historyDetail,
            page: HistoryDetailPage.new,
            binding: HistoryDetailBinding(),
          ),
        ],
      ),
    );
    Get.toNamed(AppRoutes.historyDetail, arguments: {'itemId': 'a'});
    await tester.pumpAndSettle();
  }

  /// Lets a snackbar finish, so no timer is left and it covers nothing.
  Future<void> waitForSnackbar(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  testWidgets('a protected photo shows its details, without a PDF button', (
    tester,
  ) async {
    final history = FakeHistoryRepository()
      ..items['a'] = item(ProcessingType.face, title: '2 faces blurred');
    await openDetail(tester, history);

    expect(find.text('2 faces blurred'), findsOneWidget);
    expect(find.text('Face Processing'), findsOneWidget);
    expect(find.text('Mar 4, 2026 • 3:07 PM'), findsOneWidget);
    expect(find.text('2.0 KB'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.byTooltip('Share'), findsOneWidget);
    expect(find.text('Open in PDF Viewer'), findsNothing);
  });

  testWidgets('a scan shows a PDF icon and can be opened', (tester) async {
    final history = FakeHistoryRepository()
      ..items['a'] = item(ProcessingType.document);
    await openDetail(tester, history);

    expect(find.text('Document Scan'), findsOneWidget);
    expect(find.byIcon(Icons.picture_as_pdf), findsOneWidget);
    expect(find.text('Open in PDF Viewer'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  for (final (bytes, label) in [
    (null, 'Unknown'),
    (500, '500 B'),
    (3 * 1024 * 1024, '3.0 MB'),
  ]) {
    testWidgets('file size $bytes is shown as $label', (tester) async {
      final history = FakeHistoryRepository()
        ..items['a'] = item(ProcessingType.document, bytes: bytes);
      await openDetail(tester, history);
      expect(find.text(label), findsOneWidget);
    });
  }

  testWidgets('an item that no longer exists explains and goes back', (
    tester,
  ) async {
    await openDetail(tester, FakeHistoryRepository());

    expect(find.text('Item Not Found'), findsOneWidget);
    expect(find.textContaining('Failed to load item'), findsOneWidget);
    expect(find.byTooltip('Share'), findsNothing);
    await waitForSnackbar(tester);

    await tester.tap(find.text('Go Back'));
    await tester.pumpAndSettle();
    expect(find.text('Start'), findsOneWidget);
  });

  testWidgets('delete asks first: cancel keeps, delete removes and leaves', (
    tester,
  ) async {
    final history = FakeHistoryRepository()
      ..items['a'] = item(ProcessingType.face);
    await openDetail(tester, history);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    expect(find.text('Delete Item'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Item'), findsNothing);
    expect(find.text('My item'), findsOneWidget);
    expect(history.items, hasLength(1));

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(history.items, isEmpty);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('Item removed from history'), findsOneWidget);
    await waitForSnackbar(tester);
  });

  testWidgets('a failed delete stays on the screen and says so', (
    tester,
  ) async {
    final history = FailingDeleteRepository()
      ..items['a'] = item(ProcessingType.face);
    await openDetail(tester, history);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Failed to delete'), findsOneWidget);
    expect(find.text('My item'), findsOneWidget);
    expect(history.items, hasLength(1));
    await waitForSnackbar(tester);
  });
}
