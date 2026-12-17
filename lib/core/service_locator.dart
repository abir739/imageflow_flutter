import 'package:get_it/get_it.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/datasources/history_local_data_source.dart';
import '../data/datasources/ml_kit_data_source.dart';
import '../data/repositories/history_repository_impl.dart';
import '../data/repositories/image_processing_repository_impl.dart';
import '../domain/repositories/history_repository.dart';
import '../domain/repositories/image_processing_repository.dart';
import '../presentation/common/photo_picker.dart';

/// App-wide services. Screen state does not belong here: each route creates
/// its own.
final getIt = GetIt.instance;

/// Registers the real services. Tests register fakes instead.
void configureDependencies() {
  getIt
    ..registerLazySingleton<HistoryRepository>(
      () => HistoryRepositoryImpl(
        HistoryLocalDataSource(
          Hive.box<Map<dynamic, dynamic>>(HistoryStorageKeys.boxName),
        ),
      ),
    )
    // A singleton, so the ML Kit detectors are created once and reused.
    ..registerLazySingleton<MlKitDataSource>(MlKitDataSource.new)
    ..registerLazySingleton<ImageProcessingRepository>(
      () => ImageProcessingRepositoryImpl(
        getIt<MlKitDataSource>(),
        getIt<HistoryRepository>(),
      ),
    )
    ..registerLazySingleton<PhotoPicker>(PhotoPicker.new);
}
