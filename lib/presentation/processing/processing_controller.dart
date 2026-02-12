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

  // Reactive state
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

  // main processing method
  Future<void> processImage() async {
    try {
      // 1: Detect content type
      status.value = ProcessingStatus.detectingContentType;
      await Future.delayed(const Duration(milliseconds: 500));
      
      final type = await _repository.detectContentType(imagePath.value);

      // 2: Process based on detected type
      final ProcessedItem result;
      
      // processing as face
      if (type == ProcessingType.face) {
        status.value = ProcessingStatus.detectingFaces;
        await Future.delayed(const Duration(milliseconds: 500));
        result = await _repository.processFaceImage(imagePath.value);
      } else {

        // document or unknown → process as document
        // for unkown type i will do process as doc, just for now, if i  have more time, i will add state widget or different process
        status.value = ProcessingStatus.detectingDocumentEdges;
        await Future.delayed(const Duration(milliseconds: 500));
        result = await _repository.processDocumentImage(imagePath.value);
      }

      // 3: save to history
      status.value = ProcessingStatus.savingResult;
      await _repository.saveProcessingResult(result);

      // 4: Complete
      status.value = ProcessingStatus.completed;
      await Future.delayed(const Duration(milliseconds: 500));

      // 5: navigate to result screen
      _navigateToResult(result);
      
    } catch (e) {
      errorMessage.value = e.toString();
      status.value = ProcessingStatus.error;
      
      // Show error and go back
      Get.snackbar(
        'Processing Failed',
        errorMessage.value,
        snackPosition: SnackPosition.BOTTOM,
      );
      
      await Future.delayed(const Duration(seconds: 2));
      Get.back();
    }
  }

  // navigate to result screen with processed item
  void _navigateToResult(ProcessedItem item) {
    Get.offNamed(
      AppRoutes.result,
      arguments: {'itemId': item.id},
    );
  }
}