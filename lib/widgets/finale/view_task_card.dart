import 'package:flutter/material.dart' hide Text;

import '../../theme.dart';
import '../panel_scale.dart';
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
    // Written for the card on a 390 px phone (366 wide). It does not grow on
    // a wide screen: the close-up reserves a fixed room ([height]) for it.
    return PanelScaleBuilder(
      reference: 366,
      maxScale: 1,
      builder: (context, s) => _card(s),
    );
  }

  Widget _card(PanelScale s) {
    return Container(
      key: cardKey,
      padding: EdgeInsets.fromLTRB(s.px(14), s.px(10), s.px(14), s.px(12)),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [HexColors.parchment, Color(0xFFD9BF8C)],
        ),
        borderRadius: BorderRadius.circular(s.px(10)),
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
                  fontSize: s.px(18), fontWeight: FontWeight.w600)),
          SizedBox(height: s.px(4)),
          Text(body,
              maxLines: 3,
              style: HexColors.inkText(fontSize: s.px(15))),
        ],
      ),
    );
  }
}
