import 'dart:io';

import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/logger.dart';
import '../../domain/entities/pixel_rect.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/entities/processing_type.dart';
import '../../domain/entities/quad.dart';
import '../../domain/entities/scan_filter.dart';
import '../../domain/repositories/image_processing_repository.dart';
import '../common/leave_editor_sheet.dart';
import '../common/photo_picker.dart';
import '../routes/app_routes.dart';
import 'document_editor_args.dart';

enum EditorStep { corners, filter }

/// Lets the user adjust the detected page corners, pick a filter, and saves
/// the scan as a PDF.
class DocumentEditorController extends GetxController {
  DocumentEditorController(this._repository, this._picker);

  final ImageProcessingRepository _repository;
  final PhotoPicker _picker;

  late final DocumentEditorArgs args;
  late final Rx<Quad> quad;
  final step = EditorStep.corners.obs;
  final filter = ScanFilter.magicColor.obs;
  final previewPath = RxnString();

  /// Non-null while work runs; shown over the screen.
  final busyMessage = RxnString();

  /// Rendered previews for [_renderedQuad], by filter.
  final _renders = <ScanFilter, String>{};
  Quad? _renderedQuad;
  final _tempFiles = <String>{};
  bool _saved = false;

  int get imageWidth => args.detection.imageWidth;
  int get imageHeight => args.detection.imageHeight;

  /// A page smaller than this share of the photo is almost surely a mistake.
  static const minPageAreaRatio = 0.02;

  bool get cornersValid =>
      quad.value.isConvex &&
      quad.value.area >= minPageAreaRatio * imageWidth * imageHeight;

  String get hint {
    if (!quad.value.isConvex) return 'Corners are crossed: untangle them.';
    if (!cornersValid) return 'The page is too small: drag the corners out.';
    return args.detection.source.foundPage
        ? 'Page found. Drag the corners to adjust.'
        : 'Page edges not found. Drag the corners onto the page.';
  }

  @override
  void onInit() {
    super.onInit();
    args = Get.arguments as DocumentEditorArgs;
    quad = args.detection.quad.obs;
  }

  void moveCorner(int index, PixelPoint point) {
    quad.value = quad.value.withCorner(
      index,
      PixelPoint(
        point.x.clamp(0, imageWidth.toDouble()),
        point.y.clamp(0, imageHeight.toDouble()),
      ),
    );
  }

  void resetCorners() => quad.value = args.detection.quad;

  void useFullImage() =>
      quad.value = Quad.fromRect(PixelRect(0, 0, imageWidth, imageHeight));

  Future<void> goToFilters() async {
    if (!cornersValid || busyMessage.value != null) return;
    step.value = EditorStep.filter;
    await _showFilter(filter.value);
  }

  void backToCorners() => step.value = EditorStep.corners;

  Future<void> selectFilter(ScanFilter f) async {
    if (busyMessage.value != null || f == filter.value) return;
    filter.value = f;
    await _showFilter(f);
  }

  Future<void> _showFilter(ScanFilter f) async {
    if (_renderedQuad != quad.value) {
      _renders.clear();
      _renderedQuad = quad.value;
    }
    final cached = _renders[f];
    if (cached != null) {
      previewPath.value = cached;
      return;
    }

    busyMessage.value = 'Flattening the page...';
    try {
      final path = await _repository.renderScan(
        args.imagePath,
        quad.value,
        f,
        args.id,
      );
      _tempFiles.add(path);
      _renders[f] = path;
      previewPath.value = path;
    } catch (e, st) {
      logDebug('Render failed', error: e, stackTrace: st);
      Get.snackbar('Scan failed', 'Could not process the page. Try again.');
      step.value = EditorStep.corners;
    } finally {
      busyMessage.value = null;
    }
  }

  Future<void> save() async {
    final scanPath = _renders[filter.value];
    if (scanPath == null || busyMessage.value != null) return;

    busyMessage.value = 'Saving PDF...';
    try {
      final exported = await _repository.exportDocument(scanPath, args.id);
      final item = ProcessedItem(
        id: args.id,
        type: ProcessingType.document,
        createdAt: DateTime.now(),
        originalPath: args.imagePath,
        outputPath: exported.outputPath,
        thumbnailPath: exported.thumbnailPath,
        title: 'Document Scan',
        fileSizeBytes: await File(exported.outputPath).length(),
        extractedText: args.extractedText,
      );
      await _repository.saveProcessingResult(item);
      _saved = true;
      Get.offNamed(AppRoutes.result, arguments: {'itemId': item.id});
    } catch (e, st) {
      logDebug('Saving scan failed', error: e, stackTrace: st);
      Get.snackbar('Save failed', 'Could not create the PDF. Try again.');
    } finally {
      busyMessage.value = null;
    }
  }

  /// Back pressed on the corners step: nothing is saved yet, so ask what to
  /// do with the photo.
  Future<void> leave() async {
    if (busyMessage.value != null) return;
    final choice = await showLeaveEditorSheet(canSave: false);
    switch (choice) {
      case LeaveChoice.retake:
        await replacePhoto(ImageSource.camera);
      case LeaveChoice.choosePhoto:
        await replacePhoto(ImageSource.gallery);
      case LeaveChoice.discard:
        Get.back();
      case LeaveChoice.save || null:
        break;
    }
  }

  /// Starts over with a new photo; this one is dropped (see [onClose]).
  Future<void> replacePhoto(ImageSource source) async {
    if (busyMessage.value != null) return;
    try {
      await startOverWithNewPhoto(_picker, source);
    } catch (e, st) {
      logDebug('Picking a new photo failed', error: e, stackTrace: st);
      Get.snackbar('Error', 'Could not open the camera or gallery.');
    }
  }

  @override
  void onClose() {
    // Previews are temporary; the original copy only stays if it was saved.
    _repository.deleteFiles([..._tempFiles, if (!_saved) args.imagePath]);
    super.onClose();
  }
}
