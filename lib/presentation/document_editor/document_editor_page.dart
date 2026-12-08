import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../domain/entities/scan_filter.dart';
import 'document_editor_controller.dart';
import 'widgets/quad_editor.dart';

const _background = Color(0xFF050816);
const _surface = Color(0xFF1E1E2E);
const _accent = Color(0xFFEC4899);

/// Two steps: adjust the page corners, then pick a filter and save the PDF.
class DocumentEditorPage extends GetView<DocumentEditorController> {
  const DocumentEditorPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final onCorners = controller.step.value == EditorStep.corners;
      return PopScope(
        // Back on the filter step returns to the corners step; on the
        // corners step it asks what to do with the unsaved photo.
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          onCorners ? controller.leave() : controller.backToCorners();
        },
        child: Scaffold(
          backgroundColor: _background,
          appBar: AppBar(
            backgroundColor: _background,
            foregroundColor: Colors.white,
            elevation: 0,
            centerTitle: true,
            title: Text(onCorners ? 'Adjust corners' : 'Choose a look'),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: onCorners
                  ? controller.leave
                  : controller.backToCorners,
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
                        child: onCorners ? _cornersView() : _previewView(),
                      ),
                    ),
                    onCorners ? _cornersControls() : _filterControls(),
                  ],
                ),
                if (controller.busyMessage.value != null)
                  _busyOverlay(controller.busyMessage.value!),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _cornersView() => Obx(
    () => QuadEditor(
      imagePath: controller.args.imagePath,
      imageWidth: controller.imageWidth,
      imageHeight: controller.imageHeight,
      quad: controller.quad.value,
      onCornerMoved: controller.moveCorner,
    ),
  );

  Widget _previewView() => Obx(() {
    final path = controller.previewPath.value;
    if (path == null) return const SizedBox.shrink();
    return Center(
      child: Image.file(
        File(path),
        key: ValueKey(path),
        fit: BoxFit.contain,
        gaplessPlayback: true,
      ),
    );
  });

  Widget _cornersControls() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    child: Obx(
      () => Column(
        children: [
          Text(
            controller.hint,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: controller.cornersValid ? Colors.white70 : _accent,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _secondaryButton(
                Icons.auto_fix_high,
                'Detected',
                controller.resetCorners,
              ),
              const SizedBox(width: 8),
              _secondaryButton(
                Icons.crop_free,
                'Full image',
                controller.useFullImage,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _primaryButton(
                  'Next',
                  controller.cornersValid ? controller.goToFilters : null,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _filterControls() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    child: Column(
      children: [
        SizedBox(
          height: 44,
          child: Obx(() {
            // Read here, not in itemBuilder: the list builds items lazily,
            // after Obx has stopped tracking which values it depends on.
            final current = controller.filter.value;
            return ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: ScanFilter.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final f = ScanFilter.values[i];
                final selected = current == f;
                return ChoiceChip(
                  label: Text(f.label),
                  selected: selected,
                  onSelected: (_) => controller.selectFilter(f),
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
            );
          }),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: _primaryButton('Save PDF', controller.save),
        ),
      ],
    ),
  );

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
