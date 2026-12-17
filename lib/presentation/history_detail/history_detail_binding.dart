import 'package:get/get.dart';
import '../../core/service_locator.dart';
import '../../domain/repositories/history_repository.dart';
import 'history_detail_controller.dart';

class HistoryDetailBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<HistoryDetailController>(
      () => HistoryDetailController(getIt<HistoryRepository>()),
    );
  }
}
