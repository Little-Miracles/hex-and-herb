// Runs a widget test body while letting the failed web-font loads of the test
// environment pass silently (google_fonts cannot download fonts in tests, and
// reports it as an unhandled async error once real time passes). Any other
// error still fails the test.
import 'dart:async';

Future<void> quietFonts(Future<void> Function() body) async {
  Object? failure;
  StackTrace? trace;
  await runZonedGuarded<Future<void>>(() async {
    try {
      await body();
    } catch (e, s) {
      failure = e;
      trace = s;
    }
  }, (e, s) {
    if (e.toString().contains('allowRuntimeFetching')) return;
    failure ??= e;
    trace ??= s;
  });
  if (failure != null) Error.throwWithStackTrace(failure!, trace!);
}
