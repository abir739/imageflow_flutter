/// Files written by one processing step.
class ProcessedImage {
  const ProcessedImage({required this.outputPath, required this.thumbnailPath});

  final String outputPath;
  final String thumbnailPath;
}
