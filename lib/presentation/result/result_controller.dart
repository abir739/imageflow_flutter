import 'package:get/get.dart';
import 'package:open_file/open_file.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/repositories/history_repository.dart';

// Displays the processed result with before/after comparison
class ResultController extends GetxController {
  ResultController(this._repository);

  final HistoryRepository _repository;

  // Reactive state
  final Rxn<ProcessedItem> item = Rxn<ProcessedItem>();
  final RxBool isLoading = true.obs;
  final RxString errorMessage = ''.obs;

  // For before/after comparison
  final RxBool showBefore = true.obs;

  @override
  void onInit() {
    super.onInit();
    _loadItem();
  }

  // Load processed item from history
  Future<void> _loadItem() async {
    try {
      isLoading.value = true;

      // Get item ID from navigation arguments
      final args = Get.arguments as Map<String, dynamic>?;
      if (args == null || !args.containsKey('itemId')) {
        throw Exception('No item ID provided');
      }

      final itemId = args['itemId'] as String;

      // Load from repository
      final loadedItem = await _repository.getById(itemId);

      if (loadedItem == null) {
        throw Exception('Item not found');
      }

      item.value = loadedItem;
    } catch (e) {
      errorMessage.value = e.toString();
      Get.snackbar(
        'Error',
        'Failed to load result: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isLoading.value = false;
    }
  }

  // Toggle between before and after view
  void toggleView() {
    showBefore.value = !showBefore.value;
  }

  // Open PDF in external viewer for document type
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

  /// Back to the home screen that is already open. Rebuilding it with
  /// offAllNamed would dispose its controller while the new page still uses
  /// it, and the history list would stop following changes.
  void done() => Get.until((route) => route.isFirst);
}
