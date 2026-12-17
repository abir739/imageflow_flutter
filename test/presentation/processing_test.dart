import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:image_flow/domain/entities/document_detection.dart';
import 'package:image_flow/domain/entities/face_region.dart';
import 'package:image_flow/domain/entities/image_analysis.dart';
import 'package:image_flow/domain/entities/pixel_rect.dart';
import 'package:image_flow/domain/entities/processing_status.dart';
import 'package:image_flow/domain/entities/processing_type.dart';
import 'package:image_flow/domain/entities/quad.dart';
import 'package:image_flow/domain/repositories/image_processing_repository.dart';
import 'package:image_flow/presentation/document_editor/document_editor_args.dart';
import 'package:image_flow/presentation/processing/processing_cubit.dart';
import 'package:image_flow/presentation/processing/processing_page.dart';
import 'package:image_flow/presentation/routes/app_routes.dart';

/// A selfie: one big face, two words.
const selfie = ImageAnalysis(
  faces: [FaceRegion(bounds: PixelRect(10, 10, 90, 110))],
  textBoxes: [PixelRect(0, 150, 20, 160), PixelRect(30, 150, 50, 160)],
  text: 'hello there',
);

/// A page of text, no face.
const page = ImageAnalysis(faces: [], textBoxes: [], text: 'page text');

class FakeRepository implements ImageProcessingRepository {
  FakeRepository(this.analysis);

  final ImageAnalysis analysis;

  @override
  Future<ImageAnalysis> analyze(String path) async => analysis;

  @override
  Future<String> persistOriginal(String path, String id) async =>
      '/stored/$id.jpg';

  @override
  Future<DocumentDetection> detectDocument(
    String path,
    List<PixelRect> textBoxes,
  ) async => DocumentDetection(
    imageWidth: 100,
    imageHeight: 200,
    quad: Quad.fromRect(const PixelRect(0, 0, 100, 200)),
    source: DetectionSource.fullImage,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  tearDown(Get.reset);

  Future<void> process(
    WidgetTester tester,
    ImageAnalysis analysis, {
    ProcessingType? mode,
  }) async {
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/start',
        getPages: [
          GetPage(name: '/start', page: () => const SizedBox()),
          GetPage(
            name: AppRoutes.processing,
            page: () => BlocProvider(
              create: (_) =>
                  ProcessingCubit(FakeRepository(analysis))
                    ..process('/picked/photo.jpg', mode: mode),
              child: const ProcessingPage(),
            ),
          ),
          GetPage(
            name: AppRoutes.faceEditor,
            page: () => const Text('Face editor'),
          ),
          GetPage(
            name: AppRoutes.documentEditor,
            page: () => const Text('Document editor'),
          ),
        ],
      ),
    );
    Get.toNamed(AppRoutes.processing);
    await tester.pumpAndSettle();
  }

  testWidgets('without a mode the analysis decides', (tester) async {
    await process(tester, selfie);
    expect(Get.currentRoute, AppRoutes.faceEditor);
  });

  testWidgets('the document tool scans even a photo with a face', (
    tester,
  ) async {
    await process(tester, selfie, mode: ProcessingType.document);
    expect(Get.currentRoute, AppRoutes.documentEditor);
    final args = Get.arguments as DocumentEditorArgs;
    expect(args.extractedText, 'hello there');
  });

  testWidgets('the face tool explains when there is no face', (tester) async {
    await process(tester, page, mode: ProcessingType.face);
    final state = tester
        .element(find.byType(Scaffold))
        .read<ProcessingCubit>()
        .state;
    expect(state.status, ProcessingStatus.error);
    expect(state.errorMessage, startsWith('No faces found'));
    expect(find.text('Processing Failed'), findsWidgets);
    expect(find.text(state.errorMessage), findsWidgets);
    expect(Get.currentRoute, AppRoutes.processing);
    await tester.pump(const Duration(seconds: 5)); // let the snackbar go
    await tester.pumpAndSettle();
  });
}
