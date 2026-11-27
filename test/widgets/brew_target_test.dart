// Spec points-balance, part B: the pot's target over the cauldron, and a
// let-go away from the cauldron is a miss (one point), a short touch is not.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/finale/brew_game.dart';
import 'package:hex_and_herb/widgets/finale/brew_bench.dart';

import '../helpers/kitchen_rig.dart';

const Size _laptop = Size(1280, 800);
const Rect _cauldron = Rect.fromLTWH(600, 450, 200, 160);

Future<List<int>> _pump(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(_laptop);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final cfg = BrewConfig.fromJson(Map<String, dynamic>.from(
      (jsonDecode(File('assets/data/finale_brew.json').readAsStringSync())
          as Map)['vodyanoy'] as Map));
  ArtifactItem item(String id) => ArtifactItem(
      id: id,
      label: id,
      image: 'assets/images/finale/$id.webp',
      collected: true,
      gather: false);
  final satchel =
      ArtifactsState.fromItems([item('herbal_base'), item('magician_part')]);
  final brew = BrewGame(cfg, MemoryKitchenLedger(), satchel);
  final misses = <int>[];
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SizedBox.expand(
        child: BrewBench(
          mode: BenchMode.herbs,
          brew: brew,
          cauldron: _cauldron,
          onMiss: () => misses.add(1),
        ),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 16));
  return misses;
}

Finder get _pot => find.byKey(BrewBench.potKey);
Finder get _target => find.byKey(BrewBench.targetKey);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the target shows while the pot waits and while it is dragged',
      (tester) async {
    await _pump(tester);
    expect(_target, findsOneWidget);
    expect(tester.getRect(_target).contains(_cauldron.center), isTrue);
    final g = await tester.startGesture(tester.getCenter(_pot));
    await g.moveBy(const Offset(30, -20));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_target, findsOneWidget);
    await g.up();
    await tester.pump(const Duration(milliseconds: 16));
  });

  testWidgets('a let-go far from the cauldron calls onMiss once',
      (tester) async {
    final misses = await _pump(tester);
    final home = tester.getCenter(_pot);
    final g = await tester.startGesture(home);
    await g.moveBy(const Offset(-250, -300));
    await tester.pump(const Duration(milliseconds: 16));
    await g.up();
    await tester.pump(const Duration(milliseconds: 16));
    expect(misses, [1]);
    // The pot is back home and the target still shows.
    expect(tester.getCenter(_pot), home);
    expect(_target, findsOneWidget);
  });

  testWidgets('a short touch is not a miss', (tester) async {
    final misses = await _pump(tester);
    final g = await tester.startGesture(tester.getCenter(_pot));
    await g.moveBy(const Offset(8, 6));
    await g.up();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.tap(_pot);
    await tester.pump(const Duration(milliseconds: 16));
    expect(misses, isEmpty);
  });

  testWidgets('a let-go over the cauldron is not a miss; the target goes',
      (tester) async {
    final misses = await _pump(tester);
    final from = tester.getCenter(_pot);
    final g = await tester.startGesture(from);
    await g.moveBy(_cauldron.center - from);
    await tester.pump(const Duration(milliseconds: 16));
    await g.up();
    await tester.pump(const Duration(milliseconds: 16));
    expect(misses, isEmpty);
    expect(_target, findsNothing, reason: 'the pot hangs over the cauldron');
  });
}
