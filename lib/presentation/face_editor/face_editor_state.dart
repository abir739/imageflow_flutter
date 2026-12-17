part of 'face_editor_bloc.dart';

/// The user's choices at one point in time, kept for undo and redo.
class FaceEdit extends Equatable {
  const FaceEdit(this.effect, this.selected);

  final FaceEffect effect;

  /// Indexes of the faces the effect applies to.
  final Set<int> selected;

  @override
  List<Object?> get props => [effect, selected];
}

class FaceEditorState extends Equatable {
  const FaceEditorState({
    required this.faces,
    required this.initial,
    required this.edit,
    this.undo = const [],
    this.redo = const [],
    this.preview,
    this.original,
    this.showOriginal = false,
    this.rendering = false,
    this.saving = false,
    this.savedItemId,
    this.newPhotoPath,
    this.notice,
  });

  /// Every face selected and blurred.
  factory FaceEditorState.opened(List<FaceRegion> faces) {
    final edit = FaceEdit(FaceEffect.blur, {
      for (var i = 0; i < faces.length; i++) i,
    });
    return FaceEditorState(faces: faces, initial: edit, edit: edit);
  }

  final List<FaceRegion> faces;

  /// The choices the editor opened with, and the current ones.
  final FaceEdit initial;
  final FaceEdit edit;

  /// Earlier and undone choices; the last one is the nearest.
  final List<FaceEdit> undo;
  final List<FaceEdit> redo;

  /// Latest preview matching the choices (null before the first one).
  final RenderedImage? preview;

  /// Upright copy of the original, same size as the previews, for "hold to
  /// compare" (the stored original may still carry an EXIF rotation).
  final RenderedImage? original;

  /// True while the user holds the preview to see the original.
  final bool showOriginal;
  final bool rendering;
  final bool saving;

  /// Set once saved: the page opens the result.
  final String? savedItemId;

  /// Set once the user picked another photo: the page starts over with it.
  final String? newPhotoPath;

  /// Latest message to show; each new one is shown once.
  final Notice? notice;

  FaceEffect get effect => edit.effect;
  Set<int> get selected => edit.selected;
  bool get canSave => selected.isNotEmpty && preview != null;
  bool get canUndo => undo.isNotEmpty;
  bool get canRedo => redo.isNotEmpty;

  /// True when the choices differ from the ones the editor opened with.
  bool get isEdited => edit != initial;

  FaceEditorState copyWith({
    FaceEdit? edit,
    List<FaceEdit>? undo,
    List<FaceEdit>? redo,
    RenderedImage? preview,
    RenderedImage? original,
    bool? showOriginal,
    bool? rendering,
    bool? saving,
    String? savedItemId,
    String? newPhotoPath,
    Notice? notice,
  }) => FaceEditorState(
    faces: faces,
    initial: initial,
    edit: edit ?? this.edit,
    undo: undo ?? this.undo,
    redo: redo ?? this.redo,
    preview: preview ?? this.preview,
    original: original ?? this.original,
    showOriginal: showOriginal ?? this.showOriginal,
    rendering: rendering ?? this.rendering,
    saving: saving ?? this.saving,
    savedItemId: savedItemId ?? this.savedItemId,
    newPhotoPath: newPhotoPath ?? this.newPhotoPath,
    notice: notice ?? this.notice,
  );

  @override
  List<Object?> get props => [
    faces,
    initial,
    edit,
    undo,
    redo,
    preview,
    original,
    showOriginal,
    rendering,
    saving,
    savedItemId,
    newPhotoPath,
    notice,
  ];
}
