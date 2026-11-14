import 'package:flutter/material.dart' hide Text;

import '../game/storeroom_state.dart';
import '../theme.dart';
import 'storeroom_window.dart' show kSatchelImage;
import 'top_bar.dart';
import 'tr_text.dart';

/// Opens the satchel to take one thing out (14 Nov): everything the player
/// packed in the Academy lies here, useless things too. [onPick] answers
/// each tap: a text to show (a wrong pick: the window stays open, the text
/// says why) or null (the right thing: the window closes).
Future<void> showSatchelPick(
  BuildContext context, {
  required String title,
  required String? Function(String id) onPick,
}) async {
  await StoreroomState.instance.load();
  if (!context.mounted) return;
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Satchel',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, __, ___) => Padding(
      padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + TopBar.barHeight + 4),
      child: Center(child: SatchelPickWindow(title: title, onPick: onPick)),
    ),
  );
}

/// The open satchel: its picture, a line, and the packed things as cards.
class SatchelPickWindow extends StatefulWidget {
  const SatchelPickWindow(
      {super.key, required this.title, required this.onPick});

  final String title;
  final String? Function(String id) onPick;

  static Key itemKey(String id) => Key('satchel_pick_$id');
  static const Key noteKey = Key('satchel_pick_note');

  @override
  State<SatchelPickWindow> createState() => _SatchelPickWindowState();
}

class _SatchelPickWindowState extends State<SatchelPickWindow> {
  String? _note;
  String? _wrongId;

  void _tap(String id) {
    final note = widget.onPick(id);
    if (note == null) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _note = note;
      _wrongId = id;
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = StoreroomState.instance;
    final items = [
      for (final id in st.inSatchel)
        if (st.itemById(id) != null) st.itemById(id)!,
    ];
    final mq = MediaQuery.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: (mq.size.width - 16).clamp(0, 560),
        maxHeight: mq.size.height - mq.padding.vertical - TopBar.barHeight - 20,
      ),
      child: Material(
        color: HexColors.parchment,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF6B4A2B), width: 2),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 96,
                height: 96,
                child: Image.asset(kSatchelImage,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
              const SizedBox(height: 6),
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: HexColors.inkText(
                    fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final item in items)
                    Semantics(
                      button: true,
                      label: item.label,
                      excludeSemantics: true,
                      onTap: () => _tap(item.id),
                      child: InkWell(
                        key: SatchelPickWindow.itemKey(item.id),
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _tap(item.id),
                        child: Ink(
                          width: 100,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.28),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _wrongId == item.id
                                  ? const Color(0xFFB3261E)
                                  : const Color(0x446B4A2B),
                              width: _wrongId == item.id ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 64,
                                height: 64,
                                child: Image.asset(item.image,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) =>
                                        const SizedBox.shrink()),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.label,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: HexColors.inkText(
                                    fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (_note != null) ...[
                const SizedBox(height: 10),
                Text(
                  _note!,
                  key: SatchelPickWindow.noteKey,
                  textAlign: TextAlign.center,
                  style: HexColors.inkText(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF8E1B1B)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
