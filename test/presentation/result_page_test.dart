import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img;
import 'package:image_flow/core/service_locator.dart';
import 'package:image_flow/domain/entities/processed_item.dart';
import 'package:image_flow/domain/entities/processing_type.dart';
import 'package:image_flow/domain/repositories/history_repository.dart';
import 'package:image_flow/presentation/result/result_binding.dart';
import 'package:image_flow/presentation/result/result_page.dart';
import 'package:image_flow/presentation/routes/app_routes.dart';

import 'fake_history_repository.dart';

void main() {
  late Directory dir;
  late String before;
  late String after;
  late FakeHistoryRepository history;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('imageflow_result');
    before = '${dir.path}/before.png';
    after = '${dir.path}/after.png';
    final png = img.encodePng(img.Image(width: 40, height: 60));
    File(before).writeAsBytesSync(png);
    File(after).writeAsBytesSync(png);
    history = FakeHistoryRepository();
    getIt.registerSingleton<HistoryRepository>(history);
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

  void addItem(ProcessingType type, {String? text}) =>
      history.items['a'] = ProcessedItem(
        id: 'a',
        type: type,
        createdAt: DateTime(2026, 3, 4),
        originalPath: before,
        outputPath: after,
        thumbnailPath: after,
        title: 'Scan · 2 pages',
        fileSizeBytes: 1536,
        extractedText: text,
      );

  Future<void> openResult(WidgetTester tester) async {
    // A tall screen so the whole scan result fits.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/start',
        getPages: [
          GetPage(name: '/start', page: () => const Text('Start')),
          GetPage(
            name: AppRoutes.result,
            page: ResultPage.new,
            binding: ResultBinding(),
          ),
        ],
      ),
    );
    Get.toNamed(AppRoutes.result, arguments: {'itemId': 'a'});
    await tester.pumpAndSettle();
  }

  /// Lets a snackbar finish, so no timer is left and it covers nothing.
  Future<void> waitForSnackbar(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  String shownImage(WidgetTester tester) =>
      (tester.widget<Image>(find.byType(Image)).image as FileImage).file.path;

  testWidgets('a protected photo switches between before and after', (
    tester,
  ) async {
    addItem(ProcessingType.face);
    await openResult(tester);

    expect(find.text('Faces protected'), findsOneWidget);
    expect(find.byTooltip('Share'), findsOneWidget);
    expect(shownImage(tester), before);

    await tester.tap(find.text('After'));
    await tester.pumpAndSettle();
    expect(shownImage(tester), after);
    await tester.tap(find.text('After'));
    await tester.pumpAndSettle();
    expect(shownImage(tester), after, reason: 'a second tap changes nothing');

    await tester.tap(find.text('Before'));
    await tester.pumpAndSettle();
    expect(shownImage(tester), before);
  });

  testWidgets('a scan shows its file, and no text box without text', (
    tester,
  ) async {
    addItem(ProcessingType.document);
    await openResult(tester);

    expect(find.text('PDF Created'), findsOneWidget);
    expect(find.text('Scan · 2 pages'), findsOneWidget);
    expect(find.text('1.5 KB'), findsOneWidget);
    expect(find.text('Open PDF'), findsOneWidget);
    expect(find.text('Extracted Text'), findsNothing);
  });

  testWidgets('the extracted text can be searched and cleared', (tester) async {
    addItem(ProcessingType.document, text: 'Alice was here. alice left.');
    await openResult(tester);

    List<String> highlighted() {
      final span = tester
          .widget<SelectableText>(find.byType(SelectableText))
          .textSpan!;
      return [
        for (final s in span.children!.cast<TextSpan>())
          if (s.style?.backgroundColor != null) s.text!,
      ];
    }

    expect(find.text('27 characters'), findsOneWidget);
    expect(highlighted(), isEmpty);

    await tester.enterText(find.byType(TextField), 'ALICE');
    await tester.pumpAndSettle();
    expect(highlighted(), ['Alice', 'alice']);

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pumpAndSettle();
    expect(highlighted(), isEmpty);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(find.byIcon(Icons.clear), findsNothing);
  });

  testWidgets('the extracted text can be copied', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    addItem(ProcessingType.document, text: 'page text');
    await openResult(tester);

    await tester.tap(find.byTooltip('Copy to clipboard'));
    await tester.pumpAndSettle();
    expect(copied, 'page text');
    expect(find.text('Text copied to clipboard'), findsOneWidget);
    await waitForSnackbar(tester);
  });

  testWidgets('a missing result explains and goes back', (tester) async {
    await openResult(tester);

    expect(find.text('Failed to Load Result'), findsOneWidget);
    expect(find.textContaining('Failed to load result'), findsOneWidget);
    expect(find.byTooltip('Share'), findsNothing);
    await waitForSnackbar(tester);

    await tester.tap(find.text('Go Back'));
    await tester.pumpAndSettle();
    expect(find.text('Start'), findsOneWidget);
  });
}
