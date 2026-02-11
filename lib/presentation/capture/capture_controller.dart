import 'dart:io';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import '../routes/app_routes.dart';

// Controller for the Image Capture screen.

// Responsibilities:
// - Handle choosing camera vs gallery
// - Trigger camera/gallery plugins
// - Pass selected image to the processing flow
class CaptureController extends GetxController {
  final ImagePicker _picker = ImagePicker();

  // Pick image from camera.
  Future<void> pickFromCamera() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85, // Compress slightly for performance
        maxWidth: 1920,
        maxHeight: 1920,
      );

      if (image != null) {
        _navigateToProcessing(image.path);
      } else {
        // si User cancelled camera
        Get.back(); // Go back to home
      }
    } catch (e) {
      _handleError('Failed to capture image', e);
    }
  }

  // Pick image from gallery.
  Future<void> pickFromGallery() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1920,
        maxHeight: 1920,
      );

      if (image != null) {
        _navigateToProcessing(image.path);
      } else {
        // si User cancelled gallery picker
        Get.back(); // Go back to home
      }
    } catch (e) {
      _handleError('Failed to pick image', e);
    }
  }

  // Navigate to processing screen with selected image.
  void _navigateToProcessing(String imagePath) {
    // Verify file exists
    final file = File(imagePath);
    if (!file.existsSync()) {
      Get.snackbar(
        'Error',
        'Selected image not found',
        snackPosition: SnackPosition.BOTTOM,
      );
      Get.back(); // Go back to home
      return;
    }

    // Navigate to processing screen with image path
    Get.offNamed(
      AppRoutes.processing,
      arguments: {'imagePath': imagePath},
    );
  }

  // Handle errors with user-friendly messages.
  void _handleError(String message, Object error) {
    // Log error for debugging
    print('CaptureController Error: $error');

    // Show user-friendly message
    Get.snackbar(
      'Error',
      message,
      snackPosition: SnackPosition.BOTTOM,
    );

    // Go back to home
    Get.back();
  }
}