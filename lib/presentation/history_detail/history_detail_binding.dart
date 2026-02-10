import 'package:get/get.dart';

import 'history_detail_controller.dart';

/// Binding for the History Detail feature.
class HistoryDetailBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<HistoryDetailController>(() => HistoryDetailController());
  }
}

