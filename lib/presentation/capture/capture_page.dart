import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'capture_controller.dart';

/// Skeleton screen for choosing image source (camera / gallery).
class CapturePage extends GetView<CaptureController> {
  const CapturePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Capture'),
        centerTitle: true,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Text(
              'Capture Screen (skeleton)',
              style: TextStyle(color: Colors.white),
            ),
            SizedBox(height: 16),
            Text(
              'Here we will show camera / gallery options.',
              style: TextStyle(color: Colors.white70),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

