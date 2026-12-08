import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/logger.dart';
import '../../domain/entities/image_analysis.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/entities/processing_status.dart';
import '../../domain/entities/processing_type.dart';
import '../../domain/errors/processing_exception.dart';
import '../../domain/repositories/image_processing_repository.dart';
import '../document_editor/document_editor_args.dart';
import '../routes/app_routes.dart';

/// Runs the processing pipeline and exposes its progress to the UI.
class ProcessingController extends GetxController {
  ProcessingController(this._repository);

  final ImageProcessingRepository _repository;

  final Rx<ProcessingStatus> status = ProcessingStatus.idle.obs;
  final RxString imagePath = ''.obs;
  final RxString errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    final args = Get.arguments as Map<String, dynamic>?;
    if (args != null && args.containsKey('imagePath')) {
      imagePath.value = args['imagePath'] as String;
      processImage();
    } else {
      errorMessage.value = 'No image provided';
      status.value = ProcessingStatus.error;
    }
  }

  // Debug timing of each pipeline step, logged when the next step starts.
  final _stepClock = Stopwatch();
  final _totalClock = Stopwatch();

  void _step(ProcessingStatus next) {
    if (_stepClock.isRunning) {
      logDebug('${status.value.name}: ${_stepClock.elapsedMilliseconds} ms');
    }
    if (next == ProcessingStatus.completed) {
      logDebug('total: ${_totalClock.elapsedMilliseconds} ms');
    }
    _stepClock
      ..reset()
      ..start();
    status.value = next;
  }

  Future<void> processImage() async {
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    _totalClock
      ..reset()
      ..start();
    try {
      _step(ProcessingStatus.analyzingImage);
      final analysis = await _repository.analyze(imagePath.value);

      switch (analysis.type) {
        case ProcessingType.face:
          final result = await _processFaces(analysis, id);
          _step(ProcessingStatus.savingResult);
          await _repository.saveProcessingResult(result);
          _step(ProcessingStatus.completed);
          Get.offNamed(AppRoutes.result, arguments: {'itemId': result.id});
        case ProcessingType.document:
          final args = await _detectDocument(analysis, id);
          _step(ProcessingStatus.completed);
          Get.offNamed(AppRoutes.documentEditor, arguments: args);
        case ProcessingType.unknown:
          throw const ProcessingException.nothingDetected();
      }
    } catch (e, stackTrace) {
      logDebug('Processing failed', error: e, stackTrace: stackTrace);
      errorMessage.value = e is ProcessingException
          ? e.userMessage
          : 'Something went wrong. Please try again.';
      status.value = ProcessingStatus.error;

      Get.snackbar(
        'Processing Failed',
        errorMessage.value,
        snackPosition: SnackPosition.TOP,
        backgroundColor: const Color(0xFFEC4899),
        colorText: Colors.white,
        duration: const Duration(seconds: 4),
        margin: const EdgeInsets.all(16),
      );
    }
  }

  Future<ProcessedItem> _processFaces(ImageAnalysis analysis, String id) async {
    _step(ProcessingStatus.applyingFaceFilter);
    final original = await _repository.persistOriginal(imagePath.value, id);
    final processed = await _repository.applyBwFilterToFaces(
      original,
      analysis.faces,
      id,
    );

    return ProcessedItem(
      id: id,
      type: ProcessingType.face,
      createdAt: DateTime.now(),
      originalPath: original,
      outputPath: processed.outputPath,
      thumbnailPath: processed.thumbnailPath,
      title: analysis.faces.length == 1
          ? 'Face Processed'
          : '${analysis.faces.length} Faces Processed',
      fileSizeBytes: await File(processed.outputPath).length(),
    );
  }

  /// Finds the page corners; the user checks them in the document editor,
  /// which finishes the scan.
  Future<DocumentEditorArgs> _detectDocument(
    ImageAnalysis analysis,
    String id,
  ) async {
    _step(ProcessingStatus.detectingDocument);
    final original = await _repository.persistOriginal(imagePath.value, id);
    final detection = await _repository.detectDocument(
      original,
      analysis.textBoxes,
    );
    return DocumentEditorArgs(
      id: id,
      imagePath: original,
      detection: detection,
      extractedText: analysis.text,
    );
  }

  void goBack() => Get.back();
}
