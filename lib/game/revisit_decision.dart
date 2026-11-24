/// Decides what a tap on a crossroads sign does when roads may be done.
/// Pure Dart, no UI, no state: a refusal cannot touch points or the satchel.
library;

import 'path_choice.dart';

enum RevisitOutcome {
  /// The road opens as usual.
  open,

  /// The road is done and the other one is not: the keeper points there.
  refuseOne,

  /// Both roads are done: the keeper says "stay here".
  refuseAll,
}

/// [road] is [PathChoice.wizard] or [PathChoice.yaga]; any other id (the
/// centre pumpkin) always opens.
RevisitOutcome decideRevisit({
  required bool wizardDone,
  required bool yagaDone,
  required String road,
}) {
  final bool done;
  if (road == PathChoice.wizard) {
    done = wizardDone;
  } else if (road == PathChoice.yaga) {
    done = yagaDone;
  } else {
    return RevisitOutcome.open;
  }
  if (!done) return RevisitOutcome.open;
  return wizardDone && yagaDone
      ? RevisitOutcome.refuseAll
      : RevisitOutcome.refuseOne;
}
