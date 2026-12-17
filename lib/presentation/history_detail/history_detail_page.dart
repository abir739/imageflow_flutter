import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/entities/processing_type.dart';
import '../common/share_item.dart';
import '../routes/pop_or_home.dart';
import 'history_detail_cubit.dart';

class HistoryDetailPage extends StatelessWidget {
  const HistoryDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<HistoryDetailCubit, HistoryDetailState>(
      listenWhen: (previous, current) => previous.notice != current.notice,
      listener: (context, state) {
        if (state.isDeleted) context.popOrHome();
        state.notice?.show(context);
      },
      builder: (context, state) {
        final item = state.item;
        return Scaffold(
          backgroundColor: const Color(0xFF050816),
          appBar: AppBar(
            backgroundColor: const Color(0xFF050816),
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => context.popOrHome(),
            ),
            title: Text(
              item?.title ?? 'Details',
              style: const TextStyle(color: Colors.white),
            ),
            centerTitle: true,
            actions: [
              if (item != null)
                IconButton(
                  tooltip: 'Share',
                  icon: const Icon(Icons.share_outlined, color: Colors.white),
                  onPressed: () => shareItem(context, item),
                ),
              // delete button
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.white),
                onPressed: () => _confirmDelete(context),
              ),
            ],
          ),
          body: _body(context, state),
        );
      },
    );
  }

  Widget _body(BuildContext context, HistoryDetailState state) {
    if (state.isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFEC4899)),
      );
    }

    final item = state.item;
    if (item == null) return _buildErrorState(context, state.errorMessage);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // content image or pdf
          _buildMainContent(item),

          const SizedBox(height: 24),

          // metadata section
          _buildMetadataSection(item),

          const SizedBox(height: 24),

          // actions section
          if (item.type == ProcessingType.document)
            _buildActionsSection(context),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final cubit = context.read<HistoryDetailCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: const Text('Delete Item', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Are you sure you want to delete this item?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await cubit.deleteItem();
  }

  //content : image or pdf icon
  Widget _buildMainContent(ProcessedItem item) {
    if (item.type == ProcessingType.face) {
      // show processed image
      return Padding(
        padding: const EdgeInsets.all(24.0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.file(File(item.outputPath), fit: BoxFit.contain),
        ),
      );
    } else {
      // show pdf icon
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(48.0),
          child: Container(
            padding: const EdgeInsets.all(48),
            decoration: BoxDecoration(
              color: const Color(0xFFEC4899).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFFEC4899).withValues(alpha: 0.3),
                width: 2,
              ),
            ),
            child: const Icon(
              Icons.picture_as_pdf,
              size: 100,
              color: Color(0xFFEC4899),
            ),
          ),
        ),
      );
    }
  }

  // metadata section + details
  Widget _buildMetadataSection(ProcessedItem item) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E2E),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.1),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Details',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),

            // Processing type
            _MetadataRow(
              icon: Icons.category_outlined,
              label: 'Type',
              value: item.type == ProcessingType.face
                  ? 'Face Processing'
                  : 'Document Scan',
            ),

            const SizedBox(height: 12),

            // Date
            _MetadataRow(
              icon: Icons.calendar_today_outlined,
              label: 'Date',
              value: DateFormat('MMM d, y • h:mm a').format(item.createdAt),
            ),

            const SizedBox(height: 12),

            // file size
            _MetadataRow(
              icon: Icons.storage_outlined,
              label: 'Size',
              value: _fileSize(item.fileSizeBytes),
            ),
          ],
        ),
      ),
    );
  }

  String _fileSize(int? bytes) {
    if (bytes == null) return 'Unknown';
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    return kb < 1024
        ? '${kb.toStringAsFixed(1)} KB'
        : '${(kb / 1024).toStringAsFixed(1)} MB';
  }

  // actions for documents
  Widget _buildActionsSection(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: ElevatedButton.icon(
        onPressed: context.read<HistoryDetailCubit>().openPdf,
        icon: const Icon(Icons.open_in_new, color: Colors.white),
        label: const Text(
          'Open in PDF Viewer',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFEC4899),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  // error state
  Widget _buildErrorState(BuildContext context, String errorMessage) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 80,
              color: Colors.red.withValues(alpha: 0.8),
            ),
            const SizedBox(height: 24),
            const Text(
              'Item Not Found',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              errorMessage,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () => context.popOrHome(),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEC4899),
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
              ),
              child: const Text('Go Back'),
            ),
          ],
        ),
      ),
    );
  }
}

// metadata row widget
class _MetadataRow extends StatelessWidget {
  const _MetadataRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: const Color(0xFFEC4899)),
        const SizedBox(width: 12),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 14,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
