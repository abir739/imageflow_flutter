import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../domain/entities/processing_status.dart';
import '../routes/app_routes.dart';
import '../routes/pop_or_home.dart';
import 'processing_cubit.dart';

class ProcessingPage extends StatelessWidget {
  const ProcessingPage({super.key});

  /// Opens the editor once processing is done, or shows what went wrong.
  void _onChange(BuildContext context, ProcessingState state) {
    if (state.faceEditor case final args?) {
      context.pushReplacement(AppRoutes.faceEditor, extra: args);
    } else if (state.documentEditor case final args?) {
      context.pushReplacement(AppRoutes.documentEditor, extra: args);
    } else {
      state.notice?.show(context, backgroundColor: const Color(0xFFEC4899));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProcessingCubit, ProcessingState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: _onChange,
      // Back navigation is blocked while processing, allowed once it failed.
      builder: (context, state) => PopScope(
        canPop: state.status == ProcessingStatus.error,
        child: Scaffold(
          backgroundColor: const Color(0xFF050816),
          appBar: AppBar(
            backgroundColor: const Color(0xFF050816),
            elevation: 0,
            title: const Text(
              'Processing',
              style: TextStyle(color: Colors.white),
            ),
            centerTitle: true,
            automaticallyImplyLeading: false,
          ),
          body: SafeArea(
            child: state.status == ProcessingStatus.error
                ? _buildErrorState(context, state.errorMessage)
                : _buildProcessingState(state),
          ),
        ),
      ),
    );
  }

  // Processing state with progress indicator
  Widget _buildProcessingState(ProcessingState state) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Image preview
          if (state.imagePath.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(32.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.1),
                      width: 2,
                    ),
                  ),
                  child: Image.file(
                    File(state.imagePath),
                    width: 200,
                    height: 200,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        width: 200,
                        height: 200,
                        color: const Color(0xFF1E1E2E),
                        child: const Icon(
                          Icons.image_not_supported,
                          color: Colors.white54,
                          size: 48,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),

          const SizedBox(height: 32),

          // animated progress indicator
          const SizedBox(
            width: 60,
            height: 60,
            child: CircularProgressIndicator(
              strokeWidth: 4,
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFEC4899)),
            ),
          ),

          const SizedBox(height: 24),

          // Status text
          Text(
            state.status.description,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),

          const SizedBox(height: 8),
          Text(
            'Please wait...',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 14,
            ),
          ),
        ],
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
              'Processing Failed',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),

            // Error message with better visibility
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E2E),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.red.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: Text(
                errorMessage,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
            ),

            const SizedBox(height: 32),

            // Go Back button - Fixed
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => context.popOrHome(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFEC4899),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Go Back',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
