/// Look applied to a flattened document page.
enum ScanFilter {
  /// Colors as photographed.
  original('Original'),

  /// Shadows and uneven lighting removed, paper made white, colors kept.
  magicColor('Magic Color'),

  /// Like [magicColor], in shades of gray.
  grayscale('Grayscale'),

  /// Pure black text on white, like a photocopy.
  blackWhite('B&W Scan');

  const ScanFilter(this.label);

  final String label;
}
