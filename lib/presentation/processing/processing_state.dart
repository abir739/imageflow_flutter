part of 'processing_cubit.dart';

class ProcessingState extends Equatable {
  const ProcessingState({
    this.status = ProcessingStatus.idle,
    this.imagePath = '',
    this.errorMessage = '',
    this.faceEditor,
    this.documentEditor,
    this.notice,
  });

  final ProcessingStatus status;

  /// The photo being processed.
  final String imagePath;
  final String errorMessage;

  /// Where to go next. One of these is set once [status] is completed.
  final FaceEditorArgs? faceEditor;
  final DocumentEditorArgs? documentEditor;

  /// Latest message to show; each new one is shown once.
  final Notice? notice;

  ProcessingState copyWith({
    ProcessingStatus? status,
    String? imagePath,
    String? errorMessage,
    FaceEditorArgs? faceEditor,
    DocumentEditorArgs? documentEditor,
    Notice? notice,
  }) => ProcessingState(
    status: status ?? this.status,
    imagePath: imagePath ?? this.imagePath,
    errorMessage: errorMessage ?? this.errorMessage,
    faceEditor: faceEditor ?? this.faceEditor,
    documentEditor: documentEditor ?? this.documentEditor,
    notice: notice ?? this.notice,
  );

  @override
  List<Object?> get props => [
    status,
    imagePath,
    errorMessage,
    faceEditor,
    documentEditor,
    notice,
  ];
}
