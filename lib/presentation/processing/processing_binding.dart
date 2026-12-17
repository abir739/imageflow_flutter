import 'package:get/get.dart';
import '../../core/service_locator.dart';
import '../../domain/repositories/image_processing_repository.dart';
import 'processing_controller.dart';

class ProcessingBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ProcessingController>(
      () => ProcessingController(getIt<ImageProcessingRepository>()),
    );
  }
}
