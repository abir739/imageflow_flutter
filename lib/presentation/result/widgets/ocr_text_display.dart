import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../common/show_message.dart';

/// The text of a scan, with a search box that highlights matches.
class OcrTextDisplay extends StatefulWidget {
  final String extractedText;

  const OcrTextDisplay({super.key, required this.extractedText});

  @override
  State<OcrTextDisplay> createState() => _OcrTextDisplayState();
}

class _OcrTextDisplayState extends State<OcrTextDisplay> {
  final _search = TextEditingController();

  String get extractedText => widget.extractedText;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _copyToClipboard(BuildContext context) {
    Clipboard.setData(ClipboardData(text: extractedText));
    showMessage(
      context,
      'Copied',
      'Text copied to clipboard',
      backgroundColor: const Color(0xFFEC4899),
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
                  onPressed: () => _copyToClipboard(context),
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
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search within text...',
                hintStyle: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                ),
                prefixIcon: const Icon(Icons.search, color: Color(0xFFEC4899)),
                suffixIcon: _search.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Colors.white),
                        onPressed: () => setState(_search.clear),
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

          const SizedBox(height: 16),

          // extracted text with highlighting
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: SelectableText.rich(
                TextSpan(children: _buildHighlightedText(_search.text)),
                style: const TextStyle(fontSize: 14, height: 1.5),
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
