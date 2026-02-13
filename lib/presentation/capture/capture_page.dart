// Capture Modal for choosing image source (camera / gallery)
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'capture_controller.dart';

class CapturePage extends GetView<CaptureController> {
  const CapturePage({super.key});

  @override
  Widget build(BuildContext context) {

    // Show bottom sheet when page opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showSourcePicker(context);
    });

    return const Scaffold(
      backgroundColor: Colors.transparent,
    );
  }

  // Show bottom sheet with camera/gallery options.
  void _showSourcePicker(BuildContext context) {
    Get.bottomSheet(
      SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0xFF1E1E2E),
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(20),
            ),
          ),
           padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Title
              const Text(
                'Choose Source',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),
        
              // Camera option
              _SourceOption(
                icon: Icons.camera_alt,
                label: 'Camera',
                onTap: () {
                  Get.back(); // Close bottom sheet
                  controller.pickFromCamera();
                },
              ),
        
              const SizedBox(height: 16),
        
              // Gallery option
              _SourceOption(
                icon: Icons.photo_library,
                label: 'Gallery',
                onTap: () {
                  Get.back(); // Close bottom sheet
                  controller.pickFromGallery();
                },
              ),
        
              const SizedBox(height: 16),
        
              // Cancel button
              TextButton(
                onPressed: () {
                  Get.back(); // Close bottom sheet
                  Get.back(); // Go back to home
                },
                 style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      isDismissible: true,
      enableDrag: true,
      isScrollControlled: true,
    ).then((_) {
      // If user dismisses sheet without selecting, go back to home
      if (Get.currentRoute == '/capture') {
        Get.back();
      }
    });
  }
}

/// Individual source option widget.
class _SourceOption extends StatelessWidget {
  const _SourceOption({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF2D2D3D),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.white.withOpacity(0.1),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEC4899).withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: const Color(0xFFEC4899),
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Icon(
              Icons.arrow_forward_ios,
              color: Colors.white.withOpacity(0.4),
              size: 16,
            ),
          ],
        ),
      ),
    );
  }
}

