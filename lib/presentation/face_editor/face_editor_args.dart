import '../../domain/entities/face_region.dart';

/// What the processing screen hands to the face editor.
class FaceEditorArgs {
  const FaceEditorArgs({
    required this.id,
    required this.imagePath,
    required this.faces,
  });

  /// History item id; names every file of this result.
  final String id;

  /// The original photo, already copied into app storage.
  final String imagePath;

  final List<FaceRegion> faces;
}
