import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'data/datasources/history_local_data_source.dart';
import 'presentation/routes/app_pages.dart';
import 'presentation/routes/app_routes.dart';

Future<void> main() async {
  // initialize bindings before use platform channels or plugins
  WidgetsFlutterBinding.ensureInitialized();

  // initialize Hive for local storage
  await Hive.initFlutter();
  await Hive.openBox<Map<dynamic, dynamic>>(HistoryStorageKeys.boxName);

  runApp(const ImageFlowApp());
}

// router
class ImageFlowApp extends StatelessWidget {
  const ImageFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'ImageFlow',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        scaffoldBackgroundColor: const Color(0xFF050816),
        useMaterial3: true,
      ),
      initialRoute: AppRoutes.home,
      getPages: AppPages.pages,
    );
  }
}

