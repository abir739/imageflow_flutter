import 'package:get/get.dart';

import '../common/photo_picker.dart';
import 'capture_controller.dart';

/// Binding for the Capture feature.
class CaptureBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<CaptureController>(
      () => CaptureController(Get.find<PhotoPicker>()),
    );
  }
}
