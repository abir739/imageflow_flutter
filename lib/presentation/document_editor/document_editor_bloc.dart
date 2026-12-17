import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/logger.dart';
import '../../domain/entities/pixel_rect.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/entities/processing_type.dart';
import '../../domain/entities/quad.dart';
import '../../domain/entities/scan_filter.dart';
import '../../domain/repositories/image_processing_repository.dart';
import '../common/notice.dart';
import '../common/photo_picker.dart';
import 'document_editor_args.dart';
import 'scan_page.dart';

part 'document_editor_event.dart';
part 'document_editor_state.dart';

typedef _Emit = Emitter<DocumentEditorState>;

/// Builds a scan of one or more pages: for each page the user adjusts the
/// detected corners and picks a look, then everything is saved as one PDF.
class DocumentEditorBloc
    extends Bloc<DocumentEditorEvent, DocumentEditorState> {
  DocumentEditorBloc(this._repository, this._picker, this._args)
    : super(
        DocumentEditorState(
          pages: [
            ScanPage.detected(
              imagePath: _args.imagePath,
              detection: _args.detection,
              text: _args.extractedText,
              filter: ScanFilter.magicColor,
            ),
          ],
        ),
      ) {
    _originals.add(_args.imagePath);
    on<DocumentCornerMoved>(_onCornerMoved);
    on<DocumentCornersReset>(
      (event, emit) => _setQuad(state.page.detection.quad, emit),
    );
    on<DocumentFullImageUsed>(
      (event, emit) => _setQuad(
        Quad.fromRect(PixelRect(0, 0, state.imageWidth, state.imageHeight)),
        emit,
      ),
    );
    on<DocumentCornersAccepted>(_onCornersAccepted);
    on<DocumentCornersReopened>((event, emit) {
      if (!state.busy) emit(state.copyWith(step: EditorStep.corners));
    });
    on<DocumentStepBack>(_onStepBack);
    on<DocumentFilterSelected>(_onFilterSelected);
    on<DocumentPageSelected>(_onPageSelected);
    on<DocumentPageMoved>(_onPageMoved);
    on<DocumentPageRemoved>((event, emit) => _removePage(event.index, emit));
    on<DocumentPageAdded>(_onPageAdded);
    on<DocumentEditorSaved>(_onSaved);
    on<DocumentPhotoReplaced>(_onPhotoReplaced);
  }

  final ImageProcessingRepository _repository;
  final PhotoPicker _picker;
  final DocumentEditorArgs _args;

  final _tempFiles = <String>{};
  final _originals = <String>{};
  int _photosAdded = 0;
  bool _saved = false;

  // Corners

  void _onCornerMoved(DocumentCornerMoved event, _Emit emit) => _setQuad(
    state.quad.withCorner(
      event.index,
      PixelPoint(
        event.point.x.clamp(0, state.imageWidth.toDouble()),
        event.point.y.clamp(0, state.imageHeight.toDouble()),
      ),
    ),
    emit,
  );

  void _setQuad(Quad quad, _Emit emit) =>
      emit(state.withPage(state.page.copyWith(quad: quad)));

  Future<void> _onCornersAccepted(
    DocumentCornersAccepted event,
    _Emit emit,
  ) async {
    if (!state.cornersValid || state.busy) return;
    emit(
      state
          .withPage(state.page.copyWith(confirmed: true))
          .copyWith(step: EditorStep.filter),
    );
    await _showFilter(emit);
  }

  Future<void> _onStepBack(DocumentStepBack event, _Emit emit) async {
    if (state.busy || state.backLeaves) return;
    final page = state.page;
    if (page.confirmed) {
      if (!state.cornersValid) {
        _setQuad(page.renderedQuad ?? page.detection.quad, emit);
      }
      emit(state.copyWith(step: EditorStep.filter));
      await _showFilter(emit);
    } else {
      emit(state.copyWith(step: EditorStep.filter));
      await _removePage(state.current, emit);
    }
  }

  // Look

  Future<void> _onFilterSelected(
    DocumentFilterSelected event,
    _Emit emit,
  ) async {
    if (state.busy || event.filter == state.filter) return;
    emit(state.withPage(state.page.copyWith(filter: event.filter)));
    await _showFilter(emit);
  }

  // Pages

  Future<void> _onPageSelected(DocumentPageSelected event, _Emit emit) async {
    if (state.busy || event.index == state.current) return;
    emit(state.showing(event.index));
    await _showFilter(emit);
  }

  void _onPageMoved(DocumentPageMoved event, _Emit emit) {
    if (state.busy || event.from == event.to) return;
    final editing = state.page.imagePath;
    final pages = [...state.pages];
    pages.insert(event.to, pages.removeAt(event.from));
    emit(
      state.copyWith(
        pages: pages,
        current: pages.indexWhere((p) => p.imagePath == editing),
      ),
    );
  }

  Future<void> _removePage(int index, _Emit emit) async {
    if (state.busy || state.pages.length <= 1) return;
    final pages = [...state.pages];
    final removed = pages.removeAt(index);
    _tempFiles.removeAll(removed.renders.values);
    _originals.remove(removed.imagePath);
    _repository.deleteFiles([...removed.renders.values, removed.imagePath]);

    final c = state.current;
    emit(
      state.showing(
        index < c ? c - 1 : c.clamp(0, pages.length - 1),
        pages: pages,
      ),
    );
    if (state.step == EditorStep.filter) await _showFilter(emit);
  }

  /// Takes or picks another page photo, finds the page and opens its
  /// corners. New pages start with the current look.
  Future<void> _onPageAdded(DocumentPageAdded event, _Emit emit) async {
    if (state.busy) return;
    if (!state.canAddPage) {
      _report(
        emit,
        'Page limit',
        'A scan can have up to ${DocumentEditorState.maxPages} pages.',
      );
      return;
    }
    final String? photo;
    try {
      photo = await _picker.pick(event.source);
    } catch (e, st) {
      logDebug('Picking a page failed', error: e, stackTrace: st);
      _report(emit, 'Error', 'Could not open the camera or gallery.');
      return;
    }
    if (photo == null || emit.isDone) return;

    emit(state.copyWith(busyMessage: () => 'Finding the page...'));
    try {
      final analysis = await _repository.analyze(photo);
      final original = await _repository.persistOriginal(
        photo,
        '${_args.id}_${++_photosAdded}',
      );
      _originals.add(original);
      final detection = await _repository.detectDocument(
        original,
        analysis.textBoxes,
      );
      final pages = [
        ...state.pages,
        ScanPage.detected(
          imagePath: original,
          detection: detection,
          text: analysis.text,
          filter: state.filter,
        ),
      ];
      emit(
        state
            .showing(pages.length - 1, pages: pages)
            .copyWith(step: EditorStep.corners, busyMessage: () => null),
      );
    } catch (e, st) {
      logDebug('Adding a page failed', error: e, stackTrace: st);
      _report(emit, 'Page not added', 'This photo could not be read.');
    }
  }

  // Previews

  /// Shows the current page with its corners and look, rendered if needed.
  Future<void> _showFilter(_Emit emit) async {
    final shown = state.page;
    if (shown.scanPath case final cached?) {
      emit(state.copyWith(previewPath: () => cached));
      return;
    }

    emit(state.copyWith(busyMessage: () => 'Flattening the page...'));
    try {
      final path = await _render(shown, emit);
      emit(state.copyWith(previewPath: () => path, busyMessage: () => null));
    } catch (e, st) {
      logDebug('Render failed', error: e, stackTrace: st);
      emit(state.copyWith(step: EditorStep.corners));
      _report(emit, 'Scan failed', 'Could not process the page. Try again.');
    }
  }

  /// The page flattened with its corners and look, rendered if needed.
  Future<String> _render(ScanPage page, _Emit emit) async {
    if (page.scanPath case final cached?) return cached;

    final path = await _repository.renderScan(
      page.imagePath,
      page.quad,
      page.filter,
      _args.id,
    );
    _tempFiles.add(path); // older previews stay here until the editor closes
    emit(state.withPage(page.withRender(path)));
    return path;
  }

  // Leaving and saving

  Future<void> _onSaved(DocumentEditorSaved event, _Emit emit) async {
    if (state.busy || !state.canSave) return;
    final n = state.pages.length;
    try {
      final scans = <String>[];
      for (var i = 0; i < n; i++) {
        emit(
          state.copyWith(
            busyMessage: () =>
                n == 1 ? 'Saving PDF...' : 'Preparing page ${i + 1} of $n...',
          ),
        );
        scans.add(await _render(state.pages[i], emit));
      }
      emit(state.copyWith(busyMessage: () => 'Saving PDF...'));
      final exported = await _repository.exportDocument(scans, _args.id);
      final item = ProcessedItem(
        id: _args.id,
        type: ProcessingType.document,
        createdAt: DateTime.now(),
        originalPath: state.pages.first.imagePath,
        outputPath: exported.outputPath,
        thumbnailPath: exported.thumbnailPath,
        title: n == 1 ? 'Document Scan' : 'Scan · $n pages',
        fileSizeBytes: await File(exported.outputPath).length(),
        extractedText: state.combinedText,
      );
      await _repository.saveProcessingResult(item);
      _saved = true;
      emit(state.copyWith(busyMessage: () => null, savedItemId: item.id));
    } catch (e, st) {
      logDebug('Saving scan failed', error: e, stackTrace: st);
      _report(emit, 'Save failed', 'Could not create the PDF. Try again.');
    }
  }

  Future<void> _onPhotoReplaced(DocumentPhotoReplaced event, _Emit emit) async {
    if (state.busy) return;
    try {
      final path = await _picker.pick(event.source);
      if (path != null) emit(state.copyWith(newPhotoPath: path));
    } catch (e, st) {
      logDebug('Picking a new photo failed', error: e, stackTrace: st);
      _report(emit, 'Error', 'Could not open the camera or gallery.');
    }
  }

  /// Reports a problem and lets the user go on.
  void _report(_Emit emit, String title, String message) => emit(
    state.copyWith(busyMessage: () => null, notice: Notice(title, message)),
  );

  /// Previews are temporary; only the first page photo stays, and only if
  /// the scan was saved (history shows it as the original).
  @override
  Future<void> close() {
    final keep = _saved ? state.pages.first.imagePath : null;
    _repository.deleteFiles([
      ..._tempFiles,
      ..._originals.where((path) => path != keep),
    ]);
    return super.close();
  }
}
