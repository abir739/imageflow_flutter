/// Current step of the processing pipeline. Each value matches work that
/// actually runs, so the progress screen never shows a step that doesn't happen.
enum ProcessingStatus {
  idle,
  analyzingImage,
  applyingFaceFilter,
  enhancingDocument,
  generatingPdf,
  savingResult,
  completed,
  error,
}

extension ProcessingStatusExtension on ProcessingStatus {
  /// User-facing description of the step.
  String get description {
    switch (this) {
      case ProcessingStatus.idle:
        return 'Ready to process...';
      case ProcessingStatus.analyzingImage:
        return 'Detecting faces and text...';
      case ProcessingStatus.applyingFaceFilter:
        return 'Applying B&W filter to faces...';
      case ProcessingStatus.enhancingDocument:
        return 'Cropping and enhancing document...';
      case ProcessingStatus.generatingPdf:
        return 'Generating PDF...';
      case ProcessingStatus.savingResult:
        return 'Saving result...';
      case ProcessingStatus.completed:
        return 'Processing complete!';
      case ProcessingStatus.error:
        return 'Processing failed';
    }
  }
}
