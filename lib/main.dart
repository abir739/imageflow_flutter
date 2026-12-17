import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'core/service_locator.dart';
import 'data/datasources/history_local_data_source.dart';
import 'domain/repositories/image_processing_repository.dart';
import 'presentation/routes/app_router.dart';

Future<void> main() async {
  // initialize bindings before use platform channels or plugins
  WidgetsFlutterBinding.ensureInitialized();

  // initialize Hive for local storage
  await Hive.initFlutter();
  await Hive.openBox<Map<dynamic, dynamic>>(HistoryStorageKeys.boxName);

  configureDependencies();
  runApp(const ImageFlowApp());

  // Not awaited: startup must not wait for disk cleanup.
  unawaited(getIt<ImageProcessingRepository>().cleanUpStorage());
}

class ImageFlowApp extends StatefulWidget {
  const ImageFlowApp({super.key});

  @override
  State<ImageFlowApp> createState() => _ImageFlowAppState();
}

class _ImageFlowAppState extends State<ImageFlowApp> {
  final _router = createRouter();

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'ImageFlow',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        scaffoldBackgroundColor: const Color(0xFF050816),
        useMaterial3: true,
      ),
      routerConfig: _router,
    );
  }
}
