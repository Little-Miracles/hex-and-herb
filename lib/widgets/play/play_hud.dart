import 'package:flutter/widgets.dart';
import '../../data/play_clear_config.dart';
import '../top_bar.dart';
import 'goal_line_bar.dart';

/// The goal line right under the top bar and, below it, an optional strip
/// (herbs, table items). Must be a child of a [Stack]. The two never overlap:
/// they sit in one column with a gap between them. Only the strip takes taps.
class PlayHud extends StatelessWidget {
  const PlayHud({
    super.key,
    required this.stepText,
    this.ticks = const [],
    this.strip,
    this.config = const PlayClearConfig(),
  });

  final String? stepText;
  final List<bool> ticks;
  final Widget? strip;
  final PlayClearConfig config;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top +
        TopBar.barHeight +
        config.goalTopGapPx;
    return Positioned(
      top: top,
      left: 0,
      right: 0,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GoalLineBar(stepText: stepText, ticks: ticks, config: config),
          if (strip != null) ...[
            SizedBox(height: config.goalGapPx),
            strip!,
          ],
        ],
      ),
    );
  }
}
