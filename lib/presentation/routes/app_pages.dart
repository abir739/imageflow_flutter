import 'package:get/get.dart';
import '../capture/capture_binding.dart';
import '../capture/capture_page.dart';
import '../document_editor/document_editor_binding.dart';
import '../document_editor/document_editor_page.dart';
import '../face_editor/face_editor_binding.dart';
import '../face_editor/face_editor_page.dart';
import '../history_detail/history_detail_binding.dart';
import '../history_detail/history_detail_page.dart';
import '../home/home_binding.dart';
import '../home/home_page.dart';
import '../processing/processing_binding.dart';
import '../processing/processing_page.dart';
import '../result/result_binding.dart';
import '../result/result_page.dart';
import 'app_routes.dart';

class AppPages {
  static final List<GetPage<dynamic>> pages = <GetPage<dynamic>>[
    GetPage<HomePage>(
      name: AppRoutes.home,
      page: HomePage.new,
      binding: HomeBinding(),
    ),

    GetPage<CapturePage>(
      name: AppRoutes.capture,
      page: CapturePage.new,
      binding: CaptureBinding(),
    ),

    GetPage<ProcessingPage>(
      name: AppRoutes.processing,
      page: ProcessingPage.new,
      binding: ProcessingBinding(),
    ),

    GetPage<DocumentEditorPage>(
      name: AppRoutes.documentEditor,
      page: DocumentEditorPage.new,
      binding: DocumentEditorBinding(),
    ),

    GetPage<FaceEditorPage>(
      name: AppRoutes.faceEditor,
      page: FaceEditorPage.new,
      binding: FaceEditorBinding(),
    ),

    GetPage<ResultPage>(
      name: AppRoutes.result,
      page: ResultPage.new,
      binding: ResultBinding(),
    ),

    GetPage<HistoryDetailPage>(
      name: AppRoutes.historyDetail,
      page: HistoryDetailPage.new,
      binding: HistoryDetailBinding(),
    ),
  ];
}
