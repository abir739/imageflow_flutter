import 'package:get/get.dart';
import '../../core/service_locator.dart';
import '../../domain/repositories/history_repository.dart';
import 'result_controller.dart';

class ResultBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ResultController>(
      () => ResultController(getIt<HistoryRepository>()),
    );
  }
}
