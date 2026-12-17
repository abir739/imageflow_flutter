import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get/get.dart';
import '../../core/service_locator.dart';
import '../../domain/entities/processing_type.dart';
import '../../domain/repositories/history_repository.dart';
import '../../domain/repositories/image_processing_repository.dart';
import '../document_editor/document_editor_args.dart';
import '../document_editor/document_editor_bloc.dart';
import '../document_editor/document_editor_page.dart';
import '../face_editor/face_editor_args.dart';
import '../face_editor/face_editor_bloc.dart';
import '../face_editor/face_editor_page.dart';
import '../history_detail/history_detail_cubit.dart';
import '../history_detail/history_detail_page.dart';
import '../common/photo_picker.dart';
import '../home/home_cubit.dart';
import '../home/home_page.dart';
import '../processing/processing_cubit.dart';
import '../processing/processing_page.dart';
import '../result/result_cubit.dart';
import '../result/result_page.dart';
import 'app_routes.dart';

/// History item id from the route arguments, or null if missing.
String? _itemId() =>
    (Get.arguments as Map<String, dynamic>?)?['itemId'] as String?;

class AppPages {
  static final List<GetPage<dynamic>> pages = <GetPage<dynamic>>[
    GetPage<HomePage>(
      name: AppRoutes.home,
      page: () => BlocProvider(
        create: (_) =>
            HomeCubit(getIt<HistoryRepository>(), getIt<PhotoPicker>())
              ..start(),
        child: const HomePage(),
      ),
    ),

    GetPage<ProcessingPage>(
      name: AppRoutes.processing,
      page: () {
        final args = Get.arguments as Map<String, dynamic>?;
        return BlocProvider(
          create: (_) => ProcessingCubit(getIt<ImageProcessingRepository>())
            ..process(
              args?['imagePath'] as String?,
              mode: args?['mode'] as ProcessingType?,
            ),
          child: const ProcessingPage(),
        );
      },
    ),

    GetPage<DocumentEditorPage>(
      name: AppRoutes.documentEditor,
      page: () {
        final args = Get.arguments as DocumentEditorArgs;
        return BlocProvider(
          create: (_) => DocumentEditorBloc(
            getIt<ImageProcessingRepository>(),
            getIt<PhotoPicker>(),
            args,
          ),
          child: const DocumentEditorPage(),
        );
      },
    ),

    GetPage<FaceEditorPage>(
      name: AppRoutes.faceEditor,
      page: () {
        final args = Get.arguments as FaceEditorArgs;
        return BlocProvider(
          create: (_) => FaceEditorBloc(
            getIt<ImageProcessingRepository>(),
            getIt<PhotoPicker>(),
            args,
          )..add(const FaceEditorStarted()),
          child: const FaceEditorPage(),
        );
      },
    ),

    GetPage<ResultPage>(
      name: AppRoutes.result,
      page: () {
        final itemId = _itemId();
        return BlocProvider(
          create: (_) => ResultCubit(getIt<HistoryRepository>())..load(itemId),
          child: const ResultPage(),
        );
      },
    ),

    GetPage<HistoryDetailPage>(
      name: AppRoutes.historyDetail,
      page: () {
        final itemId = _itemId();
        return BlocProvider(
          create: (_) =>
              HistoryDetailCubit(getIt<HistoryRepository>())..load(itemId),
          child: const HistoryDetailPage(),
        );
      },
    ),
  ];
}
