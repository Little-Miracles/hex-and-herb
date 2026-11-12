/// Stages of the Wizard's road. No UI here, so a test can pin the order.
///
/// The road works like the road to Baba Yaga: the place is only seen after
/// the trial.
enum WizardStage {
  /// The road fades in; the castle is hidden under a swirling veil.
  veil,

  /// Glowing footprints lead toward the hidden castle.
  footprints,

  /// The veil pulls the player in: three gates, hold to 100%.
  starSpace,

  /// The right gate opened the castle; the Wizard speaks, four spell cards.
  castle,

  /// The right words were chosen; the castle door blinks.
  door,

  /// The door was tapped: on to the laboratory.
  lab,

  /// Wrong gate: crack, dark, black flash (a side branch).
  wrongRun,

  /// Wrong gate, Baba Yaga's hit (a side branch).
  yagaOutcome,

  /// The road is left to the crossroads or the hut hit (a side branch).
  leaving,
}

/// The normal visit, in order. The side branches are not listed.
const List<WizardStage> kWizardStageOrder = [
  WizardStage.veil,
  WizardStage.footprints,
  WizardStage.starSpace,
  WizardStage.castle,
  WizardStage.door,
  WizardStage.lab,
];

/// The stage after [stage] on a normal visit; null for the last one and for
/// the side branches.
WizardStage? nextWizardStage(WizardStage stage) {
  final i = kWizardStageOrder.indexOf(stage);
  if (i < 0 || i == kWizardStageOrder.length - 1) return null;
  return kWizardStageOrder[i + 1];
}

/// The castle is shown in full only after the right gate: from the castle
/// stage on. Before that the veil covers it (or the star space is on screen).
bool castleVisibleIn(WizardStage stage) {
  final i = kWizardStageOrder.indexOf(stage);
  return i >= kWizardStageOrder.indexOf(WizardStage.castle);
}

/// The door can be tapped only in the door stage, and only once the right
/// words were chosen.
bool doorTappable(WizardStage stage, {required bool wordsRight}) =>
    stage == WizardStage.door && wordsRight;
