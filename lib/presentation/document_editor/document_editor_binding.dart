import 'package:get/get.dart';
import '../../core/service_locator.dart';
import '../../domain/repositories/image_processing_repository.dart';
import '../common/photo_picker.dart';
import 'document_editor_controller.dart';

class DocumentEditorBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<DocumentEditorController>(
      () => DocumentEditorController(
        getIt<ImageProcessingRepository>(),
        getIt<PhotoPicker>(),
      ),
    );
  }
}
