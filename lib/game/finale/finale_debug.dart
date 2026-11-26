import '../../data/recipe_data.dart';
import '../artifacts_state.dart';
import '../journal_state.dart';
import '../recipe_store.dart';
import 'finale_progress.dart';

/// Puts the game in a state the finale can start from (debug jumps only).
/// It writes only what normal play writes: satchel items, recipe ticks,
/// journal tasks and the finale phase. Everything that can fail (reading
/// the data files) is done first, so a failure changes nothing.
class FinaleDebug {
  FinaleDebug({
    JournalState? journal,
    ArtifactsState? satchel,
    RecipeStore? recipes,
    FinaleProgress? progress,
  })  : journal = journal ?? JournalState.instance,
        satchel = satchel ?? ArtifactsState.instance,
        recipes = recipes ?? RecipeStore.instance,
        progress = progress ?? FinaleProgress.instance;

  final JournalState journal;
  final ArtifactsState satchel;
  final RecipeStore recipes;
  final FinaleProgress progress;

  static const String recipeId = 'vodyanoy_elixir';
  static const List<String> yagaIngredients = [
    'aloe_gel',
    'ginger',
    'turmeric',
    'thyme',
    'marjoram',
    'rosemary',
  ];
  static const List<String> magicianIngredients = [
    'lemon',
    'flaxseed_oil',
    'honey',
  ];
  static const List<String> allIngredients = [
    ...yagaIngredients,
    ...magicianIngredients,
  ];
  static const List<String> tasks = [
    'guest_vodyanoy',
    'yaga_base',
    'magician_essence',
  ];

  /// The Laboratory with nothing gathered: the three items are on the shelves
  /// and the Magician's part is not in the satchel.
  Future<void> prepareLab() async {
    await _load();
    await progress.reset();
    for (final id in magicianIngredients) {
      recipes.setTicked(recipeId, id, false);
    }
    await _freshSatchelIfUsed(const ['magician_part'], alsoIfCarried: true);
    _openTasks();
  }

  /// The crossroads with both halves in the satchel — the herbal base and
  /// the yarn ball from Baba Yaga, the Magician's part and his stones: the
  /// arrival and then the brew start by themselves.
  Future<void> prepareBrew() async {
    await _load();
    await progress.reset();
    await _freshSatchelIfUsed(const [
      'herbal_base',
      'magician_part',
      'magician_stones',
      'yarn_ball',
    ]);
    satchel.collect('herbal_base');
    satchel.collect('magician_part');
    satchel.collect('magician_stones');
    satchel.collect('yarn_ball');
    _tickAll();
    _openTasks();
  }

  /// Debug jump only (26 Nov): the next crossroads visit pours the three
  /// glasses before Vodyanoy's give step. Read once, then cleared.
  static bool pourFirst = false;

  /// The crossroads with the elixir and the oil spoon in the satchel.
  Future<void> prepareGive() async {
    await _load();
    await progress.reset();
    await _freshSatchelIfUsed(const ['elixir', 'flaxseed_oil_spoon']);
    satchel.collect('elixir');
    satchel.collect('flaxseed_oil_spoon');
    _tickAll();
    _openTasks();
    progress.advance(FinalePhase.mixed);
  }

  /// Everything done: all tasks complete, all nine ingredients ticked and the
  /// finale phase reached.
  Future<void> prepareFinal() async {
    await _load();
    await progress.reset();
    _tickAll();
    _openTasks();
    for (final id in tasks) {
      journal.complete(id);
    }
    for (final e in journal.entries) {
      if (!e.done) journal.complete(e.def.id);
    }
    progress.advance(FinalePhase.finale);
  }

  Future<void> _load() async {
    await Future.wait([
      journal.load(),
      satchel.load(),
      recipes.load(),
      RecipeData.instance.load(),
      progress.load(),
    ]);
    if (!journal.loaded || !satchel.loaded) {
      throw StateError('the game data could not be read');
    }
  }

  /// A used-up item cannot come back, so a satchel in which one of [ids] was
  /// already used is started again. With [alsoIfCarried] a carried one counts
  /// too (the Laboratory must start without the Magician's part).
  Future<void> _freshSatchelIfUsed(List<String> ids,
      {bool alsoIfCarried = false}) async {
    final used = satchel.items.any((i) =>
        ids.contains(i.id) && i.collected && (i.consumed || alsoIfCarried));
    if (used) await satchel.reset();
  }

  void _tickAll() {
    recipes.markKnown(recipeId);
    for (final id in allIngredients) {
      recipes.setTicked(recipeId, id, true);
    }
  }

  void _openTasks() {
    for (final id in tasks) {
      journal.open(id);
    }
  }
}
