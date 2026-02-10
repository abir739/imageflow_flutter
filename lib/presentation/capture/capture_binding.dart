import 'package:get/get.dart';

import 'capture_controller.dart';

/// Binding for the Capture feature.
class CaptureBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<CaptureController>(() => CaptureController());
  }
}

