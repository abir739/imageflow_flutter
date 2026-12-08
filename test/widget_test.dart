import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:image_flow/domain/entities/processed_item.dart';
import 'package:image_flow/domain/repositories/history_repository.dart';
import 'package:image_flow/main.dart';

/// In-memory history, so the app starts without Hive or plugins.
class FakeHistoryRepository implements HistoryRepository {
  final items = <String, ProcessedItem>{};

  @override
  Future<List<ProcessedItem>> getAll() async => items.values.toList();

  @override
  Future<ProcessedItem?> getById(String id) async => items[id];

  @override
  Future<void> save(ProcessedItem item) async => items[item.id] = item;

  @override
  Future<void> delete(String id) async => items.remove(id);

  @override
  Future<void> clear() async => items.clear();
}

class TestBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<HistoryRepository>(FakeHistoryRepository(), permanent: true);
  }
}

void main() {
  tearDown(Get.reset);

  testWidgets('app starts on the home screen with an empty history', (
    tester,
  ) async {
    await tester.pumpWidget(ImageFlowApp(initialBinding: TestBinding()));
    await tester.pumpAndSettle();

    expect(find.text('ImageFlow'), findsOneWidget);
    expect(find.text('No processed images yet'), findsOneWidget);
    expect(find.text('Tap + to get started'), findsOneWidget);
  });
}
