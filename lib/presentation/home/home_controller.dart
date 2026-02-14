import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/repositories/history_repository.dart';
import '../routes/app_routes.dart';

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

  // refresh when page becomes visible again
  @override
  void onReady() {
    super.onReady();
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
      Get.snackbar(
        'Success',
        'Item deleted',
        snackPosition: SnackPosition.TOP,
        duration: const Duration(seconds: 2),
      );
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to delete: $e',
        snackPosition: SnackPosition.TOP,
      );
    }
  }

  // delete confirmation
  void showDeleteConfirmation(String itemId) {
    Get.dialog(
      AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: const Text(
          'Delete Item',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Are you sure you want to delete this item?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Get.back();
            },
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Get.back();
              // ensure dialog is closed before deletion
              Future.delayed(const Duration(milliseconds: 100), () {
                deleteItem(itemId);
              });
            },
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
      barrierDismissible: true, // allow dismissing by tapping outside
    );
  }

  void navigateToCapture() {
    Get.toNamed(AppRoutes.capture);
  }

  void navigateToDetail(String itemId) async {
    await Get.toNamed(AppRoutes.historyDetail, arguments: {'itemId': itemId});
    // Refresh list when returning from detail page
    await loadHistory();
  }
}