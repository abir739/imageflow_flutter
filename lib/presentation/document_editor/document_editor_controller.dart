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
import 'scan_page.dart';

enum EditorStep { corners, filter }

/// Builds a scan of one or more pages: for each page the user adjusts the
/// detected corners and picks a look, then everything is saved as one PDF.
class DocumentEditorController extends GetxController {
  DocumentEditorController(this._repository, this._picker);

  final ImageProcessingRepository _repository;
  final PhotoPicker _picker;

  late final DocumentEditorArgs args;

  /// Pages in PDF order.
  final pages = <ScanPage>[].obs;

  /// Index of the page being edited.
  final current = 0.obs;

  /// Corners of the current page (kept in sync with [ScanPage.quad]).
  late final Rx<Quad> quad;
  final step = EditorStep.corners.obs;
  final filter = ScanFilter.magicColor.obs;
  final previewPath = RxnString();

  /// Non-null while work runs; shown over the screen.
  final busyMessage = RxnString();

  final _tempFiles = <String>{};
  final _originals = <String>{};
  int _photosAdded = 0;
  bool _saved = false;

  /// Keeps PDFs and memory use reasonable.
  static const maxPages = 20;

  /// A page smaller than this share of the photo is almost surely a mistake.
  static const minPageAreaRatio = 0.02;

  ScanPage get page => pages[current.value];
  int get imageWidth => page.detection.imageWidth;
  int get imageHeight => page.detection.imageHeight;
  bool get canAddPage => pages.length < maxPages;
  bool get _busy => busyMessage.value != null;

  /// Every page has accepted corners, so the PDF can be built.
  bool get canSave => pages.every((p) => p.confirmed);

  bool get cornersValid =>
      quad.value.isConvex &&
      quad.value.area >= minPageAreaRatio * imageWidth * imageHeight;

  String get hint {
    if (!quad.value.isConvex) return 'Corners are crossed: untangle them.';
    if (!cornersValid) return 'The page is too small: drag the corners out.';
    return page.detection.source.foundPage
        ? 'Page found. Drag the corners to adjust.'
        : 'Page edges not found. Drag the corners onto the page.';
  }

  @override
  void onInit() {
    super.onInit();
    args = Get.arguments as DocumentEditorArgs;
    _originals.add(args.imagePath);
    pages.add(
      ScanPage(
        imagePath: args.imagePath,
        detection: args.detection,
        text: args.extractedText,
        filter: filter.value,
      ),
    );
    quad = page.quad.obs;
  }

  // Corners

  void moveCorner(int index, PixelPoint point) {
    _setQuad(
      quad.value.withCorner(
        index,
        PixelPoint(
          point.x.clamp(0, imageWidth.toDouble()),
          point.y.clamp(0, imageHeight.toDouble()),
        ),
      ),
    );
  }

  void resetCorners() => _setQuad(page.detection.quad);

  void useFullImage() =>
      _setQuad(Quad.fromRect(PixelRect(0, 0, imageWidth, imageHeight)));

  void _setQuad(Quad q) {
    quad.value = q;
    page.quad = q;
  }

  Future<void> goToFilters() async {
    if (!cornersValid || _busy) return;
    page.confirmed = true;
    step.value = EditorStep.filter;
    await _showFilter();
  }

  void editCorners() {
    if (!_busy) step.value = EditorStep.corners;
  }

  // Look

  Future<void> selectFilter(ScanFilter f) async {
    if (_busy || f == filter.value) return;
    filter.value = f;
    page.filter = f;
    await _showFilter();
  }

  // Pages

  Future<void> selectPage(int index) async {
    if (_busy || index == current.value) return;
    _select(index);
    await _showFilter();
  }

  /// Moves the page at [from] so that it ends up at index [to].
  void movePage(int from, int to) {
    if (_busy || from == to) return;
    final editing = page;
    pages.insert(to, pages.removeAt(from));
    current.value = pages.indexOf(editing);
  }

  Future<void> removePage(int index) async {
    if (_busy || pages.length <= 1) return;
    final removed = pages.removeAt(index);
    _tempFiles.removeAll(removed.renders.values);
    _originals.remove(removed.imagePath);
    _repository.deleteFiles([...removed.renders.values, removed.imagePath]);

    final c = current.value;
    _select(index < c ? c - 1 : c.clamp(0, pages.length - 1));
    if (step.value == EditorStep.filter) await _showFilter();
  }

  /// Takes or picks another page photo, finds the page and opens its
  /// corners. New pages start with the current look.
  Future<void> addPage(ImageSource source) async {
    if (_busy) return;
    if (!canAddPage) {
      Get.snackbar('Page limit', 'A scan can have up to $maxPages pages.');
      return;
    }
    final String? photo;
    try {
      photo = await _picker.pick(source);
    } catch (e, st) {
      logDebug('Picking a page failed', error: e, stackTrace: st);
      Get.snackbar('Error', 'Could not open the camera or gallery.');
      return;
    }
    if (photo == null) return;

    busyMessage.value = 'Finding the page...';
    try {
      final analysis = await _repository.analyze(photo);
      final original = await _repository.persistOriginal(
        photo,
        '${args.id}_${++_photosAdded}',
      );
      _originals.add(original);
      final detection = await _repository.detectDocument(
        original,
        analysis.textBoxes,
      );
      pages.add(
        ScanPage(
          imagePath: original,
          detection: detection,
          text: analysis.text,
          filter: filter.value,
        ),
      );
      _select(pages.length - 1);
      step.value = EditorStep.corners;
    } catch (e, st) {
      logDebug('Adding a page failed', error: e, stackTrace: st);
      Get.snackbar('Page not added', 'This photo could not be read.');
    } finally {
      busyMessage.value = null;
    }
  }

