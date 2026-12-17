import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/entities/processing_type.dart';
import '../../domain/entities/scan_filter.dart';
import '../common/leave_editor_sheet.dart';
import '../common/photo_picker.dart';
import '../common/photo_source_sheet.dart';
import '../routes/app_routes.dart';
import 'document_editor_bloc.dart';
import 'scan_page.dart';
import 'widgets/quad_editor.dart';

const _background = Color(0xFF050816);
const _surface = Color(0xFF1E1E2E);
const _accent = Color(0xFFEC4899);
const _thumbWidth = 60.0;
const _thumbHeight = 80.0;

/// Per page: adjust the corners, then pick a look. The look step lists the
/// pages, where more can be added, reordered or removed, and saves the PDF.
class DocumentEditorPage extends StatelessWidget {
  const DocumentEditorPage({super.key});

  /// Moves on when the scan is saved or a new photo was picked, or shows the
  /// latest message.
  void _onChange(BuildContext context, DocumentEditorState state) {
    if (state.savedItemId case final id?) {
      context.pushReplacement(AppRoutes.resultOf(id));
    } else if (state.newPhotoPath case final path?) {
      context.pushReplacement(
        AppRoutes.processing,
        extra: processingArgs(path, mode: ProcessingType.document),
      );
    } else {
      state.notice?.show(context);
    }
  }

  /// Back pressed: one step back inside the editor, or ask what to do with
  /// the unsaved scan. Never discards silently.
  Future<void> _back(BuildContext context) async {
    final bloc = context.read<DocumentEditorBloc>();
    final state = bloc.state;
    if (state.busy) return;
    if (!state.backLeaves) {
      bloc.add(const DocumentStepBack());
      return;
    }

    final n = state.pages.length;
    final choice = await showLeaveEditorSheet(
      context,
      canSave: state.canSave,
      message: n == 1
          ? "This scan hasn't been saved yet."
          : "These $n pages haven't been saved yet.",
    );
    switch (choice) {
      case LeaveChoice.save:
        bloc.add(const DocumentEditorSaved());
      case LeaveChoice.retake:
        bloc.add(const DocumentPhotoReplaced(ImageSource.camera));
      case LeaveChoice.choosePhoto:
        bloc.add(const DocumentPhotoReplaced(ImageSource.gallery));
      case LeaveChoice.discard:
        if (context.mounted) context.pop();
      case null:
        break;
    }
  }

