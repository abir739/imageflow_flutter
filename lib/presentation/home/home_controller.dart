import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/logger.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/entities/processing_type.dart';
import '../../domain/repositories/history_repository.dart';
import '../common/photo_picker.dart';
import '../routes/app_routes.dart';

/// Starts a capture (smart, or straight to one tool) and shows the history.
class HomeController extends GetxController {
  HomeController(this._repository, this._picker);

  final HistoryRepository _repository;
  final PhotoPicker _picker;

  final items = <ProcessedItem>[].obs;

  /// History filter; null shows everything.
  final filter = Rxn<ProcessingType>();

  StreamSubscription<void>? _changes;

  List<ProcessedItem> get visibleItems {
    final type = filter.value;
    return type == null ? items : items.where((i) => i.type == type).toList();
  }

  int countOf(ProcessingType type) => items.where((i) => i.type == type).length;

  @override
  void onInit() {
    super.onInit();
    // Any screen that saves or deletes refreshes the list.
    _changes = _repository.watch().listen((_) => loadHistory());
    loadHistory();
  }

  @override
  void onClose() {
    _changes?.cancel();
    super.onClose();
  }

  Future<void> loadHistory() async {
    try {
      items.value = await _repository.getAll();
    } catch (e, st) {
      logDebug('Loading history failed', error: e, stackTrace: st);
      Get.snackbar('Error', 'Could not load your history.');
    }
  }

  void setFilter(ProcessingType? type) => filter.value = type;

  /// Picks a photo and processes it. [mode] opens that tool directly;
  /// without it the analysis decides.
  Future<void> capture(ImageSource source, {ProcessingType? mode}) async {
    final String? path;
    try {
      path = await _picker.pick(source);
    } catch (e, st) {
      logDebug('Picking a photo failed', error: e, stackTrace: st);
      Get.snackbar('Error', 'Could not open the camera or gallery.');
      return;
    }
    if (path == null) return;
    Get.toNamed(
      AppRoutes.processing,
      arguments: processingArgs(path, mode: mode),
    );
  }

  void openItem(String itemId) =>
      Get.toNamed(AppRoutes.historyDetail, arguments: {'itemId': itemId});

  Future<void> deleteItem(String id) async {
    try {
      await _repository.delete(id);
    } catch (e, st) {
      logDebug('Deleting failed', error: e, stackTrace: st);
      Get.snackbar('Error', 'Could not delete this item.');
    }
  }

  void confirmDelete(ProcessedItem item) {
    Get.dialog(
      AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: const Text(
          'Delete this item?',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          '"${item.title ?? 'Untitled'}" and its files will be removed '
          'from your phone.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(onPressed: Get.back, child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Get.back();
              deleteItem(item.id);
            },
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
