import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:open_file/open_file.dart';
import 'package:intl/intl.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/repositories/history_repository.dart';

// Displays full details of a processed item from history
class HistoryDetailController extends GetxController {
  HistoryDetailController(this._repository);

  final HistoryRepository _repository;

  // reactive state
  final Rxn<ProcessedItem> item = Rxn<ProcessedItem>();
  final RxBool isLoading = true.obs;
  final RxString errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    _loadItem();
  }

  // get item from history 
  Future<void> _loadItem() async {
    try {
      isLoading.value = true;

      // get item ID from navigation arguments
      final args = Get.arguments as Map<String, dynamic>?;
      if (args == null || !args.containsKey('itemId')) {
        throw Exception('No item ID provided');
      }

      final itemId = args['itemId'] as String;

      // load from repository
      final loadedItem = await _repository.getById(itemId);
      
      if (loadedItem == null) {
        throw Exception('Item not found');
      }

      item.value = loadedItem;
    } catch (e) {
      errorMessage.value = e.toString();
      Get.snackbar(
        'Error',
        'Failed to load item: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isLoading.value = false;
    }
  }

  // Open pdf in external viewer for document
  Future<void> openPDF() async {
    if (item.value == null) return;

    try {
      final result = await OpenFile.open(item.value!.outputPath);
      
      if (result.type != ResultType.done) {
        Get.snackbar(
          'Error',
          'Failed to open PDF: ${result.message}',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to open PDF: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  // date format for display
  String get formattedDate {
    if (item.value == null) return '';
    return DateFormat('MMM d, y • h:mm a').format(item.value!.createdAt);
  }

  //file size for display
  String get formattedFileSize {
    if (item.value?.fileSizeBytes == null) return 'Unknown';
    
    final bytes = item.value!.fileSizeBytes!;
    if (bytes < 1024) {
      return '$bytes B';
    } else if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    } else {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
  }

  // delete item and go back
  Future<void> deleteItem() async {
  if (item.value == null) return;

  try {
    final itemId = item.value!.id;
    await _repository.delete(itemId);
    
    // Navigate back first
    Get.back();
    
    // Show success message after navigation
    Get.snackbar(
      'Deleted',
      'Item removed from history',
      snackPosition: SnackPosition.BOTTOM,
    );
  } catch (e) {
    Get.snackbar(
      'Error',
      'Failed to delete: $e',
      snackPosition: SnackPosition.BOTTOM,
    );
  }
}

  // Show delete confirmation dialog
 void showDeleteConfirmation() {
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
          onPressed: () => Get.back(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () async {
            Get.back(); // Close dialog
            await deleteItem(); // Then delete and navigate
          },
          style: TextButton.styleFrom(
            foregroundColor: Colors.red,
          ),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
}
}