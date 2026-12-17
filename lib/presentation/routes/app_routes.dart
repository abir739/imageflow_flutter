abstract class AppRoutes {
  static const String home = '/';
  static const String processing = '/processing';
  static const String documentEditor = '/document-editor';
  static const String faceEditor = '/face-editor';
  static const String result = '/result';
  static const String historyDetail = '/history-detail';

  /// Locations of the screens that show one history item.
  static String resultOf(String itemId) => _withItem(result, itemId);
  static String historyDetailOf(String itemId) =>
      _withItem(historyDetail, itemId);

  static String _withItem(String path, String itemId) =>
      Uri(path: path, queryParameters: {'itemId': itemId}).toString();
}
