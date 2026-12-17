part of 'document_editor_bloc.dart';

sealed class DocumentEditorEvent {
  const DocumentEditorEvent();
}

// Corners

class DocumentCornerMoved extends DocumentEditorEvent {
  const DocumentCornerMoved(this.index, this.point);

  final int index;
  final PixelPoint point;
}

/// Back to the detected corners.
class DocumentCornersReset extends DocumentEditorEvent {
  const DocumentCornersReset();
}

/// The whole photo is the page.
class DocumentFullImageUsed extends DocumentEditorEvent {
  const DocumentFullImageUsed();
}

/// The corners are right: go on to the look.
class DocumentCornersAccepted extends DocumentEditorEvent {
  const DocumentCornersAccepted();
}

/// Return from the look to the corners.
class DocumentCornersReopened extends DocumentEditorEvent {
  const DocumentCornersReopened();
}

/// Back, when it stays inside the editor (see
/// [DocumentEditorState.backLeaves]).
class DocumentStepBack extends DocumentEditorEvent {
  const DocumentStepBack();
}

// Look

class DocumentFilterSelected extends DocumentEditorEvent {
  const DocumentFilterSelected(this.filter);

  final ScanFilter filter;
}

// Pages

class DocumentPageSelected extends DocumentEditorEvent {
  const DocumentPageSelected(this.index);

  final int index;
}

/// Moves the page at [from] so that it ends up at index [to].
class DocumentPageMoved extends DocumentEditorEvent {
  const DocumentPageMoved(this.from, this.to);

  final int from;
  final int to;
}

class DocumentPageRemoved extends DocumentEditorEvent {
  const DocumentPageRemoved(this.index);

  final int index;
}

/// Adds a page from a new photo.
class DocumentPageAdded extends DocumentEditorEvent {
  const DocumentPageAdded(this.source);

  final ImageSource source;
}

// Leaving

class DocumentEditorSaved extends DocumentEditorEvent {
  const DocumentEditorSaved();
}

/// Drops this scan and starts over with a new photo from [source].
class DocumentPhotoReplaced extends DocumentEditorEvent {
  const DocumentPhotoReplaced(this.source);

  final ImageSource source;
}
