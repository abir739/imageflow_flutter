import 'package:get/get.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/repositories/history_repository.dart';
import '../routes/app_routes.dart';

// Controller for the Home screen.
class HomeController extends GetxController {
  HomeController(this._repository);

  final HistoryRepository _repository;

  final items = <ProcessedItem>[].obs;
  final isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    loadHistory();
  }

  Future<void> loadHistory() async {
    try {
      isLoading.value = true;
      items.value = await _repository.getAll();
    } catch (e) {
      Get.snackbar('Error', 'Failed to load history: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteItem(String id) async {
    try {
      await _repository.delete(id);
      await loadHistory(); // Refresh list
      Get.snackbar('Success', 'Item deleted');
    } catch (e) {
      Get.snackbar('Error', 'Failed to delete: $e');
    }
  }

  void navigateToCapture() {
    Get.toNamed(AppRoutes.capture);
  }

  void navigateToDetail(String itemId) {
    Get.toNamed(AppRoutes.historyDetail, arguments: {'itemId': itemId});
  }
}