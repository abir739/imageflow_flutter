import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../data/datasources/history_local_data_source.dart';
import '../../data/repositories/history_repository_impl.dart';
import '../../domain/repositories/history_repository.dart';
import '../../domain/usecases/watch_history_use_case.dart';
import 'home_controller.dart';

// Connects everything together (dependency injection)

class HomeBinding extends Bindings {
  @override
  void dependencies() {
    // Hive box for history metadata
    Get.lazyPut<Box<Map<dynamic, dynamic>>>(() {
      return Hive.box<Map<dynamic, dynamic>>(HistoryStorageKeys.boxName);
    });

    // Local data source
    Get.lazyPut<HistoryLocalDataSource>(
      () => HistoryLocalDataSource(Get.find<Box<Map<dynamic, dynamic>>>()),
    );

    // Repository abstraction
    Get.lazyPut<HistoryRepository>(
      () => HistoryRepositoryImpl(Get.find<HistoryLocalDataSource>()),
    );

    // Use case
    Get.lazyPut<WatchHistoryUseCase>(
      () => WatchHistoryUseCase(Get.find<HistoryRepository>()),
    );

    // Controller
    Get.lazyPut<HomeController>(
      () => HomeController(Get.find<WatchHistoryUseCase>()),
    );
  }
}

