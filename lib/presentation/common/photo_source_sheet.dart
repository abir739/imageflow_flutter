import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

const _surface = Color(0xFF1E1E2E);

/// Asks for the camera or the gallery. Null means the user closed the sheet.
Future<ImageSource?> showPhotoSourceSheet(
  BuildContext context, {
  String? title,
}) {
  Widget option(
    BuildContext context,
    ImageSource source,
    IconData icon,
    String label,
  ) => ListTile(
    leading: Icon(icon, color: Colors.white),
    title: Text(label, style: const TextStyle(color: Colors.white)),
    onTap: () => Navigator.pop(context, source),
  );

  return showModalBottomSheet<ImageSource>(
    context: context,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            option(
              context,
              ImageSource.camera,
              Icons.photo_camera_outlined,
              'Take a photo',
            ),
            option(
              context,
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
}
