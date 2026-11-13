import 'dart:async';

/// Hands a screen's exit result to the crossroads when a road screen replaces
/// itself with another one (the Yaga road with the hut, the Wizard's road with
/// the laboratory).
///
/// `Navigator.pushReplacementNamed` completes the future of the replaced route
/// at once with `null`; the result the new screen pops later goes only to the
/// future that call returns. The road screen passes that future to
/// [handOver]; the crossroads asks [settle] after its own route completed and
/// gets the real result when the new screen is closed.
class ExitRelay {
  const ExitRelay._();

  static Future<Object?>? _pending;

  /// The crossroads is about to open a route: forget any older hand-over.
  static void clear() => _pending = null;

  /// A road screen replaced itself: [next] completes with what the new screen
  /// pops. Call it in the same turn as the replacement.
  static void handOver(Future<Object?> next) => _pending = next;

  /// [result] is what the crossroads' own route completed with. When a road
  /// screen handed over, waits for the screen that took its place.
  static Future<Object?> settle(Object? result) async {
    final next = _pending;
    _pending = null;
    if (next == null) return result;
    try {
      return await next;
    } catch (_) {
      return null;
    }
  }
}
