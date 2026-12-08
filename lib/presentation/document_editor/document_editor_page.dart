import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/entities/scan_filter.dart';
import 'document_editor_controller.dart';
import 'scan_page.dart';
import 'widgets/quad_editor.dart';

const _background = Color(0xFF050816);
const _surface = Color(0xFF1E1E2E);
const _accent = Color(0xFFEC4899);
const _thumbWidth = 60.0;
const _thumbHeight = 80.0;

/// Per page: adjust the corners, then pick a look. The look step lists the
/// pages, where more can be added, reordered or removed, and saves the PDF.
class DocumentEditorPage extends GetView<DocumentEditorController> {
  const DocumentEditorPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final onCorners = controller.step.value == EditorStep.corners;
      final pageCount = controller.pages.length;
      return PopScope(
        // Back never discards silently: see DocumentEditorController.back.
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) controller.back();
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
                  : pageCount > 1
                  ? 'Adjust page ${controller.current.value + 1}'
                  : 'Adjust corners',
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              tooltip: 'Back',
              onPressed: controller.back,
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
      key: ValueKey(controller.page.imagePath),
      imagePath: controller.page.imagePath,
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
        _pageStrip(),
        const SizedBox(height: 12),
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
        Row(
          children: [
            _secondaryButton(Icons.crop, 'Corners', controller.editCorners),
            const SizedBox(width: 12),
            Expanded(
              child: Obx(() {
                final n = controller.pages.length;
                return _primaryButton(
                  n == 1 ? 'Save PDF' : 'Save PDF · $n pages',
                  controller.save,
                );
              }),
            ),
          ],
        ),
      ],
    ),
  );

  /// Thumbnails of the pages: tap to edit one, hold and drag to reorder.
  Widget _pageStrip() => Obx(() {
    // Read here: the list builds its children after Obx stops tracking.
    final pages = controller.pages.toList();
    final current = controller.current.value;
    final canAdd = controller.canAddPage;
    return SizedBox(
      height: _thumbHeight,
      child: ReorderableListView(
        scrollDirection: Axis.horizontal,
        onReorder: (from, to) =>
            controller.movePage(from, to > from ? to - 1 : to),
        footer: canAdd ? _addPageTile() : null,
        children: [
          for (var i = 0; i < pages.length; i++)
            _pageThumb(
              pages[i],
              i,
              selected: i == current,
              canRemove: pages.length > 1,
            ),
        ],
      ),
    );
  });

  Widget _pageThumb(
    ScanPage page,
    int index, {
    required bool selected,
    required bool canRemove,
  }) => Padding(
    key: ValueKey(page.imagePath),
    padding: const EdgeInsets.only(right: 8),
    child: GestureDetector(
      onTap: () => controller.selectPage(index),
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
                () => _confirmRemove(index),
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

  Widget _addPageTile() => Tooltip(
    message: 'Add page',
    child: InkWell(
      onTap: _chooseSource,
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

  Future<void> _confirmRemove(int index) async {
    final remove = await Get.dialog<bool>(
      AlertDialog(
        backgroundColor: _surface,
        title: Text(
          'Remove page ${index + 1}?',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Get.back(result: true),
            child: const Text(
              'Remove',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (remove ?? false) await controller.removePage(index);
  }

  Future<void> _chooseSource() async {
    Widget option(ImageSource source, IconData icon, String label) => ListTile(
      leading: Icon(icon, color: Colors.white),
      title: Text(label, style: const TextStyle(color: Colors.white)),
      onTap: () => Get.back(result: source),
    );

    final source = await Get.bottomSheet<ImageSource>(
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              option(
                ImageSource.camera,
                Icons.photo_camera_outlined,
                'Take a photo',
              ),
              option(
                ImageSource.gallery,
                Icons.photo_library_outlined,
                'Choose from gallery',
              ),
            ],
          ),
        ),
      ),
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    );
    if (source != null) await controller.addPage(source);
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
