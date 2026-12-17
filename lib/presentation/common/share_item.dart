import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/logger.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/entities/processing_type.dart';
import 'show_message.dart';

/// Opens the system share sheet with the item's result file (the protected
/// image or the PDF). Saved results carry no EXIF, so no location leaves the
/// phone this way.
Future<void> shareItem(BuildContext context, ProcessedItem item) async {
  final isPdf = item.type == ProcessingType.document;
  try {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            item.outputPath,
            mimeType: isPdf ? 'application/pdf' : 'image/jpeg',
          ),
        ],
        title: item.title,
      ),
    );
  } catch (e, st) {
    logDebug('Share failed', error: e, stackTrace: st);
    if (!context.mounted) return;
    showMessage(context, 'Share failed', 'Could not open the share sheet.');
  }
}
