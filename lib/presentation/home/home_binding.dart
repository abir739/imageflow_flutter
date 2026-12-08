import 'package:get/get.dart';
import '../../domain/repositories/history_repository.dart';
import '../common/photo_picker.dart';
import 'home_controller.dart';

class HomeBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<HomeController>(
      () => HomeController(
        Get.find<HistoryRepository>(),
        Get.find<PhotoPicker>(),
      ),
    );
  }
}
