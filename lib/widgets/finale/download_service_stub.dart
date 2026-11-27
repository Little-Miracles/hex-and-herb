/// Saving a file outside the web: not available, so the screen shows its
/// "save unavailable" message.
class DownloadService {
  DownloadService._();

  /// Always false here (tests and non-web builds).
  static Future<bool> save(String fileName, String dataUrl) async => false;
}