  /// Dragging a corner sends many states that only the corner view shows
  /// (see [_cornersView] and [_cornersControls]), so the screen skips them.
  bool _changesScreen(DocumentEditorState a, DocumentEditorState b) =>
      a.step != b.step ||
      a.current != b.current ||
      a.pages.length != b.pages.length ||
      a.busyMessage != b.busyMessage ||
      (b.step == EditorStep.filter && a != b);

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DocumentEditorBloc, DocumentEditorState>(
      listenWhen: (previous, current) =>
          previous.savedItemId != current.savedItemId ||
          previous.newPhotoPath != current.newPhotoPath ||
          previous.notice != current.notice,
      listener: _onChange,
      buildWhen: _changesScreen,
      builder: (context, state) {
        final onCorners = state.step == EditorStep.corners;
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _back(context);
          },
          child: Scaffold(
            backgroundColor: _background,
            appBar: AppBar(
              backgroundColor: _background,
              foregroundColor: Colors.white,
              elevation: 0,
              centerTitle: true,
              title: Text(
                !onCorners
                    ? 'Choose a look'
                    : state.pages.length > 1
                    ? 'Adjust page ${state.current + 1}'
                    : 'Adjust corners',
              ),
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Back',
                onPressed: () => _back(context),
              ),
            ),
            body: SafeArea(
              child: Stack(
                children: [
                  Column(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: onCorners
                              ? _cornersView()
                              : _previewView(state.previewPath),
                        ),
                      ),
                      onCorners
                          ? _cornersControls()
                          : _filterControls(context, state),
                    ],
                  ),
                  if (state.busyMessage case final message?)
                    _busyOverlay(message),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _cornersView() => BlocBuilder<DocumentEditorBloc, DocumentEditorState>(
    builder: (context, state) => QuadEditor(
      key: ValueKey(state.page.imagePath),
      imagePath: state.page.imagePath,
      imageWidth: state.imageWidth,
      imageHeight: state.imageHeight,
      quad: state.quad,
      onCornerMoved: (index, point) => context.read<DocumentEditorBloc>().add(
        DocumentCornerMoved(index, point),
      ),
    ),
  );

  Widget _previewView(String? path) {
    if (path == null) return const SizedBox.shrink();
    return Center(
      child: Image.file(
        File(path),
        key: ValueKey(path),
        fit: BoxFit.contain,
        gaplessPlayback: true,
      ),
    );
  }

  Widget _cornersControls() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    child: BlocBuilder<DocumentEditorBloc, DocumentEditorState>(
      builder: (context, state) {
        final bloc = context.read<DocumentEditorBloc>();
        return Column(
          children: [
            Text(
              state.hint,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: state.cornersValid ? Colors.white70 : _accent,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _secondaryButton(
                  Icons.auto_fix_high,
                  'Detected',
                  () => bloc.add(const DocumentCornersReset()),
                ),
                const SizedBox(width: 8),
                _secondaryButton(
                  Icons.crop_free,
                  'Full image',
                  () => bloc.add(const DocumentFullImageUsed()),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _primaryButton(
                    'Next',
                    state.cornersValid
                        ? () => bloc.add(const DocumentCornersAccepted())
                        : null,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );

  Widget _filterControls(BuildContext context, DocumentEditorState state) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          children: [
            _pageStrip(context, state),
            const SizedBox(height: 12),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: ScanFilter.values.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final f = ScanFilter.values[i];
                  final selected = state.filter == f;
                  return ChoiceChip(
                    label: Text(f.label),
                    selected: selected,
                    onSelected: (_) => context.read<DocumentEditorBloc>().add(
                      DocumentFilterSelected(f),
                    ),
                    selectedColor: _accent,
                    backgroundColor: _surface,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : Colors.white70,
                      fontWeight: FontWeight.w600,
                    ),
                    side: BorderSide.none,
                    showCheckmark: false,
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _secondaryButton(
                  Icons.crop,
                  'Corners',
                  () => context.read<DocumentEditorBloc>().add(
                    const DocumentCornersReopened(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _primaryButton(
                    state.pages.length == 1
                        ? 'Save PDF'
                        : 'Save PDF · ${state.pages.length} pages',
                    () => context.read<DocumentEditorBloc>().add(
                      const DocumentEditorSaved(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );

  /// Thumbnails of the pages: tap to edit one, hold and drag to reorder.
  Widget _pageStrip(BuildContext context, DocumentEditorState state) {
    final pages = state.pages;
    return SizedBox(
      height: _thumbHeight,
      child: ReorderableListView(
        scrollDirection: Axis.horizontal,
        onReorder: (from, to) => context.read<DocumentEditorBloc>().add(
          DocumentPageMoved(from, to > from ? to - 1 : to),
        ),
        footer: state.canAddPage ? _addPageTile(context) : null,
        children: [
          for (var i = 0; i < pages.length; i++)
            _pageThumb(
              context,
              pages[i],
              i,
              selected: i == state.current,
              canRemove: pages.length > 1,
            ),
        ],
      ),
    );
  }

  Widget _pageThumb(
    BuildContext context,
    ScanPage page,
    int index, {
    required bool selected,
    required bool canRemove,
  }) => Padding(
    key: ValueKey(page.imagePath),
    padding: const EdgeInsets.only(right: 8),
    child: GestureDetector(
      onTap: () =>
          context.read<DocumentEditorBloc>().add(DocumentPageSelected(index)),
      child: Stack(
        children: [
          Container(
            width: _thumbWidth,
            height: _thumbHeight,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? _accent : Colors.white24,
                width: selected ? 2.5 : 1,
              ),
            ),
            child: Image.file(
              File(page.thumbnailPath),
              key: ValueKey(page.thumbnailPath),
              fit: BoxFit.cover,
              cacheWidth: 160,
              gaplessPlayback: true,
            ),
          ),
          Positioned(
            left: 4,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: selected ? _accent : Colors.black54,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${index + 1}',
                style: const TextStyle(color: Colors.white, fontSize: 11),
              ),
            ),
          ),
          if (selected && canRemove)
            Positioned(
              top: 2,
              right: 2,
              child: _roundIcon(
                Icons.close,
                'Remove page',
                () => _confirmRemove(context, index),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _roundIcon(IconData icon, String tooltip, VoidCallback onTap) =>
      Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.black54,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: Icon(icon, size: 14, color: Colors.white),
            ),
          ),
        ),
      );

  Widget _addPageTile(BuildContext context) => Tooltip(
    message: 'Add page',
    child: InkWell(
      onTap: () => _chooseSource(context),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: _thumbWidth,
        height: _thumbHeight,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _accent.withValues(alpha: 0.6)),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add, color: _accent),
            Text(
              'Add page',
              textAlign: TextAlign.center,
              style: TextStyle(color: _accent, fontSize: 11),
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _confirmRemove(BuildContext context, int index) async {
    final bloc = context.read<DocumentEditorBloc>();
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _surface,
        title: Text(
          'Remove page ${index + 1}?',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Remove',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (remove ?? false) bloc.add(DocumentPageRemoved(index));
  }

  Future<void> _chooseSource(BuildContext context) async {
    final bloc = context.read<DocumentEditorBloc>();
    final source = await showPhotoSourceSheet(context, title: 'Add a page');
    if (source != null) bloc.add(DocumentPageAdded(source));
  }

  Widget _primaryButton(String label, VoidCallback? onPressed) =>
      ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _accent,
          disabledBackgroundColor: _accent.withValues(alpha: 0.3),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      );

  Widget _secondaryButton(IconData icon, String label, VoidCallback onTap) =>
      TextButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label),
        style: TextButton.styleFrom(
          foregroundColor: Colors.white70,
          backgroundColor: _surface,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );

  Widget _busyOverlay(String message) => Positioned.fill(
    child: ColoredBox(
      color: Colors.black54,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: _accent),
            const SizedBox(height: 16),
            Text(message, style: const TextStyle(color: Colors.white)),
          ],
        ),
      ),
    ),
  );
}
