/// A processing failure with a message that can be shown to the user as is.
class ProcessingException implements Exception {
  const ProcessingException(this.userMessage);

  const ProcessingException.unreadableImage()
    : userMessage = 'Could not read the image file. Please try another image.';

  const ProcessingException.noFaces()
    : userMessage = 'No faces found in the image. Please try another photo.';

  const ProcessingException.nothingDetected()
    : userMessage =
          'No face or text was found in this image. Try a clearer photo.';

  final String userMessage;

  @override
  String toString() => 'ProcessingException: $userMessage';
}
