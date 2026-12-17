import 'dart:io';

import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/logger.dart';
import '../../domain/entities/face_effect.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/entities/processing_type.dart';
import '../../domain/entities/rendered_image.dart';
import '../../domain/repositories/image_processing_repository.dart';
import '../common/leave_editor_sheet.dart';
import '../common/photo_picker.dart';
import '../routes/app_routes.dart';
import 'face_editor_args.dart';

/// The user's choices at one point in time, kept for undo and redo.
class FaceEdit {
  FaceEdit(this.effect, Iterable<int> selected) : selected = {...selected};

  final FaceEffect effect;
  final Set<int> selected;

  bool sameAs(FaceEdit other) =>
      effect == other.effect &&
      selected.length == other.selected.length &&
      selected.containsAll(other.selected);
}

/// Lets the user pick which faces to protect and how, previews the result
/// live, and saves it. Every change can be undone, one step at a time or
/// all at once.
class FaceEditorController extends GetxController {
  FaceEditorController(this._repository, this._picker);

  final ImageProcessingRepository _repository;
  final PhotoPicker _picker;

  late final FaceEditorArgs args;
  final effect = FaceEffect.blur.obs;

  /// Indexes (into [FaceEditorArgs.faces]) of the faces the effect applies to.
  final selected = <int>{}.obs;

  /// Latest preview matching the current choices (null before the first one).
  final preview = Rxn<RenderedImage>();
  final rendering = false.obs;
  final saving = false.obs;

  /// True while the user holds the preview to see the original.
  final showOriginal = false.obs;

  /// Upright copy of the original, same size as the previews, for "hold to
  /// compare" (the stored original may still carry an EXIF rotation).
  final original = Rxn<RenderedImage>();

  final _undo = <FaceEdit>[].obs;
  final _redo = <FaceEdit>[].obs;
  late final FaceEdit _initial;

  final _renders = <String, RenderedImage>{};
  final _tempFiles = <String>{};
  bool _renderRunning = false;
  bool _renderAgain = false;
  bool _saved = false;

  int get faceCount => args.faces.length;
  bool get canSave => selected.isNotEmpty && preview.value != null;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// True when the choices differ from the ones the editor opened with.
  bool get isEdited => !_current.sameAs(_initial);

  FaceEdit get _current => FaceEdit(effect.value, selected);

  @override
  void onInit() {
    super.onInit();
    args = Get.arguments as FaceEditorArgs;
    selected.addAll(List.generate(faceCount, (i) => i));
    _initial = _current;
  }

  @override
  void onReady() {
    super.onReady();
    _requestRender().then((_) => _renderOriginal());
  }

  Future<void> _renderOriginal() async {
    try {
      final image = await _repository.renderFaces(
        args.imagePath,
        const [],
        effect.value,
        '${args.id}_original',
      );
      _tempFiles.add(image.path);
      original.value = image;
    } catch (e, st) {
      logDebug('Original render failed', error: e, stackTrace: st);
    }
  }

  void toggleFace(int index) {
    final next = _current;
    next.selected.contains(index)
        ? next.selected.remove(index)
        : next.selected.add(index);
    _change(next);
  }

  void selectEffect(FaceEffect e) => _change(FaceEdit(e, selected));

  /// Back to the choices the editor opened with. Can itself be undone.
  void resetAll() => _change(_initial);

  void undo() {
    if (saving.value || _undo.isEmpty) return;
    _redo.add(_current);
    _apply(_undo.removeLast());
  }

  void redo() {
    if (saving.value || _redo.isEmpty) return;
    _undo.add(_current);
    _apply(_redo.removeLast());
  }

  /// Records [next] as a new step, unless nothing actually changes.
  void _change(FaceEdit next) {
    final before = _current;
    if (saving.value || next.sameAs(before)) return;
    _undo.add(before);
    _redo.clear();
    _apply(next);
  }

  void _apply(FaceEdit edit) {
    effect.value = edit.effect;
    selected
      ..clear()
      ..addAll(edit.selected);
    _requestRender();
  }

  void compare(bool holding) => showOriginal.value = holding;

  String get _key =>
      '${effect.value.name}:${(selected.toList()..sort()).join(',')}';

  /// Renders the current choices. Taps during a render are not lost: one
  /// more render runs afterwards with the latest state.
  Future<void> _requestRender() async {
    if (_renderRunning) {
      _renderAgain = true;
      return;
    }
    _renderRunning = true;
    rendering.value = true;
    try {
      do {
        _renderAgain = false;
        final key = _key;
        var image = _renders[key];
        if (image == null) {
          final faces = [
            for (var i = 0; i < faceCount; i++)
              if (selected.contains(i)) args.faces[i],
          ];
          image = await _repository.renderFaces(
            args.imagePath,
            faces,
            effect.value,
            args.id,
          );
          _renders[key] = image;
          _tempFiles.add(image.path);
        }
        if (key == _key) preview.value = image;
      } while (_renderAgain);
    } catch (e, st) {
      logDebug('Face render failed', error: e, stackTrace: st);
      Get.snackbar('Preview failed', 'Could not process the faces. Try again.');
    } finally {
      _renderRunning = false;
      rendering.value = false;
    }
  }

  Future<void> save() async {
    final image = preview.value;
    if (!canSave || image == null || rendering.value || saving.value) return;

    saving.value = true;
    try {
      final exported = await _repository.exportImage(image.path, args.id);
      final n = selected.length;
      final item = ProcessedItem(
        id: args.id,
        type: ProcessingType.face,
        createdAt: DateTime.now(),
        originalPath: args.imagePath,
        outputPath: exported.outputPath,
        thumbnailPath: exported.thumbnailPath,
        title: '$n ${n == 1 ? 'face' : 'faces'} ${effect.value.pastTense}',
        fileSizeBytes: await File(exported.outputPath).length(),
      );
      await _repository.saveProcessingResult(item);
      _saved = true;
      Get.offNamed(AppRoutes.result, arguments: {'itemId': item.id});
    } catch (e, st) {
      logDebug('Saving faces failed', error: e, stackTrace: st);
      Get.snackbar('Save failed', 'Could not save the image. Try again.');
    } finally {
      saving.value = false;
    }
  }

  /// Back pressed: nothing is saved yet, so ask what to do with the photo.
  Future<void> leave() async {
    if (saving.value) return;
    final choice = await showLeaveEditorSheet(
      Get.context!,
      canSave: canSave && !rendering.value,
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

  /// Starts over with a new photo; this one is dropped (see [onClose]).
  Future<void> replacePhoto(ImageSource source) async {
    if (saving.value) return;
    try {
      await startOverWithNewPhoto(_picker, source, mode: ProcessingType.face);
    } catch (e, st) {
      logDebug('Picking a new photo failed', error: e, stackTrace: st);
      Get.snackbar('Error', 'Could not open the camera or gallery.');
    }
  }

  @override
  void onClose() {
    _repository.deleteFiles([..._tempFiles, if (!_saved) args.imagePath]);
    super.onClose();
  }
}
