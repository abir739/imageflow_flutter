/// What is done to the selected faces.
enum FaceEffect {
  /// Strong blur: hides identity, keeps the photo natural.
  blur('Blur', 'blurred', protectsIdentity: true),

  /// Large blocks: hides identity, clearly intentional.
  pixelate('Pixelate', 'pixelated', protectsIdentity: true),

  /// Black & white face on a color photo: an artistic effect.
  blackWhite('B&W', 'in B&W', protectsIdentity: false);

  const FaceEffect(
    this.label,
    this.pastTense, {
    required this.protectsIdentity,
  });

  final String label;

  /// For titles such as "2 faces blurred".
  final String pastTense;

  /// Privacy effects cover a slightly larger area so no edge of the face
  /// (hairline, jaw, ears) stays recognizable.
  final bool protectsIdentity;

  /// How much the face shape is grown before the effect is applied.
  double get coverage => protectsIdentity ? 1.2 : 1.0;
}
