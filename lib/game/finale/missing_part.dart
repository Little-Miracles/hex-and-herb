/// Which part the player still lacks when arriving at the crossroads.
/// The name says what is missing: [none] means nothing is missing (both parts
/// are held), [neither] means the player holds neither part.
enum MissingPart { none, herbsOnly, starOnly, neither }

/// [herbs] / [star]: whether the player holds Baba Yaga's herbs / the
/// Wizard's starlight.
MissingPart missingPartFor({required bool herbs, required bool star}) {
  if (herbs && star) return MissingPart.none;
  if (herbs) return MissingPart.herbsOnly;
  if (star) return MissingPart.starOnly;
  return MissingPart.neither;
}

/// The signs that pulse for the line of [part]: the player holds only the
/// herbs, so the Wizard sign pulses; only the starlight, so Baba Yaga's sign;
/// neither, both signs; nothing missing, no sign.
Set<String> signsToPulse(MissingPart part) {
  switch (part) {
    case MissingPart.none:
      return const <String>{};
    case MissingPart.herbsOnly:
      return const {'sign_wizard'};
    case MissingPart.starOnly:
      return const {'sign_yaga'};
    case MissingPart.neither:
      return const {'sign_wizard', 'sign_yaga'};
  }
}
