import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../data/datasources/history_local_data_source.dart';
import '../../data/repositories/history_repository_impl.dart';
import '../../domain/repositories/history_repository.dart';
import 'home_controller.dart';

class HomeBinding extends Bindings {
  @override
  void dependencies() {
    // Hive box
    final box = Hive.box<Map<dynamic, dynamic>>(
      HistoryStorageKeys.boxName,
    );

    // Data source
    final dataSource = HistoryLocalDataSource(box);

    // Repository
    Get.lazyPut<HistoryRepository>(
      () => HistoryRepositoryImpl(dataSource),
    );

    // Controller
    Get.lazyPut<HomeController>(
      () => HomeController(Get.find<HistoryRepository>()),
    );
  }
}