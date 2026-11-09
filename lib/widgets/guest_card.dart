import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/widgets.dart' as w show Text;

import '../data/guest_data.dart';
import '../theme.dart';
import 'guest_effects.dart';
import 'tr_text.dart';

/// The guest presented like a contestant in a show: frosted glass (the same
/// as the speech bubbles) with a teal rim. Name, trouble, a stat row, what
/// the remedy needs and the reward. Labels and values are translated; the
/// icons and the number are not words. Long translations scale the content
/// down instead of being cut.
class GuestCard extends StatelessWidget {
  const GuestCard({super.key, required this.info, required this.labels});

  final GuestInfo info;
  final GuestCardLabels labels;

  static const Color _ink = Color(0xFFEDEFF5);

  TextStyle _style(double size, {FontWeight weight = FontWeight.w600}) =>
      HexColors.inkText(
        fontSize: size,
        fontWeight: weight,
        height: 1.25,
        color: _ink,
      ).copyWith(shadows: const [Shadow(color: Colors.black54, blurRadius: 3)]);

  @override
  Widget build(BuildContext context) {
    const radius = 18.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
              color: kTealGlow.withOpacity(0.28),
              blurRadius: 12,
              spreadRadius: 1),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border:
                  Border.all(color: kTealGlow.withOpacity(0.95), width: 1.6),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withOpacity(0.20),
                  Colors.black.withOpacity(0.34),
                ],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: LayoutBuilder(builder: (context, c) {
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topLeft,
                  child: SizedBox(width: c.maxWidth, child: _content()),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(info.name, style: _style(18, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(labels.trouble, style: _style(13, weight: FontWeight.w800)),
        Text(info.trouble, style: _style(16)),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(child: Text(info.statLabel, style: _style(16))),
            const SizedBox(width: 8),
            Semantics(
              label: '${info.stat}',
              child: w.Text(info.statIcon * info.stat,
                  key: const ValueKey('guest_card_stat'), style: _style(18)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(labels.needs, style: _style(13, weight: FontWeight.w800)),
        Text(info.needs, style: _style(16)),
        const SizedBox(height: 8),
        Row(
          children: [
            Flexible(
                child: Text(labels.reward,
                    style: _style(16, weight: FontWeight.w800))),
            const SizedBox(width: 6),
            w.Text('+${info.reward}',
                key: const ValueKey('guest_card_reward'),
                style: _style(18, weight: FontWeight.w800)
                    .copyWith(color: const Color(0xFFFFC94D))),
          ],
        ),
      ],
    );
  }
}
