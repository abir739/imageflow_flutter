import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/entities/processing_type.dart';
import 'home_controller.dart';

// Home screen displaying history of processed images.
class HomePage extends GetView<HomeController> {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050816),
      appBar: AppBar(
        backgroundColor: const Color(0xFF050816),
        elevation: 0,
        title: const Text(
          'ImageFlow',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: false,
      ),
      body: Obx(() {
        // Show empty state if no items
        if (controller.items.isEmpty) {
          return _buildEmptyState();
        }

        // Show grid of history items
        return _buildHistoryGrid();
      }),
      floatingActionButton: FloatingActionButton(
        onPressed: controller.navigateToCapture,
        backgroundColor: const Color(0xFFEC4899),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  // Empty state when no history exists.
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.image_outlined,
            size: 80,
            color: Colors.white.withOpacity(0.3),
          ),
          const SizedBox(height: 16),
          Text(
            'No processed images yet',
            style: TextStyle(
              color: Colors.white.withOpacity(0.6),
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap + to get started',
            style: TextStyle(
              color: Colors.white.withOpacity(0.4),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  // Grid layout of processed items.
  Widget _buildHistoryGrid() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: GridView.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 0.85,
        ),
        itemCount: controller.items.length,
        itemBuilder: (context, index) {
          final item = controller.items[index];
          return _HistoryCard(
            item: item,
            onTap: () => controller.navigateToDetail(item.id),
            onDelete: () => controller.deleteItem(item.id),
          );
        },
      ),
    );
  }
}

// Individual history card widget.
class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.item,
    required this.onTap,
    required this.onDelete,
  });

  final ProcessedItem item;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: () => _showDeleteDialog(context),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E2E),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.white.withOpacity(0.1),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thumbnail image
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(12),
                ),
                child: _buildThumbnail(),
              ),
            ),

            // Info section
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Processing type badge
                  _buildTypeBadge(),
                  const SizedBox(height: 8),

                  // Date
                  Text(
                    _formatDate(item.createdAt),
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.6),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Build thumbnail image with fallback.
  Widget _buildThumbnail() {
    return Image.file(
      File(item.thumbnailPath),
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        // Fallback if image doesn't exist
        return Container(
          color: const Color(0xFF2D2D3D),
          child: Icon(
            item.type == ProcessingType.face
                ? Icons.face
                : Icons.description,
            size: 48,
            color: Colors.white.withOpacity(0.3),
          ),
        );
      },
    );
  }

  // Build processing type badge.
  Widget _buildTypeBadge() {
    final isFace = item.type == ProcessingType.face;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isFace
            ? const Color(0xFFEC4899).withOpacity(0.2)
            : const Color(0xFF8B5CF6).withOpacity(0.2),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isFace ? Icons.face : Icons.description,
            size: 14,
            color: isFace ? const Color(0xFFEC4899) : const Color(0xFF8B5CF6),
          ),
          const SizedBox(width: 4),
          Text(
            isFace ? 'Face Processed' : 'Document Scan',
            style: TextStyle(
              color: isFace
                  ? const Color(0xFFEC4899)
                  : const Color(0xFF8B5CF6),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // Format date for display.
  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'Today';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return DateFormat('MMM d, y').format(date);
    }
  }

  /// Show delete confirmation dialog.
  void _showDeleteDialog(BuildContext context) {
    Get.dialog(
      AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: const Text(
          'Delete Item',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Are you sure you want to delete this item?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Get.back();
              onDelete();
            },
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}