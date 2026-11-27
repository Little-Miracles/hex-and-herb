// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:html' as html;
import 'dart:js_util' as js_util;


/// Prints the page in a hidden frame inside the game's own page. The page is
/// inline (srcdoc), so no network request is made and no pop-up is opened.
class PrintService {
  PrintService._();

  /// True when the browser print dialog was asked to open.
  static Future<bool> print(String page) async {
    html.IFrameElement? frame;
    try {
      frame = html.IFrameElement()
        ..style.position = 'fixed'
        ..style.left = '-10000px'
        ..style.top = '0'
        ..style.width = '794px'
        ..style.height = '1123px'
        ..style.border = '0'
        ..srcdoc = page;
      final loaded = frame.onLoad.first;
      html.document.body!.append(frame);
      await loaded.timeout(const Duration(seconds: 5));
      // dart:html wraps an iframe's window as a cross-frame WindowBase that
      // has no print(), so the raw JS window is used (the srcdoc frame is
      // same-origin).
      final Object? win = js_util.getProperty<Object?>(frame, 'contentWindow');
      if (win == null) throw StateError('no print window');
      final target = frame;
      // Remove the frame when printing ends, or after a minute at the latest.
      js_util.callMethod<void>(win, 'addEventListener', [
        'afterprint',
        js_util.allowInterop((Object? _) => target.remove()),
      ]);
      Timer(const Duration(seconds: 60), target.remove);
      js_util.callMethod<void>(win, 'print', const []);
      return true;
    } catch (_) {
      frame?.remove();
      return false;
    }
  }
}
