part of 'document_editor_bloc.dart';

enum EditorStep { corners, filter }

class DocumentEditorState extends Equatable {
  const DocumentEditorState({
    required this.pages,
    this.current = 0,
    this.step = EditorStep.corners,
    this.previewPath,
    this.busyMessage,
    this.savedItemId,
    this.newPhotoPath,
    this.notice,
  });

  /// Keeps PDFs and memory use reasonable.
  static const maxPages = 20;

  /// A page smaller than this share of the photo is almost surely a mistake.
  static const minPageAreaRatio = 0.02;

  /// Pages in PDF order; never empty.
  final List<ScanPage> pages;

  /// Index of the page being edited.
  final int current;
  final EditorStep step;

  /// The flattened page on screen. While a new look renders, this is still
  /// the previous one.
  final String? previewPath;

  /// Non-null while work runs; shown over the screen. Other actions are
  /// refused meanwhile.
  final String? busyMessage;

  /// Set once saved: the page opens the result.
  final String? savedItemId;

  /// Set once the user picked another photo: the page starts over with it.
  final String? newPhotoPath;

  /// Latest message to show; each new one is shown once.
  final Notice? notice;

  ScanPage get page => pages[current];
  Quad get quad => page.quad;
  ScanFilter get filter => page.filter;
  int get imageWidth => page.detection.imageWidth;
  int get imageHeight => page.detection.imageHeight;
  bool get busy => busyMessage != null;
  bool get canAddPage => pages.length < maxPages;

  /// Every page has accepted corners, so the PDF can be built.
  bool get canSave => pages.every((p) => p.confirmed);

  bool get cornersValid =>
      quad.isConvex && quad.area >= minPageAreaRatio * imageWidth * imageHeight;

  String get hint {
    if (!quad.isConvex) return 'Corners are crossed: untangle them.';
    if (!cornersValid) return 'The page is too small: drag the corners out.';
    return page.detection.source.foundPage
        ? 'Page found. Drag the corners to adjust.'
        : 'Page edges not found. Drag the corners onto the page.';
  }

  /// Whether back leaves the editor. From the corners of a page already
  /// accepted, back returns to the look; from the corners of a page just
  /// added, it cancels adding it.
  bool get backLeaves =>
      step == EditorStep.filter || (!page.confirmed && pages.length == 1);

  /// Text of all pages in order, marked by page when there are several.
  String get combinedText {
    if (pages.length == 1) return pages.first.text;
    return [
      for (var i = 0; i < pages.length; i++)
        if (pages[i].text.trim().isNotEmpty)
          '--- Page ${i + 1} ---\n${pages[i].text.trim()}',
    ].join('\n\n');
  }

  /// [previewPath] and [busyMessage] are functions so they can be set to
  /// null: `busyMessage: () => null`.
  DocumentEditorState copyWith({
    List<ScanPage>? pages,
    int? current,
    EditorStep? step,
    String? Function()? previewPath,
    String? Function()? busyMessage,
    String? savedItemId,
    String? newPhotoPath,
    Notice? notice,
  }) => DocumentEditorState(
    pages: pages ?? this.pages,
    current: current ?? this.current,
    step: step ?? this.step,
    previewPath: previewPath == null ? this.previewPath : previewPath(),
    busyMessage: busyMessage == null ? this.busyMessage : busyMessage(),
    savedItemId: savedItemId ?? this.savedItemId,
    newPhotoPath: newPhotoPath ?? this.newPhotoPath,
    notice: notice ?? this.notice,
  );

  /// This state with the page that has the same photo replaced by [changed].
  DocumentEditorState withPage(ScanPage changed) => copyWith(
    pages: [
      for (final p in pages) p.imagePath == changed.imagePath ? changed : p,
    ],
  );

  /// This state showing the page at [index], with its preview if it has one.
  DocumentEditorState showing(int index, {List<ScanPage>? pages}) {
    final all = pages ?? this.pages;
    return copyWith(
      pages: all,
      current: index,
      previewPath: () => all[index].scanPath,
    );
  }

  @override
  List<Object?> get props => [
    pages,
    current,
    step,
    previewPath,
    busyMessage,
    savedItemId,
    newPhotoPath,
    notice,
  ];
}
