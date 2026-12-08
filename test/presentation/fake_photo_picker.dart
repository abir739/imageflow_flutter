import 'package:image_flow/presentation/common/photo_picker.dart';
import 'package:image_picker/image_picker.dart';

/// Returns [next] (null = the user cancelled) and records each request.
class FakePhotoPicker implements PhotoPicker {
  String? next;
  final requests = <ImageSource>[];

  @override
  Future<String?> pick(ImageSource source) async {
    requests.add(source);
    return next;
  }
}
