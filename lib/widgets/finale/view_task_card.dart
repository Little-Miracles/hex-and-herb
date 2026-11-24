import 'package:flutter/material.dart' hide Text;

import '../../theme.dart';
import '../tr_text.dart';

/// The task of a close-up (the dusty lens, the telescope rings) on the same
/// parchment as the room's task note: "Task" and one line under it
/// (24 Nov: the white line over the picture did not read as a task).
class ViewTaskCard extends StatelessWidget {
  const ViewTaskCard({super.key, required this.title, required this.body});

  final String title;
  final String body;

  /// The room the card takes at the top of a close-up.
  static const double height = 96;

  static const Key cardKey = Key('view_task_card');

  @override
  Widget build(BuildContext context) {
    return Container(
      key: cardKey,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [HexColors.parchment, Color(0xFFD9BF8C)],
        ),
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [
          BoxShadow(
              color: Color(0x88000000), blurRadius: 8, offset: Offset(2, 3)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: HexColors.inkText(
                  fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(body,
              maxLines: 3,
              style: HexColors.inkText(fontSize: 15)),
        ],
      ),
    );
  }
}
