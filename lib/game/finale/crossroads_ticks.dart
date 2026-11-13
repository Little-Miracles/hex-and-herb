import '../artifacts_state.dart';

/// The two check boxes of the crossroads goal line. A part counts once it was
/// collected, so a tick stays filled after the part goes into the brew.
({bool herbs, bool star}) crossroadsTicks(ArtifactsState satchel) => (
      herbs: satchel.isCollected('herbal_base'),
      star: satchel.isCollected('magician_part'),
    );
