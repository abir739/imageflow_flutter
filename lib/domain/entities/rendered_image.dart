/// An image written to disk, with its pixel size.
class RenderedImage {
  const RenderedImage({
    required this.path,
    required this.width,
    required this.height,
  });

  final String path;
  final int width;
  final int height;
}
