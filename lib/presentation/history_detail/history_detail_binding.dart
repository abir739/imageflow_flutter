import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../data/datasources/history_local_data_source.dart';
import '../../data/repositories/history_repository_impl.dart';
import '../../domain/repositories/history_repository.dart';
import 'history_detail_controller.dart';


class HistoryDetailBinding extends Bindings {
  @override
  void dependencies() {
    // History repository
    if (!Get.isRegistered<HistoryRepository>()) {
      final box = Hive.box<Map<dynamic, dynamic>>(
        HistoryStorageKeys.boxName,
      );
      final dataSource = HistoryLocalDataSource(box);
      Get.lazyPut<HistoryRepository>(
        () => HistoryRepositoryImpl(dataSource),
      );
    }

    // Controller
    Get.lazyPut<HistoryDetailController>(
      () => HistoryDetailController(Get.find<HistoryRepository>()),
    );
  }
}