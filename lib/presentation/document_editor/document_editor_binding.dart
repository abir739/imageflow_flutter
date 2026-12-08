import 'package:get/get.dart';
import '../../domain/repositories/image_processing_repository.dart';
import 'document_editor_controller.dart';

class DocumentEditorBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<DocumentEditorController>(
      () => DocumentEditorController(Get.find<ImageProcessingRepository>()),
    );
  }
}
