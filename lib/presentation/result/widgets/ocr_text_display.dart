import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

// controller for OCR text widget
class OcrTextController extends GetxController {
  final searchController = TextEditingController();
  final searchQuery = ''.obs;

  void updateSearch(String value) {
    searchQuery.value = value;
  }

  void clearSearch() {
    searchController.clear();
    searchQuery.value = '';
  }

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }
}

class OcrTextDisplay extends StatelessWidget {
  final String extractedText;

  const OcrTextDisplay({super.key, required this.extractedText});

  void _copyToClipboard() {
    Clipboard.setData(ClipboardData(text: extractedText));
    Get.snackbar(
      'Copied',
      'Text copied to clipboard',
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 2),
      backgroundColor: const Color(0xFFEC4899),
      colorText: Colors.white,
    );
  }

  List<TextSpan> _buildHighlightedText(String searchQuery) {
    if (searchQuery.isEmpty) {
      return [
        TextSpan(
          text: extractedText,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            height: 1.5,
          ),
        ),
      ];
    }

    final List<TextSpan> spans = [];
    final text = extractedText;
    final query = searchQuery.toLowerCase();
    int lastIndex = 0;

    for (int i = 0; i < text.length; i++) {
      if (text.substring(i).toLowerCase().startsWith(query)) {
        // add text before match
        if (i > lastIndex) {
          spans.add(
            TextSpan(
              text: text.substring(lastIndex, i),
              style: const TextStyle(color: Colors.white),
            ),
          );
        }

        // add highlighted match
        spans.add(
          TextSpan(
            text: text.substring(i, i + query.length),
            style: const TextStyle(
              color: Colors.black,
              backgroundColor: Color(0xFFEC4899),
              fontWeight: FontWeight.bold,
            ),
          ),
        );

        lastIndex = i + query.length;
      }
    }

    // add remaining text
    if (lastIndex < text.length) {
      spans.add(
        TextSpan(
          text: text.substring(lastIndex),
          style: const TextStyle(color: Colors.white),
        ),
      );
    }

    return spans;
  }

  @override
  Widget build(BuildContext context) {
    // Create controller locally
    final controller = Get.put(OcrTextController(), tag: extractedText);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF050816),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.1),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                const Icon(
                  Icons.text_fields,
                  color: Color(0xFFEC4899),
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Extracted Text',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: _copyToClipboard,
                  icon: const Icon(Icons.copy),
                  color: const Color(0xFFEC4899),
                  tooltip: 'Copy to clipboard',
                ),
              ],
            ),
          ),

          // Search bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Obx(
              () => TextField(
                controller: controller.searchController,
                onChanged: controller.updateSearch,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Search within text...',
                  hintStyle: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5),
                  ),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: Color(0xFFEC4899),
                  ),
                  suffixIcon: controller.searchQuery.value.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, color: Colors.white),
                          onPressed: controller.clearSearch,
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.05),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // extracted text with highlighting
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Obx(
                () => SelectableText.rich(
                  TextSpan(
                    children: _buildHighlightedText(
                      controller.searchQuery.value,
                    ),
                  ),
                  style: const TextStyle(fontSize: 14, height: 1.5),
                ),
              ),
            ),
          ),

          // Character count
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              '${extractedText.length} characters',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.5),
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
