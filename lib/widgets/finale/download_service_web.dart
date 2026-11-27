// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;

/// Saves a picture to the player's device with a hidden `<a download>` link.
/// The picture comes from the app itself (a data URL), so no network request
/// is made and no pop-up is opened.
class DownloadService {
  DownloadService._();

  /// True when the browser was asked to download [fileName].
  static Future<bool> save(String fileName, String dataUrl) async {
    String? blobUrl;
    html.AnchorElement? link;
    try {
      final comma = dataUrl.indexOf(',');
      if (!dataUrl.startsWith('data:') || comma < 0) return false;
      final mime = dataUrl.substring(5, comma).split(';').first;
      final bytes = base64Decode(dataUrl.substring(comma + 1));
      // A blob link also works for big pictures, where a long data link may
      // be refused by the browser.
      blobUrl = html.Url.createObjectUrlFromBlob(
          html.Blob([bytes], mime.isEmpty ? 'image/png' : mime));
      link = html.AnchorElement(href: blobUrl)
        ..download = fileName
        ..style.display = 'none';
      html.document.body!.append(link);
      link.click();
      // A short pause so several files in a row are not merged by the browser.
      await Future<void>.delayed(const Duration(milliseconds: 250));
      return true;
    } catch (_) {
      return false;
    } finally {
      link?.remove();
      final url = blobUrl;
      if (url != null) {
        Timer(const Duration(seconds: 30), () => html.Url.revokeObjectUrl(url));
      }
    }
  }
}
