import '../artifacts_state.dart';
import 'finale_progress.dart';

/// The safety net of Continue (2 Dec, Nataliia: "go back to the last
/// finished step"): the saved finale phase is the step that was finished;
/// the satchel must hold what that step leaves in it. If it does not (an old
/// run, a crash between two saves), the missing things are put back, so the
/// crossroads can go on from that step instead of waiting for nothing.
/// Returns the ids put back.
List<String> repairFinaleSatchel({
  required FinalePhase phase,
  required bool oilGiven,
  required ArtifactsState satchel,
}) {
  final need = <String>[
    // The brew has started, nothing is mixed yet: both halves are carried.
    if (phase == FinalePhase.brewStarted || phase == FinalePhase.warm) ...[
      'herbal_base',
      'magician_part',
    ],
    // The elixir is made, not given yet: the elixir, and the spoon unless
    // the oil was already given.
    if (phase == FinalePhase.mixed) ...[
      'elixir',
      if (!oilGiven) 'flaxseed_oil_spoon',
    ],
  ];
  return [
    for (final id in need)
      if (satchel.restoreItem(id)) id
  ];
}
