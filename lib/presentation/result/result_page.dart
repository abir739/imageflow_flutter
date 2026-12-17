import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/entities/processing_type.dart';
import '../common/share_item.dart';
import 'result_controller.dart';
import 'widgets/ocr_text_display.dart';

class ResultPage extends GetView<ResultController> {
  const ResultPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050816),
      appBar: AppBar(
        backgroundColor: const Color(0xFF050816),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: controller.done,
        ),
        title: Obx(() {
          final item = controller.item.value;
          if (item == null) return const SizedBox.shrink();

          return Text(
            item.type == ProcessingType.face
                ? 'Faces protected'
                : 'PDF Created',
            style: const TextStyle(color: Colors.white),
          );
        }),
        centerTitle: true,
        actions: [
          Obx(() {
            final item = controller.item.value;
            if (item == null) return const SizedBox.shrink();
            return IconButton(
              tooltip: 'Share',
              icon: const Icon(Icons.share_outlined, color: Colors.white),
              onPressed: () => shareItem(context, item),
            );
          }),
        ],
      ),
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFFEC4899)),
            );
          }

          if (controller.item.value == null) {
            return _buildErrorState();
          }

          final item = controller.item.value!;

          // Show appropriate result based on type
          return item.type == ProcessingType.face
              ? _buildFaceResult(item)
              : _buildDocumentResult(item);
        }),
      ),
    );
  }

  // Face processing result + before/after comparison
  Widget _buildFaceResult(ProcessedItem item) {
    return Column(
      children: [
        // Before/After toggle
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Expanded(
                child: _ToggleButton(
                  label: 'Before',
                  sublabel: 'Original',
                  isSelected: controller.showBefore.value,
                  onTap: () {
                    if (!controller.showBefore.value) {
                      controller.toggleView();
                    }
                  },
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _ToggleButton(
                  label: 'After',
                  sublabel: 'Protected',
                  isSelected: !controller.showBefore.value,
                  onTap: () {
                    if (controller.showBefore.value) {
                      controller.toggleView();
                    }
                  },
                ),
              ),
            ],
          ),
        ),

        // Image display
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Obx(() {
                  final imagePath = controller.showBefore.value
                      ? item.originalPath
                      : item.outputPath;

                  return Image.file(File(imagePath), fit: BoxFit.contain);
                }),
              ),
            ),
          ),
        ),

        Padding(
          padding: const EdgeInsets.all(24.0),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: controller.done,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEC4899),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Done',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // document processing + PDF preview + OCR Text
  Widget _buildDocumentResult(ProcessedItem item) {
    return SingleChildScrollView(
      child: Column(
        children: [
          // PDF icon and info
          SizedBox(
            height: 400,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEC4899).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFFEC4899).withValues(alpha: 0.3),
                        width: 2,
                      ),
                    ),
                    child: const Icon(
                      Icons.picture_as_pdf,
                      size: 80,
                      color: Color(0xFFEC4899),
                    ),
                  ),

                  const SizedBox(height: 24),
                  Text(
                    item.title ?? 'Document Scan',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  // File info
                  if (item.fileSizeBytes != null)
                    Text(
                      '${(item.fileSizeBytes! / 1024).toStringAsFixed(1)} KB',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 14,
                      ),
                    ),
                ],
              ),
            ),
          ),

          // OCR Text Display Section
          if (item.hasExtractedText)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  const Text(
                    'Extracted Text',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 300,
                    child: OcrTextDisplay(extractedText: item.extractedText!),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),

          // Buttons
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              children: [
                // Open PDF button
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: controller.openPDF,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: const BorderSide(color: Color(0xFFEC4899)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Open PDF',
                      style: TextStyle(
                        color: Color(0xFFEC4899),
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: controller.done,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEC4899),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Done',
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
          ),
        ],
      ),
    );
  }

  // Error state
  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 80,
              color: Colors.red.withValues(alpha: 0.8),
            ),
            const SizedBox(height: 24),
            const Text(
              'Failed to Load Result',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              controller.errorMessage.value,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: controller.done,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEC4899),
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
              ),
              child: const Text('Go Back'),
            ),
          ],
        ),
      ),
    );
  }
}

// Toggle button for before/after selection
class _ToggleButton extends StatelessWidget {
  const _ToggleButton({
    required this.label,
    required this.sublabel,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final String sublabel;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFFEC4899).withValues(alpha: 0.2)
              : const Color(0xFF1E1E2E),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? const Color(0xFFEC4899)
                : Colors.white.withValues(alpha: 0.1),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                color: isSelected ? const Color(0xFFEC4899) : Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              sublabel,
              style: TextStyle(
                color: isSelected
                    ? const Color(0xFFEC4899).withValues(alpha: 0.8)
                    : Colors.white.withValues(alpha: 0.6),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
