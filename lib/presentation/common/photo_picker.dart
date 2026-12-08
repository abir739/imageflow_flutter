import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/entities/processing_type.dart';
import '../routes/app_routes.dart';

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

/// Replaces the current editor with a fresh analysis of a new photo, in the
/// same [mode]. Returns false (and stays put) if the user cancelled.
Future<bool> startOverWithNewPhoto(
  PhotoPicker picker,
  ImageSource source, {
  ProcessingType? mode,
}) async {
  final path = await picker.pick(source);
  if (path == null) return false;
  Get.offNamed(
    AppRoutes.processing,
    arguments: processingArgs(path, mode: mode),
  );
  return true;
}
