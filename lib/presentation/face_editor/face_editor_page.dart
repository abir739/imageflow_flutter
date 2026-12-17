import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/entities/face_effect.dart';
import '../../domain/entities/face_region.dart';
import '../../domain/entities/quad.dart';
import '../../domain/entities/processing_type.dart';
import '../common/leave_editor_sheet.dart';
import '../common/photo_picker.dart';
import '../routes/app_routes.dart';
import 'face_editor_bloc.dart';

const _background = Color(0xFF050816);
const _surface = Color(0xFF1E1E2E);
const _accent = Color(0xFFEC4899);

/// Choose which faces to protect and how, with a live preview.
class FaceEditorPage extends StatelessWidget {
  const FaceEditorPage({super.key});

  /// Moves on when the result is saved or a new photo was picked, or shows
  /// the latest message.
  void _onChange(BuildContext context, FaceEditorState state) {
    if (state.savedItemId case final id?) {
      context.pushReplacement(AppRoutes.resultOf(id));
    } else if (state.newPhotoPath case final path?) {
      context.pushReplacement(
        AppRoutes.processing,
        extra: processingArgs(path, mode: ProcessingType.face),
      );
    } else {
      state.notice?.show(context);
    }
  }

  /// Back pressed: nothing is saved yet, so ask what to do with the photo.
  Future<void> _leave(BuildContext context) async {
    final bloc = context.read<FaceEditorBloc>();
    if (bloc.state.saving) return;
    final choice = await showLeaveEditorSheet(
      context,
      canSave: bloc.state.canSave && !bloc.state.rendering,
    );
    switch (choice) {
      case LeaveChoice.save:
        bloc.add(const FaceEditorSaved());
      case LeaveChoice.retake:
        bloc.add(const FacePhotoReplaced(ImageSource.camera));
      case LeaveChoice.choosePhoto:
        bloc.add(const FacePhotoReplaced(ImageSource.gallery));
      case LeaveChoice.discard:
        if (context.mounted) context.pop();
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<FaceEditorBloc, FaceEditorState>(
      listenWhen: (previous, current) =>
          previous.savedItemId != current.savedItemId ||
          previous.newPhotoPath != current.newPhotoPath ||
          previous.notice != current.notice,
      listener: _onChange,
      builder: _screen,
    );
  }

  Widget _screen(BuildContext context, FaceEditorState state) {
    final bloc = context.read<FaceEditorBloc>();
    return PopScope(
      // Nothing is saved yet: back asks what to do instead of discarding.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave(context);
      },
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: _background,
          foregroundColor: Colors.white,
          elevation: 0,
          title: const Text('Protect faces'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Back',
            onPressed: () => _leave(context),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.undo),
              tooltip: 'Undo',
              onPressed: state.canUndo
                  ? () => bloc.add(const FaceEditUndone())
                  : null,
            ),
            IconButton(
              icon: const Icon(Icons.redo),
              tooltip: 'Redo',
              onPressed: state.canRedo
                  ? () => bloc.add(const FaceEditRedone())
                  : null,
            ),
            _menu(bloc, state),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: state.rendering
                ? const LinearProgressIndicator(
                    minHeight: 3,
                    color: _accent,
                    backgroundColor: Colors.transparent,
                  )
                : const SizedBox(height: 3),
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
                      child: _preview(bloc, state),
                    ),
                  ),
                  _controls(bloc, state),
                ],
              ),
              state.saving
                  ? const Positioned.fill(
                      child: ColoredBox(
                        color: Colors.black54,
                        child: Center(
                          child: CircularProgressIndicator(color: _accent),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menu(FaceEditorBloc bloc, FaceEditorState state) =>
      PopupMenuButton<_MenuAction>(
        tooltip: 'More',
        color: _surface,
        onSelected: (action) => switch (action) {
          _MenuAction.reset => bloc.add(const FaceEditsReset()),
          _MenuAction.retake => bloc.add(
            const FacePhotoReplaced(ImageSource.camera),
          ),
          _MenuAction.choosePhoto => bloc.add(
            const FacePhotoReplaced(ImageSource.gallery),
          ),
        },
        itemBuilder: (_) => [
          _menuItem(
            _MenuAction.reset,
            Icons.restart_alt,
            'Undo all changes',
            enabled: state.isEdited,
          ),
          _menuItem(
            _MenuAction.retake,
            Icons.photo_camera_outlined,
            'Retake photo',
          ),
          _menuItem(
            _MenuAction.choosePhoto,
            Icons.photo_library_outlined,
            'Choose another photo',
          ),
        ],
      );

  PopupMenuItem<_MenuAction> _menuItem(
    _MenuAction value,
    IconData icon,
    String label, {
    bool enabled = true,
  }) {
    final color = enabled ? Colors.white : Colors.white38;
    return PopupMenuItem(
      value: value,
      enabled: enabled,
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Flexible(
            child: Text(label, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }

  Widget _preview(FaceEditorBloc bloc, FaceEditorState state) {
    final preview = state.preview;
    if (preview == null) {
      return const Center(child: CircularProgressIndicator(color: _accent));
    }
    final showOriginal = state.showOriginal;
    final shown = showOriginal ? (state.original ?? preview) : preview;

    return LayoutBuilder(
      builder: (context, constraints) {
        final box = Offset.zero & constraints.biggest;
        final size = Size(preview.width.toDouble(), preview.height.toDouble());
        final dest = Alignment.center.inscribe(
          applyBoxFit(BoxFit.contain, size, box.size).destination,
          box,
        );
        final scale = dest.width / size.width;

        return GestureDetector(
          onTapUp: (d) {
            final hit = _faceAt(
              state.faces,
              PixelPoint(
                (d.localPosition.dx - dest.left) / scale,
                (d.localPosition.dy - dest.top) / scale,
              ),
            );
            if (hit != null) bloc.add(FaceToggled(hit));
          },
          onLongPressStart: (_) =>
              bloc.add(const FaceCompareChanged(holding: true)),
          onLongPressEnd: (_) =>
              bloc.add(const FaceCompareChanged(holding: false)),
          child: Stack(
            children: [
              Positioned.fromRect(
                rect: dest,
                child: Image.file(
                  File(shown.path),
                  key: ValueKey(shown.path),
                  fit: BoxFit.fill,
                  gaplessPlayback: true,
                ),
              ),
              if (!showOriginal)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _FacesPainter(
                      faces: state.faces,
                      selected: state.selected,
                      coverage: state.effect.coverage,
                      origin: dest.topLeft,
                      scale: scale,
                    ),
                  ),
                ),
              if (showOriginal) _badge('Original'),
            ],
          ),
        );
      },
    );
  }

  /// Index of the face under [p]: the smallest face whose box contains it.
  int? _faceAt(List<FaceRegion> faces, PixelPoint p) {
    int? best;
    var bestArea = double.infinity;
    for (var i = 0; i < faces.length; i++) {
      final b = faces[i].bounds.inflate(faces[i].size ~/ 5);
      final inside =
          p.x >= b.left && p.x <= b.right && p.y >= b.top && p.y <= b.bottom;
      final area = (b.width * b.height).toDouble();
      if (inside && area < bestArea) {
        best = i;
        bestArea = area;
      }
    }
    return best;
  }

  Widget _badge(String text) => Positioned(
    top: 8,
    left: 8,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: const TextStyle(color: Colors.white)),
    ),
  );

  Widget _controls(FaceEditorBloc bloc, FaceEditorState state) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    child: Column(
      children: [
        Text(
          state.selected.isEmpty
              ? 'Tap a face to protect it'
              : '${state.selected.length} of ${state.faces.length} faces selected · '
                    'tap a face to change, hold to compare',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: state.selected.isEmpty ? _accent : Colors.white70,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final e in FaceEffect.values) ...[
              Expanded(
                child: ChoiceChip(
                  label: SizedBox(
                    width: double.infinity,
                    child: Text(e.label, textAlign: TextAlign.center),
                  ),
                  selected: state.effect == e,
                  onSelected: (_) => bloc.add(FaceEffectSelected(e)),
                  selectedColor: _accent,
                  backgroundColor: _surface,
                  labelStyle: TextStyle(
                    color: state.effect == e ? Colors.white : Colors.white70,
                    fontWeight: FontWeight.w600,
                  ),
                  side: BorderSide.none,
                  showCheckmark: false,
                ),
              ),
              if (e != FaceEffect.values.last) const SizedBox(width: 8),
            ],
          ],
        ),
        const SizedBox(height: 12),
        const Row(
          children: [
            Icon(Icons.location_off_outlined, color: Colors.white54, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Location, camera and date details are removed from the '
                'saved image.',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: state.canSave && !state.rendering
                ? () => bloc.add(const FaceEditorSaved())
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              disabledBackgroundColor: _accent.withValues(alpha: 0.3),
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Save',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

enum _MenuAction { reset, retake, choosePhoto }

/// Outlines each face: solid accent when selected, thin white when not.
class _FacesPainter extends CustomPainter {
  _FacesPainter({
    required this.faces,
    required this.selected,
    required this.coverage,
    required this.origin,
    required this.scale,
  });

  final List<FaceRegion> faces;
  final Set<int> selected;
  final double coverage;
  final Offset origin;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < faces.length; i++) {
      final on = selected.contains(i);
      final path = Path()
        ..addPolygon([
          for (final p in faces[i].shape(grow: coverage))
            origin + Offset(p.x * scale, p.y * scale),
        ], true);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = on ? 2.5 : 1.5
          ..color = on ? _accent : Colors.white70,
      );
      if (!on) {
        canvas.drawPath(path, Paint()..color = Colors.white10);
      }
    }
  }

  @override
  bool shouldRepaint(_FacesPainter old) =>
      old.selected.length != selected.length ||
      !old.selected.containsAll(selected) ||
      old.coverage != coverage ||
      old.origin != origin ||
      old.scale != scale;
}
