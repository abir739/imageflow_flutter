import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'history_detail_controller.dart';

/// Skeleton screen for viewing a single history item in detail.
class HistoryDetailPage extends GetView<HistoryDetailController> {
  const HistoryDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('History Detail'),
        centerTitle: true,
      ),
      body: const Center(
        child: Text(
          'History Detail Screen (skeleton)',
          style: TextStyle(color: Colors.white),
        ),
      ),
    );
  }
}

