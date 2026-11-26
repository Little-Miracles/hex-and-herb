import 'package:flutter/widgets.dart';

/// `assets/images/<dir>/<prefix>_01.webp` ... `<prefix>_<count>.webp`.
List<String> numberedFrames(String dir, String prefix, int count) => [
      for (var i = 1; i <= count; i++)
        '$dir/${prefix}_${i.toString().padLeft(2, '0')}.webp',
    ];

const String kCrossroadsDir = 'assets/images/crossroads';
const String kIntroDir = 'assets/images/intro';

final List<String> kWakeFrames =
    numberedFrames(kCrossroadsDir, 'crossroads_wake', 40);

/// The farewell dawn (Kling, 26 Nov): the empty crossroads at night, the
/// ghosts fly into the moon, the pumpkins roll away, morning comes. 12 fps.
final List<String> kDawnFrames =
    numberedFrames(kCrossroadsDir, 'crossroads_dawn', 60);
const double kDawnFps = 12;
final List<String> kPlayersFrames =
    numberedFrames(kCrossroadsDir, 'players_cards', 30);
final List<String> kTableclothFrames =
    numberedFrames(kCrossroadsDir, 'tablecloth', 37);
final List<String> kYagaFlyFrames =
    numberedFrames(kCrossroadsDir, 'yaga_fly', 42);
final List<String> kPartyFrames = numberedFrames(kIntroDir, 'party', 30);

/// Frame rate of the party (jump up and wave) animation in the intro.
const double kPartyFps = 6;
final List<String> kGhostFrames = numberedFrames(kIntroDir, 'ghost_fly', 30);
const String kHandsBook = '$kCrossroadsDir/hands_book.webp';
const String kHandsCandle = '$kCrossroadsDir/hands_candle.webp';

/// Sleeve continuations drawn under the hands pictures (the sleeves end at
/// the picture's bottom edge; on phones the hands are lifted, and the book
/// tilts as it falls, so the cut would show).
const String kHandsBookSleeves = '$kCrossroadsDir/hands_book_sleeves.webp';
const String kHandsCandleSleeves = '$kCrossroadsDir/hands_candle_sleeves.webp';

/// Decodes [paths] into the image cache a few at a time (kind to old laptops).
/// Missing files are skipped silently.
Future<void> preloadFrames(BuildContext context, List<String> paths) async {
  const batch = 6;
  for (var i = 0; i < paths.length; i += batch) {
    if (!context.mounted) return;
    await Future.wait([
      for (final p in paths.skip(i).take(batch))
        precacheImage(AssetImage(p), context).catchError((_) {}),
    ]);
  }
}

/// Frees decoded frames that are no longer needed.
void evictFrames(Iterable<String> paths) {
  for (final p in paths) {
    AssetImage(p).evict();
  }
}
