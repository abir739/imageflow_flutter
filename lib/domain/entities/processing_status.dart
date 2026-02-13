// Current status of image processing
enum ProcessingStatus {
  idle,
  detectingContentType,
  detectingFaces,
  croppingFaces,
  applyingFilters,
  detectingDocumentEdges,
  applyingPerspectiveCorrection,
  enhancingContrast,
  generatingPdf,
  extractingText,
  savingResult,
  completed,
  error,
}

extension ProcessingStatusExtension on ProcessingStatus {
  // Get user-friendly description for each status
  String get description {
    switch (this) {
      case ProcessingStatus.idle:
        return 'Ready to process...';
      case ProcessingStatus.detectingContentType:
        return 'Analyzing image...';
      case ProcessingStatus.detectingFaces:
        return 'Detecting faces...';
      case ProcessingStatus.croppingFaces:
        return 'Cropping faces...';
      case ProcessingStatus.applyingFilters:
        return 'Applying filters...';
      case ProcessingStatus.detectingDocumentEdges:
        return 'Detecting document edges...';
      case ProcessingStatus.applyingPerspectiveCorrection:
        return 'Correcting perspective...';
      case ProcessingStatus.enhancingContrast:
        return 'Enhancing contrast...';
      case ProcessingStatus.generatingPdf:
        return 'Generating PDF...';
      case ProcessingStatus.extractingText:
        return 'Extracting text...';
      case ProcessingStatus.savingResult:
        return 'Saving result...';
      case ProcessingStatus.completed:
        return 'Processing complete!';
      case ProcessingStatus.error:
        return 'Processing failed';
    }
  }
}