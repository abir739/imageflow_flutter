import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/logger.dart';
import '../../domain/entities/face_effect.dart';
import '../../domain/entities/face_region.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/entities/processing_type.dart';
import '../../domain/entities/rendered_image.dart';
import '../../domain/repositories/image_processing_repository.dart';
import '../common/notice.dart';
import '../common/photo_picker.dart';
import 'face_editor_args.dart';

part 'face_editor_event.dart';
part 'face_editor_state.dart';

/// Lets the user pick which faces to protect and how, previews the result
/// live, and saves it. Every change can be undone, one step at a time or
/// all at once.
class FaceEditorBloc extends Bloc<FaceEditorEvent, FaceEditorState> {
  FaceEditorBloc(this._repository, this._picker, this._args)
    : super(FaceEditorState.opened(_args.faces)) {
    on<FaceEditorStarted>(_onStarted);
    on<FaceToggled>((event, emit) {
      final selected = {...state.selected};
      if (!selected.remove(event.index)) selected.add(event.index);
      return _change(FaceEdit(state.effect, selected), emit);
    });
    on<FaceEffectSelected>(
      (event, emit) => _change(FaceEdit(event.effect, state.selected), emit),
    );
    on<FaceEditsReset>((event, emit) => _change(state.initial, emit));
    on<FaceEditUndone>(_onUndone);
    on<FaceEditRedone>(_onRedone);
    on<FaceCompareChanged>(
      (event, emit) => emit(state.copyWith(showOriginal: event.holding)),
    );
    on<FaceEditorSaved>(_onSaved);
    on<FacePhotoReplaced>(_onPhotoReplaced);
  }

  final ImageProcessingRepository _repository;
  final PhotoPicker _picker;
  final FaceEditorArgs _args;

  /// Previews by choice, so going back to an earlier one is instant.
  final _renders = <FaceEdit, RenderedImage>{};
  final _tempFiles = <String>{};
  bool _renderRunning = false;
  bool _renderAgain = false;
  bool _saved = false;

  Future<void> _onStarted(
    FaceEditorStarted event,
    Emitter<FaceEditorState> emit,
  ) async {
    await _render(emit);
    try {
      final image = await _repository.renderFaces(
        _args.imagePath,
        const [],
        state.effect,
        '${_args.id}_original',
      );
      _tempFiles.add(image.path);
      emit(state.copyWith(original: image));
    } catch (e, st) {
      logDebug('Original render failed', error: e, stackTrace: st);
    }
  }

  /// Records [next] as a new step, unless nothing actually changes.
  Future<void> _change(FaceEdit next, Emitter<FaceEditorState> emit) async {
    if (state.saving || next == state.edit) return;
    emit(
      state.copyWith(
        edit: next,
        undo: [...state.undo, state.edit],
        redo: const [],
      ),
    );
    await _render(emit);
  }

  Future<void> _onUndone(
    FaceEditUndone event,
    Emitter<FaceEditorState> emit,
  ) async {
    if (state.saving || !state.canUndo) return;
    emit(
      state.copyWith(
        edit: state.undo.last,
        undo: state.undo.sublist(0, state.undo.length - 1),
        redo: [...state.redo, state.edit],
      ),
    );
    await _render(emit);
  }

  Future<void> _onRedone(
    FaceEditRedone event,
    Emitter<FaceEditorState> emit,
  ) async {
    if (state.saving || !state.canRedo) return;
    emit(
      state.copyWith(
        edit: state.redo.last,
        undo: [...state.undo, state.edit],
        redo: state.redo.sublist(0, state.redo.length - 1),
      ),
    );
    await _render(emit);
  }

  /// Renders the current choices. Events that arrive during a render are not
  /// lost: one more render runs afterwards with the latest state.
  Future<void> _render(Emitter<FaceEditorState> emit) async {
    if (_renderRunning) {
      _renderAgain = true;
      return;
    }
    _renderRunning = true;
    emit(state.copyWith(rendering: true));
    try {
      do {
        _renderAgain = false;
        final edit = state.edit;
        var image = _renders[edit];
        if (image == null) {
          image = await _repository.renderFaces(
            _args.imagePath,
            [
              for (var i = 0; i < _args.faces.length; i++)
                if (edit.selected.contains(i)) _args.faces[i],
            ],
            edit.effect,
            _args.id,
          );
          _renders[edit] = image;
          _tempFiles.add(image.path);
        }
        if (edit == state.edit) emit(state.copyWith(preview: image));
      } while (_renderAgain && !emit.isDone);
    } catch (e, st) {
      logDebug('Face render failed', error: e, stackTrace: st);
      emit(
        state.copyWith(
          notice: Notice(
            'Preview failed',
            'Could not process the faces. Try again.',
          ),
        ),
      );
    } finally {
      _renderRunning = false;
      emit(state.copyWith(rendering: false));
    }
  }

  Future<void> _onSaved(
    FaceEditorSaved event,
    Emitter<FaceEditorState> emit,
  ) async {
    final image = state.preview;
    if (!state.canSave || image == null || state.rendering || state.saving) {
      return;
    }

    emit(state.copyWith(saving: true));
    try {
      final exported = await _repository.exportImage(image.path, _args.id);
      final n = state.selected.length;
      final item = ProcessedItem(
        id: _args.id,
        type: ProcessingType.face,
        createdAt: DateTime.now(),
        originalPath: _args.imagePath,
        outputPath: exported.outputPath,
        thumbnailPath: exported.thumbnailPath,
        title: '$n ${n == 1 ? 'face' : 'faces'} ${state.effect.pastTense}',
        fileSizeBytes: await File(exported.outputPath).length(),
      );
      await _repository.saveProcessingResult(item);
      _saved = true;
      emit(state.copyWith(saving: false, savedItemId: item.id));
    } catch (e, st) {
      logDebug('Saving faces failed', error: e, stackTrace: st);
      emit(
        state.copyWith(
          saving: false,
          notice: Notice('Save failed', 'Could not save the image. Try again.'),
        ),
      );
    }
  }

  Future<void> _onPhotoReplaced(
    FacePhotoReplaced event,
    Emitter<FaceEditorState> emit,
  ) async {
    if (state.saving) return;
    try {
      final path = await _picker.pick(event.source);
      if (path != null) emit(state.copyWith(newPhotoPath: path));
    } catch (e, st) {
      logDebug('Picking a new photo failed', error: e, stackTrace: st);
      emit(
        state.copyWith(
          notice: Notice('Error', 'Could not open the camera or gallery.'),
        ),
      );
    }
  }

  /// Previews are temporary. The original stays only if the result was saved.
  @override
  Future<void> close() {
    _repository.deleteFiles([..._tempFiles, if (!_saved) _args.imagePath]);
    return super.close();
  }
}
