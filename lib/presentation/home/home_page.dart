import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/entities/processed_item.dart';
import '../../domain/entities/processing_type.dart';
import '../common/format_when.dart';
import '../common/photo_source_sheet.dart';
import 'home_controller.dart';

const _background = Color(0xFF050816);
const _surface = Color(0xFF1E1E2E);
const _pink = Color(0xFFEC4899);
const _violet = Color(0xFF8B5CF6);
const _brandGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [_pink, _violet],
);

Color _colorOf(ProcessingType type) =>
    type == ProcessingType.face ? _pink : _violet;

IconData _iconOf(ProcessingType type) => type == ProcessingType.face
    ? Icons.face_retouching_off
    : Icons.description_outlined;

/// Smart capture, the two tools, and the history of results.
class HomePage extends GetView<HomeController> {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _background,
        body: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                sliver: SliverList.list(
                  children: [
                    _header(),
                    const SizedBox(height: 20),
                    _smartCapture(),
                    const SizedBox(height: 28),
                    _sectionTitle('Tools'),
                    const SizedBox(height: 12),
                    _tools(context),
                    const SizedBox(height: 28),
                  ],
                ),
              ),
              _history(),
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() => Row(
    children: [
      Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          gradient: _brandGradient,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(Icons.auto_awesome, color: Colors.white),
      ),
      const SizedBox(width: 12),
      const Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ImageFlow',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 2),
            Row(
              children: [
                Icon(Icons.lock_outline, size: 13, color: Colors.white54),
                SizedBox(width: 4),
                Flexible(
                  child: Text(
                    'Everything stays on your phone',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );

  Widget _smartCapture() => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: _brandGradient,
      borderRadius: BorderRadius.circular(24),
      boxShadow: [
        BoxShadow(
          color: _pink.withValues(alpha: 0.25),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Smart capture',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Take or pick a photo. ImageFlow finds faces or a document and '
          'opens the right tool.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.9),
            fontSize: 14,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _captureButton(
                Icons.photo_camera,
                'Camera',
                () => controller.capture(ImageSource.camera),
                primary: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _captureButton(
                Icons.photo_library,
                'Gallery',
                () => controller.capture(ImageSource.gallery),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _captureButton(
    IconData icon,
    String label,
    VoidCallback onPressed, {
    bool primary = false,
  }) => FilledButton.icon(
    onPressed: onPressed,
    icon: Icon(icon, size: 20),
    label: Text(label),
    style: FilledButton.styleFrom(
      backgroundColor: primary
          ? Colors.white
          : Colors.white.withValues(alpha: 0.18),
      foregroundColor: primary ? _pink : Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 14),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );

  Widget _sectionTitle(String text, {String? trailing}) => Row(
    children: [
      Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      const Spacer(),
      if (trailing != null)
        Text(
          trailing,
          style: const TextStyle(color: Colors.white38, fontSize: 13),
        ),
    ],
  );

  Widget _tools(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _ToolTile(
            icon: Icons.document_scanner_outlined,
            color: _violet,
            title: 'Scan document',
            subtitle: 'Multi-page PDF with searchable text',
            onTap: () =>
                _startTool(context, ProcessingType.document, 'Scan document'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _ToolTile(
            icon: Icons.face_retouching_off,
            color: _pink,
            title: 'Protect faces',
            subtitle: 'Blur, pixelate or B&W, location removed',
            onTap: () =>
                _startTool(context, ProcessingType.face, 'Protect faces'),
          ),
        ),
      ],
    ),
  );

  Future<void> _startTool(
    BuildContext context,
    ProcessingType mode,
    String title,
  ) async {
    final source = await showPhotoSourceSheet(context, title: title);
    if (source != null) await controller.capture(source, mode: mode);
  }

  Widget _history() => Obx(() {
    // Read everything here: the grid builds its cards lazily, after Obx has
    // stopped tracking what it depends on.
    final all = controller.items.toList();
    final visible = controller.visibleItems;
    final filter = controller.filter.value;

    if (all.isEmpty) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverList.list(
          children: [
            _sectionTitle('Recent'),
            const SizedBox(height: 12),
            _emptyState(),
          ],
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverList.list(
            children: [
              _sectionTitle(
                'Recent',
                trailing: all.length == 1 ? '1 item' : '${all.length} items',
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  _filterChip('All', null, all.length, filter),
                  _filterChip(
                    'Documents',
                    ProcessingType.document,
                    controller.countOf(ProcessingType.document),
                    filter,
                  ),
                  _filterChip(
                    'Faces',
                    ProcessingType.face,
                    controller.countOf(ProcessingType.face),
                    filter,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (visible.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Nothing here yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white38),
                  ),
                ),
            ],
          ),
          SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              childAspectRatio: 0.8,
            ),
            itemCount: visible.length,
            itemBuilder: (_, i) => _HistoryCard(
              item: visible[i],
              onTap: () => controller.openItem(visible[i].id),
              onLongPress: () => controller.confirmDelete(visible[i]),
            ),
          ),
        ],
      ),
    );
  });

  Widget _filterChip(
    String label,
    ProcessingType? type,
    int count,
    ProcessingType? current,
  ) {
    final selected = type == current;
    return ChoiceChip(
      label: Text('$label  $count'),
      selected: selected,
      onSelected: (_) => controller.setFilter(type),
      selectedColor: type == null ? Colors.white : _colorOf(type),
      backgroundColor: _surface,
      labelStyle: TextStyle(
        color: selected
            ? (type == null ? _background : Colors.white)
            : Colors.white70,
        fontWeight: FontWeight.w600,
      ),
      side: BorderSide.none,
      showCheckmark: false,
    );
  }

  Widget _emptyState() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
    decoration: BoxDecoration(
      color: _surface.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
    ),
    child: const Column(
      children: [
        Icon(Icons.photo_library_outlined, size: 40, color: Colors.white24),
        SizedBox(height: 12),
        Text(
          'No scans or protected photos yet',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white70,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Use Smart capture or a tool above to get started.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white38, fontSize: 13),
        ),
      ],
    ),
  );
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: _surface,
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 12,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.item,
    required this.onTap,
    required this.onLongPress,
  });

  final ProcessedItem item;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final color = _colorOf(item.type);
    final title =
        item.title ??
        (item.type == ProcessingType.face
            ? 'Faces protected'
            : 'Document Scan');

    return Material(
      color: _surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(
                    File(item.thumbnailPath),
                    fit: BoxFit.cover,
                    cacheWidth: 400,
                    errorBuilder: (_, _, _) => ColoredBox(
                      color: const Color(0xFF2D2D3D),
                      child: Icon(
                        _iconOf(item.type),
                        size: 40,
                        color: Colors.white24,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        _iconOf(item.type),
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Solid strip: readable on any picture.
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatWhen(item.createdAt),
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
