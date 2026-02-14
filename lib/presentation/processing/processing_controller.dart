import 'dart:io';
import 'package:get/get.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/entities/processing_status.dart';
import '../../domain/entities/processing_type.dart';
import '../../domain/repositories/image_processing_repository.dart';
import '../routes/app_routes.dart';

// Orchestrates the image processing pipeline and updates UI with progress
class ProcessingController extends GetxController {
  ProcessingController(this._repository);

  final ImageProcessingRepository _repository;

  // reactive state
  final Rx<ProcessingStatus> status = ProcessingStatus.idle.obs;
  final RxString imagePath = ''.obs;
  final RxString errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    // get image path from navigation arguments
    final args = Get.arguments as Map<String, dynamic>?;
    if (args != null && args.containsKey('imagePath')) {
      imagePath.value = args['imagePath'] as String;
      // start processing automatically
      processImage();
    } else {
      errorMessage.value = 'No image provided';
      status.value = ProcessingStatus.error;
    }
  }

  // Main processing method
  Future<void> processImage() async {
    try {
      // 1: Detect content type
      status.value = ProcessingStatus.detectingContentType;
      await Future.delayed(const Duration(milliseconds: 500));
      final type = await _repository.detectContentType(imagePath.value);

      ProcessedItem result;

      if (type == ProcessingType.face) {
        // Face flow
        status.value = ProcessingStatus.detectingFaces;
        await Future.delayed(const Duration(milliseconds: 500));

          // Force a fresh face detection
        final faces = await _repository.detectFaces(imagePath.value);
        print('DEBUG: Found ${faces.length} faces to process');
  
        if (faces.isEmpty) {
         throw Exception('No faces detected in image');
        }


        status.value = ProcessingStatus.croppingFaces; // Combined with filters in method
        await Future.delayed(const Duration(milliseconds: 500));

        status.value = ProcessingStatus.applyingFilters;
        await Future.delayed(const Duration(milliseconds: 500));
        final processedPath = await _repository.applyBwFilterToFaces(imagePath.value, faces);

        final thumbnailPath = await _repository.generateThumbnail(processedPath);

        result = ProcessedItem(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          type: ProcessingType.face,
          createdAt: DateTime.now(),
          originalPath: imagePath.value,
          outputPath: processedPath,
          thumbnailPath: thumbnailPath,
          title: 'Face Processed',
          fileSizeBytes: await File(processedPath).length(),
        );
      } else {
        // Document flow (or unknown ,treat as document, for now)
        status.value = ProcessingStatus.detectingDocumentEdges;
        await Future.delayed(const Duration(milliseconds: 500));
        final boundaries = await _repository.detectDocumentBoundaries(imagePath.value);

        String croppedPath = imagePath.value;
        if (boundaries != null) {
          croppedPath = await _repository.cropImage(imagePath.value, boundaries);
        }

        status.value = ProcessingStatus.applyingPerspectiveCorrection;
        await Future.delayed(const Duration(milliseconds: 500));
        String correctedPath = croppedPath;

        status.value = ProcessingStatus.enhancingContrast;
        await Future.delayed(const Duration(milliseconds: 500));
        final enhancedPath = await _repository.enhanceContrast(correctedPath);

        status.value = ProcessingStatus.generatingPdf;
        await Future.delayed(const Duration(milliseconds: 500));
        final pdfPath = await _repository.generatePdf(enhancedPath);

        final thumbnailPath = await _repository.generateThumbnail(enhancedPath);

status.value = ProcessingStatus.extractingText;
await Future.delayed(const Duration(milliseconds: 300));
final extractedText = await _repository.extractText(enhancedPath);

        result = ProcessedItem(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          type: ProcessingType.document,
          createdAt: DateTime.now(),
          originalPath: imagePath.value,
          outputPath: pdfPath,
          thumbnailPath: thumbnailPath,
          title: 'Document Scan',
          fileSizeBytes: await File(pdfPath).length(),
            extractedText: extractedText, 
        );
      }

      // 3: Save to history
      status.value = ProcessingStatus.savingResult;
      await _repository.saveProcessingResult(result);

      // 4: Complete
      status.value = ProcessingStatus.completed;
      await Future.delayed(const Duration(milliseconds: 500));

      // 5: Navigate to result screen
      _navigateToResult(result);
    } catch (e) {
      errorMessage.value = e.toString();
      status.value = ProcessingStatus.error;
      Get.snackbar(
        'Processing Failed',
        errorMessage.value,
        snackPosition: SnackPosition.BOTTOM,
      );
      await Future.delayed(const Duration(seconds: 2));
      Get.back();
    }
  }

  // Navigate to result screen with processed item
  void _navigateToResult(ProcessedItem item) {
    Get.offNamed(
      AppRoutes.result,
      arguments: {'itemId': item.id},
    );
  }
}