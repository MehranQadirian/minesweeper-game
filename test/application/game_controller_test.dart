import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neo_minesweeper/features/minesweeper/application/game_controller.dart';
import 'package:neo_minesweeper/features/minesweeper/application/settings.dart';
import 'package:neo_minesweeper/features/minesweeper/domain/game_config.dart';
import 'package:neo_minesweeper/features/minesweeper/domain/game_state.dart';
import 'package:neo_minesweeper/features/minesweeper/domain/minesweeper_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<(ProviderContainer, SharedPreferences)> makeContainer({
  int seed = 1,
  Map<String, Object> prefs = const {},
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      engineProvider.overrideWithValue(MinesweeperEngine(random: Random(seed))),
    ],
  );
  return (container, sp);
}

void main() {
  testWidgets('timer starts on first reveal, ticks, and pauses', (
    tester,
  ) async {
    final (c, _) = await makeContainer();
    final ctrl = c.read(gameControllerProvider.notifier);

    expect(c.read(gameControllerProvider).game.status, GameStatus.ready);
    await tester.pump(const Duration(seconds: 3));
    expect(c.read(gameControllerProvider).elapsed, 0);

    ctrl.reveal(40);
    expect(c.read(gameControllerProvider).game.status, GameStatus.playing);
    await tester.pump(const Duration(seconds: 3));
    expect(c.read(gameControllerProvider).elapsed, 3);

    ctrl.setPaused(true);
    await tester.pump(const Duration(seconds: 5));
    expect(c.read(gameControllerProvider).elapsed, 3);

    ctrl.setPaused(false);
    await tester.pump(const Duration(seconds: 2));
    expect(c.read(gameControllerProvider).elapsed, 5);
    c.dispose(); // cancels the periodic timer before the test ends
  });

  testWidgets('timer stops after a loss and actions are ignored', (
    tester,
  ) async {
    final (c, _) = await makeContainer();
    addTearDown(c.dispose);
    final ctrl = c.read(gameControllerProvider.notifier);

    ctrl.reveal(40);
    final mine = c
        .read(gameControllerProvider)
        .game
        .cells
        .indexWhere((x) => x.isMine);
    ctrl.reveal(mine);
    expect(c.read(gameControllerProvider).game.status, GameStatus.lost);

    final elapsed = c.read(gameControllerProvider).elapsed;
    await tester.pump(const Duration(seconds: 5));
    expect(c.read(gameControllerProvider).elapsed, elapsed);

    final before = c.read(gameControllerProvider).game;
    ctrl.reveal(0);
    ctrl.toggleFlag(0);
    expect(identical(c.read(gameControllerProvider).game, before), isTrue);
  });

  testWidgets('restart resets board and timer', (tester) async {
    final (c, _) = await makeContainer();
    addTearDown(c.dispose);
    final ctrl = c.read(gameControllerProvider.notifier);
    ctrl.reveal(40);
    await tester.pump(const Duration(seconds: 2));
    ctrl.restart();
    final s = c.read(gameControllerProvider);
    expect(s.game.status, GameStatus.ready);
    expect(s.elapsed, 0);
    await tester.pump(const Duration(seconds: 2));
    expect(c.read(gameControllerProvider).elapsed, 0);
  });

  test('pause is ignored unless the game is running', () async {
    final (c, _) = await makeContainer();
    addTearDown(c.dispose);
    c.read(gameControllerProvider.notifier).setPaused(true);
    expect(c.read(gameControllerProvider).paused, isFalse);
  });

  test('changing difficulty starts a new game with that config', () async {
    final (c, _) = await makeContainer();
    addTearDown(c.dispose);
    expect(c.read(gameControllerProvider).game.config, GameConfig.beginner);
    c.read(settingsProvider.notifier).setDifficulty(Difficulty.expert);
    expect(c.read(gameControllerProvider).game.config, GameConfig.expert);
  });

  test('question marks follow the setting', () async {
    final (c, _) = await makeContainer();
    addTearDown(c.dispose);
    final ctrl = c.read(gameControllerProvider.notifier);
    ctrl.toggleFlag(0);
    ctrl.toggleFlag(0);
    expect(c.read(gameControllerProvider).game.cells[0].mark.name, 'none');
    c.read(settingsProvider.notifier).setQuestionMarks(true);
    ctrl.toggleFlag(0);
    ctrl.toggleFlag(0);
    expect(c.read(gameControllerProvider).game.cells[0].mark.name, 'question');
  });

  test('settings persist across containers', () async {
    final (c, sp) = await makeContainer();
    final s = c.read(settingsProvider.notifier);
    s.setDifficulty(Difficulty.custom);
    s.setCustom(const GameConfig(rows: 10, cols: 11, mines: 12));
    s.setQuestionMarks(true);
    c.dispose();

    final c2 = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(sp)],
    );
    addTearDown(c2.dispose);
    final loaded = c2.read(settingsProvider);
    expect(loaded.difficulty, Difficulty.custom);
    expect(loaded.custom, const GameConfig(rows: 10, cols: 11, mines: 12));
    expect(loaded.questionMarks, isTrue);
  });

  test('best times keep the lowest value per difficulty', () async {
    final (c, sp) = await makeContainer();
    final best = c.read(bestTimesProvider.notifier);
    expect(best.record(Difficulty.beginner, 50), isTrue);
    expect(best.record(Difficulty.beginner, 60), isFalse);
    expect(best.record(Difficulty.beginner, 40), isTrue);
    expect(best.record(Difficulty.custom, 1), isFalse);
    c.dispose();

    final c2 = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(sp)],
    );
    addTearDown(c2.dispose);
    expect(c2.read(bestTimesProvider)[Difficulty.beginner], 40);
  });
}
