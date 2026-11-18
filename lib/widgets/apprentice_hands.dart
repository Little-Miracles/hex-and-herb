import 'package:flutter/material.dart';

import '../game/frame_cache.dart' show kHandsBook, kHandsBookSleeves;

/// The apprentice's hands holding the book, as at the crossroads: the square
/// hands picture stands on the bottom edge and the sleeves continue below
/// the screen (18 Nov: sleeves on screen looked like "hands to the floor").
/// They slide up into view while [slide] goes 0 to 1; [height] is the side
/// of the square hands picture. It takes no taps.
class ApprenticeHands extends StatelessWidget {
  const ApprenticeHands(
      {super.key, required this.slide, required this.height, this.open = false});

  final Animation<double> slide;
  final double height;

  /// Open palms (taking Baba Yaga's gifts) instead of the book.
  final bool open;

  static const String openPicture = 'assets/images/crossroads/hands_open.webp';

  /// Where the top of the book is in the square hands picture (fraction of
  /// its side); the apprentice's bubble tail points there.
  static const double bookTop = 0.1755;

  static const Key handsKey = Key('apprentice_hands');

  @override
  Widget build(BuildContext context) {
    final w = height;
    return IgnorePointer(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: AnimatedBuilder(
          animation: slide,
          builder: (_, child) {
            final t = Curves.easeOutCubic.transform(slide.value);
            return Transform.translate(
                offset: Offset(0, (1 - t) * height), child: child);
          },
          child: SizedBox(
            key: handsKey,
            width: w,
            height: w,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: 0,
                top: 0,
                width: w,
                height: w,
                child: Image.asset(open ? openPicture : kHandsBook,
                    fit: BoxFit.fill,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
              Positioned(
                left: 0,
                // One pixel up, so no seam shows between the two pictures.
                top: w - 1,
                width: w,
                height: w / 2 + 1,
                child: Image.asset(kHandsBookSleeves,
                    fit: BoxFit.fill,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
