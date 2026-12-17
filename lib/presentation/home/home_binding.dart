import 'package:get/get.dart';
import '../../core/service_locator.dart';
import '../../domain/repositories/history_repository.dart';
import '../common/photo_picker.dart';
import 'home_controller.dart';

class HomeBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<HomeController>(
      () => HomeController(getIt<HistoryRepository>(), getIt<PhotoPicker>()),
    );
  }
}
