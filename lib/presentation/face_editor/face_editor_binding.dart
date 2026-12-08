import 'package:get/get.dart';
import '../../domain/repositories/image_processing_repository.dart';
import '../common/photo_picker.dart';
import 'face_editor_controller.dart';

class FaceEditorBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<FaceEditorController>(
      () => FaceEditorController(
        Get.find<ImageProcessingRepository>(),
        Get.find<PhotoPicker>(),
      ),
    );
  }
}
