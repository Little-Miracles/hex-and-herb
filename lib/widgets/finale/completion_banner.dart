import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart' as w;

import '../../game/journal_state.dart';
import '../../game/language_state.dart';
import '../../theme.dart';
import '../top_bar.dart';
import '../tr_text.dart' as tr;
import 'gold_seal.dart';

/// The text of the banner: `Task completed: <task text>`.
String completionText(TaskDone done, {String prefix = 'Task completed:'}) =>
    '$prefix ${done.text}'.trim();

/// Hosts the banner. It listens to [JournalState.lastCompleted] and shows
/// `Task completed: <text>` for 2 seconds in the root overlay, next to the
/// points float, without taking any taps. Placed inside the book button, so
/// it exists on every screen that has the book.
class CompletionBanner extends StatefulWidget {
  const CompletionBanner({super.key, this.journal});

  /// Default: [JournalState.instance]. Tests pass their own.
  final JournalState? journal;

  static const Duration duration = Duration(seconds: 2);
  static const Key bannerKey = Key('completion_banner');

  /// Banners already shown, so two hosts never show the same one twice.
  static final Set<int> _shown = {};

  @override
  State<CompletionBanner> createState() => _CompletionBannerState();
}

class _CompletionBannerState extends State<CompletionBanner> {
  late JournalState _journal;

  @override
  void initState() {
    super.initState();
    _journal = widget.journal ?? JournalState.instance;
    _journal.lastCompleted.addListener(_onDone);
  }

  @override
  void dispose() {
    _journal.lastCompleted.removeListener(_onDone);
    super.dispose();
  }

  void _onDone() {
    final done = _journal.lastCompleted.value;
    if (done == null || !mounted || !CompletionBanner._shown.add(done.serial)) {
      return;
    }
    final overlay = Overlay.of(context, rootOverlay: true);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _BannerView(
        text: completionText(done, prefix: _journal.taskCompletedPrefix),
        onDone: () {
          entry.remove();
          entry.dispose();
        },
      ),
    );
    overlay.insert(entry);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _BannerView extends StatefulWidget {
  const _BannerView({required this.text, required this.onDone});

  final String text;
  final VoidCallback onDone;

  @override
  State<_BannerView> createState() => _BannerViewState();
}

class _BannerViewState extends State<_BannerView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: CompletionBanner.duration,
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final style = HexColors.inkText(
      fontSize: 20,
      fontWeight: FontWeight.w800,
      color: HexColors.silverBright,
    ).copyWith(decoration: TextDecoration.none);
    final translated =
        context.dependOnInheritedWidgetOfExactType<LanguageScope>() != null;
    return IgnorePointer(
      child: FadeTransition(
        opacity: TweenSequence<double>([
          TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 15),
          TweenSequenceItem(tween: ConstantTween(1.0), weight: 70),
          TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 15),
        ]).animate(_c),
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            // Below the points float, which rises from just under the bar.
            padding:
                EdgeInsets.only(top: mq.padding.top + TopBar.barHeight + 170),
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                key: CompletionBanner.bannerKey,
                constraints: BoxConstraints(maxWidth: mq.size.width * 0.9),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.6),
                  borderRadius: BorderRadius.circular(14),
                  border:
                      Border.all(color: HexColors.goldenGlow.withOpacity(0.6)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const GoldSeal(size: 44),
                    const SizedBox(width: 10),
                    Flexible(
                      child: translated
                          ? tr.Text(widget.text, style: style)
                          : w.Text(widget.text, style: style),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
