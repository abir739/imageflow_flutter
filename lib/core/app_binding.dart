import 'dart:async';

import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/datasources/history_local_data_source.dart';
import '../data/datasources/ml_kit_data_source.dart';
import '../data/repositories/history_repository_impl.dart';
import '../data/repositories/image_processing_repository_impl.dart';
import '../domain/repositories/history_repository.dart';
import '../domain/repositories/image_processing_repository.dart';
import '../presentation/common/photo_picker.dart';

/// App-wide services, registered once at startup. Route bindings only
/// register their controller.
class AppBinding extends Bindings {
  @override
  void dependencies() {
    final box = Hive.box<Map<dynamic, dynamic>>(HistoryStorageKeys.boxName);
    Get.put<HistoryRepository>(
      HistoryRepositoryImpl(HistoryLocalDataSource(box)),
      permanent: true,
    );
    // Permanent so the ML Kit detectors are created once and reused.
    Get.put<MlKitDataSource>(MlKitDataSource(), permanent: true);
    Get.put<ImageProcessingRepository>(
      ImageProcessingRepositoryImpl(
        Get.find<MlKitDataSource>(),
        Get.find<HistoryRepository>(),
      ),
      permanent: true,
    );
    Get.put<PhotoPicker>(PhotoPicker(), permanent: true);

    // Not awaited: startup must not wait for disk cleanup.
    unawaited(Get.find<ImageProcessingRepository>().cleanUpStorage());
  }
}
