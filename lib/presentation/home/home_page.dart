import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'home_controller.dart';

/// Temporary empty home screen to verify navigation and setup.
class HomePage extends GetView<HomeController> {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ImageFlow'),
        centerTitle: true,
      ),
      body: const Center(
        child: Text(
          'Home Screen (skeleton)',
          style: TextStyle(color: Colors.white),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // TODO: will open capture flow later.
          Get.snackbar(
            'Not implemented',
            'Capture flow will be added soon',
            snackPosition: SnackPosition.BOTTOM,
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

