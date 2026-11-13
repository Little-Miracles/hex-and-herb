/// Printing outside the web: not available, so the book shows the message.
class PrintService {
  PrintService._();

  /// Always false here (tests and non-web builds).
  static Future<bool> print(String html) async => false;
}
