import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/service_locator.dart';
import '../../domain/entities/processing_type.dart';
import '../../domain/repositories/history_repository.dart';
import '../../domain/repositories/image_processing_repository.dart';
import '../common/photo_picker.dart';
import '../document_editor/document_editor_args.dart';
import '../document_editor/document_editor_bloc.dart';
import '../document_editor/document_editor_page.dart';
import '../face_editor/face_editor_args.dart';
import '../face_editor/face_editor_bloc.dart';
import '../face_editor/face_editor_page.dart';
import '../history_detail/history_detail_cubit.dart';
import '../history_detail/history_detail_page.dart';
import '../home/home_cubit.dart';
import '../home/home_page.dart';
import '../processing/processing_cubit.dart';
import '../processing/processing_page.dart';
import '../result/result_cubit.dart';
import '../result/result_page.dart';
import 'app_routes.dart';

/// All screens. Each route creates the Cubit or Bloc of its screen, which
/// closes with it.
GoRouter createRouter() => GoRouter(
  routes: [
    GoRoute(
      path: AppRoutes.home,
      builder: (_, _) => BlocProvider(
        create: (_) =>
            HomeCubit(getIt<HistoryRepository>(), getIt<PhotoPicker>())
              ..start(),
        child: const HomePage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.processing,
      builder: (_, state) {
        final args = state.extra as Map<String, dynamic>?;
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
    GoRoute(
      path: AppRoutes.faceEditor,
      // The photo to edit only exists in memory: without it (a reload on the
      // web, a typed address) there is nothing to edit.
      redirect: (_, state) =>
          state.extra is FaceEditorArgs ? null : AppRoutes.home,
      builder: (_, state) => BlocProvider(
        create: (_) => FaceEditorBloc(
          getIt<ImageProcessingRepository>(),
          getIt<PhotoPicker>(),
          state.extra! as FaceEditorArgs,
        )..add(const FaceEditorStarted()),
        child: const FaceEditorPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.documentEditor,
      redirect: (_, state) =>
          state.extra is DocumentEditorArgs ? null : AppRoutes.home,
      builder: (_, state) => BlocProvider(
        create: (_) => DocumentEditorBloc(
          getIt<ImageProcessingRepository>(),
          getIt<PhotoPicker>(),
          state.extra! as DocumentEditorArgs,
        ),
        child: const DocumentEditorPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.result,
      builder: (_, state) => BlocProvider(
        create: (_) =>
            ResultCubit(getIt<HistoryRepository>())
              ..load(state.uri.queryParameters['itemId']),
        child: const ResultPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.historyDetail,
      builder: (_, state) => BlocProvider(
        create: (_) =>
            HistoryDetailCubit(getIt<HistoryRepository>())
              ..load(state.uri.queryParameters['itemId']),
        child: const HistoryDetailPage(),
      ),
    ),
  ],
);
