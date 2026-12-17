import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:image_flow/core/service_locator.dart';
import 'package:image_flow/domain/repositories/history_repository.dart';
import 'package:image_flow/main.dart';
import 'package:image_flow/presentation/common/photo_picker.dart';

import 'presentation/fake_history_repository.dart';
import 'presentation/fake_photo_picker.dart';

void main() {
  setUp(() {
    getIt.registerSingleton<HistoryRepository>(FakeHistoryRepository());
    getIt.registerSingleton<PhotoPicker>(FakePhotoPicker());
  });

  tearDown(() async {
    Get.reset();
    await getIt.reset();
  });

  testWidgets('app starts on the home screen with an empty history', (
    tester,
  ) async {
    await tester.pumpWidget(const ImageFlowApp());
    await tester.pumpAndSettle();

    expect(find.text('ImageFlow'), findsOneWidget);
    expect(find.text('Smart capture'), findsOneWidget);
    expect(find.text('No scans or protected photos yet'), findsOneWidget);
  });
}
