import 'package:flutter/material.dart' hide Text;

import '../../game/artifacts_state.dart';
import '../tr_text.dart';

/// One satchel card on the brew strip: a picture (a colored placeholder when
/// the file is missing) and the item's label.
class SatchelCard extends StatelessWidget {
  const SatchelCard({super.key, required this.item, this.lifted = false});

  final ArtifactItem item;

  /// True while the card is being dragged.
  final bool lifted;

  static const double width = 84;
  static const double height = 104;

  @override
  Widget build(BuildContext context) {
    // The card is a game piece of fixed size (the strip layout relies on it);
    // what is inside is a fraction of that size.
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(width * 0.07),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width * 0.14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withOpacity(0.22),
            Colors.black.withOpacity(0.5),
          ],
        ),
        border: Border.all(
            color: const Color(0xFFFFD866).withOpacity(lifted ? 1.0 : 0.7),
            width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(lifted ? 0.5 : 0.3),
            blurRadius: lifted ? 14 : 6,
            offset: Offset(0, lifted ? 8 : 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Expanded(
            child: Image.asset(
              item.image,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => _Placeholder(label: item.label),
            ),
          ),
          const SizedBox(height: width * 0.025),
          Text(
            item.label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: Color(0xFFE8E8E8),
                fontSize: width * 0.143,
                fontWeight: FontWeight.w700,
                height: 1.1),
          ),
        ],
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: const Alignment(-0.4, -0.4),
            colors: [
              const Color(0xFF9A7BD6),
              const Color(0xFF4B3A7A).withOpacity(0.9),
            ],
          ),
        ),
      );
}

/// Where the cards of the strip rest: along the bottom edge or the left edge
/// (`strip.side` in the brew data), centred, inside the safe area.
List<Offset> stripHomes(Size screen, String side, int count,
    {EdgeInsets safe = EdgeInsets.zero, double gap = 12}) {
  const w = SatchelCard.width, h = SatchelCard.height;
  final out = <Offset>[];
  if (side == 'left') {
    final total = count * h + (count - 1) * gap;
    final top = (screen.height - total) / 2;
    for (var i = 0; i < count; i++) {
      out.add(Offset(safe.left + 12, top + i * (h + gap)));
    }
  } else {
    final total = count * w + (count - 1) * gap;
    final left = (screen.width - total) / 2;
    for (var i = 0; i < count; i++) {
      out.add(Offset(left + i * (w + gap), screen.height - safe.bottom - h - 12));
    }
  }
  return out;
}
