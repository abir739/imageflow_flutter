import 'package:get/get.dart';

import 'processing_controller.dart';

/// Binding for the Processing feature.
class ProcessingBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ProcessingController>(() => ProcessingController());
  }
}

