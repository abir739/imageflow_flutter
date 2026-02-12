import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../data/datasources/history_local_data_source.dart';
import '../../data/datasources/image_processing_data_source.dart';
import '../../data/repositories/history_repository_impl.dart';
import '../../data/repositories/image_processing_repository_impl.dart';
import '../../domain/repositories/history_repository.dart';
import '../../domain/repositories/image_processing_repository.dart';
import 'processing_controller.dart';

// Binding for the Processing feature
class ProcessingBinding extends Bindings {
  @override
  void dependencies() {
    // Data sources
    Get.lazyPut<ImageProcessingDataSource>(
      () => ImageProcessingDataSource(),
    );

    // History repository 
    if (!Get.isRegistered<HistoryRepository>()) {
      final box = Hive.box<Map<dynamic, dynamic>>(
        HistoryStorageKeys.boxName,
      );
      final historyDataSource = HistoryLocalDataSource(box);
      Get.lazyPut<HistoryRepository>(
        () => HistoryRepositoryImpl(historyDataSource),
      );
    }

    // Image processing repository
    Get.lazyPut<ImageProcessingRepository>(
      () => ImageProcessingRepositoryImpl(
        Get.find<ImageProcessingDataSource>(),
        Get.find<HistoryRepository>(),
      ),
    );

    // Controller appel direct de repository
    Get.lazyPut<ProcessingController>(
      () => ProcessingController(
        Get.find<ImageProcessingRepository>(),
      ),
    );
  }
}