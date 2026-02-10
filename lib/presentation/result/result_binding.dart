import 'package:get/get.dart';

import 'result_controller.dart';

/// Binding for the Result feature.
class ResultBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ResultController>(() => ResultController());
  }
}