  void _select(int index) {
    current.value = index;
    quad.value = page.quad;
    filter.value = page.filter;
    previewPath.value = page.scanPath;
  }

  // Previews

  Future<void> _showFilter() async {
    final shown = page;
    final cached = shown.scanPath;
    if (cached != null) {
      previewPath.value = cached;
      return;
    }

    busyMessage.value = 'Flattening the page...';
    try {
      final path = await _render(shown);
      if (identical(shown, page)) previewPath.value = path;
    } catch (e, st) {
      logDebug('Render failed', error: e, stackTrace: st);
      Get.snackbar('Scan failed', 'Could not process the page. Try again.');
      step.value = EditorStep.corners;
    } finally {
      busyMessage.value = null;
    }
  }

  /// The page flattened with its corners and look, rendered if needed.
  Future<String> _render(ScanPage p) async {
    if (p.renderedQuad != p.quad) {
      p.renders.clear(); // stale; the files stay in _tempFiles
      p.renderedQuad = p.quad;
    }
    final cached = p.renders[p.filter];
    if (cached != null) return cached;

    final path = await _repository.renderScan(
      p.imagePath,
      p.quad,
      p.filter,
      args.id,
    );
    _tempFiles.add(path);
    p.renders[p.filter] = path;
    pages.refresh(); // thumbnails show the new look
    return path;
  }

  // Leaving and saving

  /// Back: from the corners of a page already accepted, return to the look;
  /// from the corners of a page just added, cancel adding it; otherwise ask
  /// what to do with the unsaved scan.
  Future<void> back() async {
    if (_busy) return;
    if (step.value == EditorStep.corners) {
      if (page.confirmed) {
        if (!cornersValid) _setQuad(page.renderedQuad ?? page.detection.quad);
        step.value = EditorStep.filter;
        await _showFilter();
        return;
      }
      if (pages.length > 1) {
        step.value = EditorStep.filter;
        await removePage(current.value);
        return;
      }
    }
    await leave();
  }

  /// Nothing is saved yet: ask what to do with the scan.
  Future<void> leave() async {
    if (_busy) return;
    final n = pages.length;
    final choice = await showLeaveEditorSheet(
      Get.context!,
      canSave: canSave,
      message: n == 1
          ? "This scan hasn't been saved yet."
          : "These $n pages haven't been saved yet.",
    );
    switch (choice) {
      case LeaveChoice.save:
        await save();
      case LeaveChoice.retake:
        await replacePhoto(ImageSource.camera);
      case LeaveChoice.choosePhoto:
        await replacePhoto(ImageSource.gallery);
      case LeaveChoice.discard:
        Get.back();
      case null:
        break;
    }
  }

  /// Starts over with a new photo; this scan is dropped (see [onClose]).
  Future<void> replacePhoto(ImageSource source) async {
    if (_busy) return;
    try {
      await startOverWithNewPhoto(
        _picker,
        source,
        mode: ProcessingType.document,
      );
    } catch (e, st) {
      logDebug('Picking a new photo failed', error: e, stackTrace: st);
      Get.snackbar('Error', 'Could not open the camera or gallery.');
    }
  }

  Future<void> save() async {
    if (_busy || !canSave) return;
    final n = pages.length;
    try {
      final scans = <String>[];
      for (var i = 0; i < n; i++) {
        busyMessage.value = n == 1
            ? 'Saving PDF...'
            : 'Preparing page ${i + 1} of $n...';
        scans.add(await _render(pages[i]));
      }
      busyMessage.value = 'Saving PDF...';
      final exported = await _repository.exportDocument(scans, args.id);
      final item = ProcessedItem(
        id: args.id,
        type: ProcessingType.document,
        createdAt: DateTime.now(),
        originalPath: pages.first.imagePath,
        outputPath: exported.outputPath,
        thumbnailPath: exported.thumbnailPath,
        title: n == 1 ? 'Document Scan' : 'Scan · $n pages',
        fileSizeBytes: await File(exported.outputPath).length(),
        extractedText: combinedText,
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

  /// Text of all pages in order, marked by page when there are several.
  String get combinedText {
    if (pages.length == 1) return pages.first.text;
    return [
      for (var i = 0; i < pages.length; i++)
        if (pages[i].text.trim().isNotEmpty)
          '--- Page ${i + 1} ---\n${pages[i].text.trim()}',
    ].join('\n\n');
  }

  @override
  void onClose() {
    // Previews are temporary; only the first page photo stays, and only if
    // the scan was saved (history shows it as the original).
    final keep = _saved ? pages.first.imagePath : null;
    _repository.deleteFiles([
      ..._tempFiles,
      ..._originals.where((path) => path != keep),
    ]);
    super.onClose();
  }
}
