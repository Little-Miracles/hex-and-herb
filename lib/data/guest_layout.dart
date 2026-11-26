import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import '../game/frame_cache.dart';
import '../widgets/cover_frames.dart';
import 'scene_data.dart';

/// Width / height of Vodyanoy's frames (562 x 640).
const double kVodyanoyAspect = 562 / 640;

const String kVodyanoyDir = 'assets/images/guests';

/// Fallback pictures (a frame that fails to load shows the shiver picture).
const String kVodyanoyShiver = '$kVodyanoyDir/vodyanoy_shiver.webp';
const String kVodyanoySide = '$kVodyanoyDir/vodyanoy_side.webp';
const String kVodyanoyAsk = '$kVodyanoyDir/vodyanoy_ask.webp';

/// The 3D turn and shiver: `vodyanoy_turn_01` ... `vodyanoy_turn_40`, 8 fps.
const int kVodyanoyFrameCount = 40;
const double kVodyanoyFps = 8;
final List<String> kVodyanoyTurnFrames =
    numberedFrames(kVodyanoyDir, 'vodyanoy_turn', kVodyanoyFrameCount);

/// His goodbye (warms up, a mug appears, he waves, turns round):
/// `vodyanoy_bye_01` ... `vodyanoy_bye_79` in [kVodyanoyDir], 12 fps, cut from
/// two Kling clips (26 Nov). While the count is 0 the still
/// [kVodyanoyHappyBack] walks away instead.
const int kVodyanoyByeFrameCount = 79;
const double kVodyanoyByeFps = 12;
final List<String> kVodyanoyByeFrames =
    numberedFrames(kVodyanoyDir, 'vodyanoy_bye', kVodyanoyByeFrameCount);

/// The goodbye frames are larger than the turn frames (631 x 941 against
/// 562 x 640) at the same scale, so the waving hand, the steam and the tail
/// fit. This is where the turn-frame box sits inside a goodbye frame, in
/// fractions of the goodbye frame: left, top, width, height.
const Rect kVodyanoyByeTurnBox =
    Rect.fromLTWH(52.6 / 631, 174.1 / 941, 562 / 631, 640 / 941);

/// Fallback goodbye: he is seen from the back with a steaming mug.
const String kVodyanoyHappyBack = '$kVodyanoyDir/vodyanoy_happy_back.webp';

/// Width / height of [kVodyanoyHappyBack] (494 x 900).
const double kVodyanoyHappyBackAspect = 494 / 900;

/// Frames 33 to 40 (indices 32..39) are the shiver he waits in.
const int kShiverFirst = 32;
const int kShiverLast = 39;
final List<String> kVodyanoyShiverFrames =
    kVodyanoyTurnFrames.sublist(kShiverFirst);

/// Index (0..39) of the frame of the turn at [t] in 0..1 of its 5 s.
int turnFrameIndex(double t) => (t.clamp(0.0, 1.0) * kVodyanoyFrameCount)
    .floor()
    .clamp(0, kVodyanoyFrameCount - 1);

/// Ping-pong over frames 33 to 40 and back: tick 0 is frame 33, tick 7 is
/// frame 40, tick 13 is frame 34, tick 14 is frame 33 again.
int shiverFrameIndex(int tick) {
  const span = kShiverLast - kShiverFirst; // 7
  final p = tick % (span * 2);
  return kShiverFirst + (p <= span ? p : span * 2 - p);
}

/// Where Vodyanoy stands, as screen rectangles. Pure geometry, so tests and
/// widgets agree.
class GuestGeometry {
  const GuestGeometry._();

  /// Him inside the window [def] on a screen of [size].
  static Rect inWindow(Size size, GuestWindowDef def) {
    final win = def.rect(size);
    final h = win.height * def.guestHeight;
    final w = h * kVodyanoyAspect;
    final cx = win.left + win.width * def.guestX;
    final bottom = win.bottom - win.height * def.guestBottom;
    return Rect.fromLTWH(cx - w / 2, bottom - h, w, h);
  }

  /// His waiting place: [item] is bottom-centre on the backdrop, its size a
  /// fraction of the displayed backdrop side.
  /// The pivot of [item] (his feet) is the point of the frame on the anchor.
  static Rect waiting(Size size, SceneItem item) {
    final mapper = CoverMapper(size);
    final p = mapper.toScreen(item.x, item.y);
    final h = item.size * mapper.side;
    final w = h * kVodyanoyAspect;
    return Rect.fromLTWH(p.dx - w * item.pivotX, p.dy - h * item.pivotY, w, h);
  }

  /// His rectangle when he has walked to the far end of the road: feet on
  /// [far], [k] times his waiting size (he gets smaller with the distance).
  static Rect farAway(Size size, SceneItem wait, SceneItem far,
      {double k = 0.22}) {
    final mapper = CoverMapper(size);
    final p = mapper.toScreen(far.x, far.y);
    final h = wait.size * mapper.side * k;
    final w = h * kVodyanoyAspect;
    return Rect.fromLTWH(p.dx - w * wait.pivotX, p.dy - h * wait.pivotY, w, h);
  }

  /// The part of the frame rectangle [frame] his body really fills
  /// ([figure] = x0, y0, x1, y1 as fractions of the frame).
  static Rect figure(Rect frame, List<double> figure) => Rect.fromLTRB(
        frame.left + frame.width * figure[0],
        frame.top + frame.height * figure[1],
        frame.left + frame.width * figure[2],
        frame.top + frame.height * figure[3],
      );

  /// A character rectangle given as backdrop fractions (x0, y0, x1, y1).
  static Rect onBackdrop(Size size, List<double> f) {
    final mapper = CoverMapper(size);
    final a = mapper.toScreen(f[0], f[1]);
    final b = mapper.toScreen(f[2], f[3]);
    return Rect.fromPoints(a, b);
  }

  /// A rectangle for the signpost [item] (the same box the screen draws).
  static Rect sign(Size size, SceneItem item) {
    final mapper = CoverMapper(size);
    final p = mapper.toScreen(item.x, item.y);
    final raw = item.size * mapper.side;
    final h = raw < 70 ? 70.0 : raw;
    final w = h * 1.6;
    return Rect.fromLTWH(p.dx - w / 2, p.dy - h, w, h);
  }

  /// The guest card inside the window [def]: beside him ('right') or under
  /// him ('below'), never over his face. [guest] is his rectangle in it.
  static Rect card(Size size, GuestWindowDef def, Rect guest) {
    final win = def.rect(size);
    final pad = win.shortestSide * 0.04;
    if (def.cardSide == 'below') {
      final top = guest.bottom + pad * 0.5;
      return Rect.fromLTRB(win.left + pad, top, win.right - pad,
          math.max(top + 40, win.bottom - pad));
    }
    final left = guest.right + pad * 0.5;
    final h = math.min(win.height - pad * 2, guest.height * 1.05);
    final cy = guest.center.dy;
    return Rect.fromLTRB(left, cy - h / 2, win.right - pad, cy + h / 2);
  }

  /// Centre of his head inside the window rectangle [guest].
  static Offset head(Rect guest) =>
      Offset(guest.left + guest.width * 0.36, guest.top + guest.height * 0.14);
}
