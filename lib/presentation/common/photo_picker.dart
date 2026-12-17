import 'package:image_picker/image_picker.dart';

import '../../domain/entities/processing_type.dart';

/// Picks a photo from the camera or the gallery, sized for processing.
class PhotoPicker {
  final ImagePicker _picker = ImagePicker();

  /// Path of the chosen photo, or null if the user cancelled.
  Future<String?> pick(ImageSource source) async {
    final image = await _picker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1920,
      maxHeight: 1920,
    );
    return image?.path;
  }
}

/// Arguments for the processing screen. [mode] skips the automatic choice
/// between face and document.
Map<String, Object> processingArgs(String imagePath, {ProcessingType? mode}) =>
    {'imagePath': imagePath, 'mode': ?mode};
