part of 'face_editor_bloc.dart';

sealed class FaceEditorEvent {
  const FaceEditorEvent();
}

/// The editor opened: render the first preview.
class FaceEditorStarted extends FaceEditorEvent {
  const FaceEditorStarted();
}

/// Includes or excludes one face.
class FaceToggled extends FaceEditorEvent {
  const FaceToggled(this.index);

  final int index;
}

class FaceEffectSelected extends FaceEditorEvent {
  const FaceEffectSelected(this.effect);

  final FaceEffect effect;
}

class FaceEditUndone extends FaceEditorEvent {
  const FaceEditUndone();
}

class FaceEditRedone extends FaceEditorEvent {
  const FaceEditRedone();
}

/// Back to the choices the editor opened with. Can itself be undone.
class FaceEditsReset extends FaceEditorEvent {
  const FaceEditsReset();
}

/// The user holds the preview to see the original, or lets go.
class FaceCompareChanged extends FaceEditorEvent {
  const FaceCompareChanged({required this.holding});

  final bool holding;
}

class FaceEditorSaved extends FaceEditorEvent {
  const FaceEditorSaved();
}

/// Starts over with a new photo from [source].
class FacePhotoReplaced extends FaceEditorEvent {
  const FacePhotoReplaced(this.source);

  final ImageSource source;
}
