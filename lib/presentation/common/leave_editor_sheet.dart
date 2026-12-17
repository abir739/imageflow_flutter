import 'package:flutter/material.dart';

/// What the user chose when leaving an editor before saving.
enum LeaveChoice { save, retake, choosePhoto, discard }

const _surface = Color(0xFF1E1E2E);
const _accent = Color(0xFFEC4899);

/// Asks what to do with an unsaved edit. Null means "keep editing".
/// [canSave] hides the save option when there is nothing to save yet.
Future<LeaveChoice?> showLeaveEditorSheet(
  BuildContext context, {
  required bool canSave,
  String message = "This photo hasn't been saved yet.",
}) {
  Widget option(
    BuildContext context,
    LeaveChoice choice,
    IconData icon,
    String label, {
    Color color = Colors.white,
  }) => ListTile(
    leading: Icon(icon, color: color),
    title: Text(label, style: TextStyle(color: color)),
    onTap: () => Navigator.pop(context, choice),
  );

  return showModalBottomSheet<LeaveChoice>(
    context: context,
    builder: (context) => SafeArea(
      // Scrolls on short screens (landscape, large text).
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 8, 24, 4),
                child: Text(
                  'Leave without saving?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  message,
                  style: const TextStyle(color: Colors.white60),
                ),
              ),
              if (canSave)
                option(
                  context,
                  LeaveChoice.save,
                  Icons.check_circle_outline,
                  'Save',
                  color: _accent,
                ),
              option(
                context,
                LeaveChoice.retake,
                Icons.photo_camera_outlined,
                'Retake photo',
              ),
              option(
                context,
                LeaveChoice.choosePhoto,
                Icons.photo_library_outlined,
                'Choose another photo',
              ),
              option(
                context,
                LeaveChoice.discard,
                Icons.delete_outline,
                'Discard',
                color: Colors.redAccent,
              ),
              ListTile(
                leading: const Icon(Icons.edit_outlined, color: Colors.white70),
                title: const Text(
                  'Keep editing',
                  style: TextStyle(color: Colors.white70),
                ),
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    ),
    isScrollControlled: true,
    backgroundColor: _surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
  );
}
