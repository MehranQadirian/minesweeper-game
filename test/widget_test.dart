import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neo_minesweeper/app.dart';
import 'package:neo_minesweeper/core/design/neo_widgets.dart';
import 'package:neo_minesweeper/features/minesweeper/application/game_controller.dart';
import 'package:neo_minesweeper/features/minesweeper/application/settings.dart';
import 'package:neo_minesweeper/features/minesweeper/domain/game_state.dart';
import 'package:neo_minesweeper/features/minesweeper/domain/minesweeper_engine.dart';
import 'package:neo_minesweeper/features/minesweeper/presentation/game_screen.dart';
import 'package:neo_minesweeper/features/minesweeper/presentation/widgets/mine_board.dart';
import 'package:neo_minesweeper/features/minesweeper/presentation/widgets/settings_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  Map<String, Object> prefs = const {'seenHelp': true},
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        engineProvider.overrideWithValue(MinesweeperEngine(random: Random(3))),
      ],
      child: const MinesweeperApp(),
    ),
  );
  await tester.pump();
  return ProviderScope.containerOf(tester.element(find.byType(GameScreen)));
}

/// Cells are drawn on one canvas, so tests address them by position.
Offset cell(WidgetTester tester, int i, {int cols = 9, int rows = 9}) {
  final canvas = find.byKey(kBoardCanvasKey);
  final tl = tester.getTopLeft(canvas);
  final br = tester.getBottomRight(canvas); // includes the zoom transform
  final w = (br.dx - tl.dx) / cols;
  final h = (br.dy - tl.dy) / rows;
  return tl + Offset((i % cols + 0.5) * w, (i ~/ cols + 0.5) * h);
}

Future<void> mouseClick(
  WidgetTester tester,
  Offset at, {
  int buttons = kPrimaryMouseButton,
}) async {
  final g = await tester.startGesture(
    at,
    kind: PointerDeviceKind.mouse,
    buttons: buttons,
  );
  await g.up();
  await tester.pump();
}

GameState game(ProviderContainer c) => c.read(gameControllerProvider).game;

void main() {
  testWidgets('shows header and a 9x9 board with counters', (tester) async {
    await pumpApp(tester);
    expect(find.text('Neo Minesweeper'), findsOneWidget);
    expect(find.byKey(kBoardCanvasKey), findsOneWidget);
    expect(find.text('010'), findsOneWidget); // mines remaining
    expect(find.text('000'), findsOneWidget); // timer
  });

  testWidgets('first-run help dialog appears once', (tester) async {
    await pumpApp(tester, prefs: const {});
    await tester.pump();
    expect(find.text('How to play'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.text('How to play'), findsNothing);
  });

  testWidgets('tap reveals a cell and starts the game', (tester) async {
    final c = await pumpApp(tester);
    await tester.tapAt(cell(tester, 40));
    await tester.pump();
    expect(game(c).status, GameStatus.playing);
    expect(game(c).cells[40].revealed, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('right click flags and unflags; counter follows', (tester) async {
    final c = await pumpApp(tester);
    await mouseClick(tester, cell(tester, 0), buttons: kSecondaryMouseButton);
    expect(game(c).cells[0].isFlagged, isTrue);
    expect(find.text('009'), findsOneWidget);
    await mouseClick(tester, cell(tester, 0), buttons: kSecondaryMouseButton);
    expect(game(c).cells[0].isFlagged, isFalse);
    expect(find.text('010'), findsOneWidget);
  });

  testWidgets('left click via mouse reveals', (tester) async {
    final c = await pumpApp(tester);
    await mouseClick(tester, cell(tester, 40));
    expect(game(c).cells[40].revealed, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('long press flags exactly once and does not reveal', (
    tester,
  ) async {
    final c = await pumpApp(tester);
    await tester.longPressAt(cell(tester, 0));
    await tester.pump();
    expect(game(c).cells[0].isFlagged, isTrue);
    expect(game(c).cells[0].revealed, isFalse);
    expect(game(c).flags, 1);
  });

  testWidgets('keyboard: cursor moves and F flags', (tester) async {
    final c = await pumpApp(tester);
    await mouseClick(tester, cell(tester, 0),
      buttons: kSecondaryMouseButton,
    ); // focus + flag 0
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(c.read(boardCursorProvider), 10);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.pump();
    expect(game(c).cells[10].isFlagged, isTrue);
    expect(game(c).flags, 2);
  });

  testWidgets('F2 starts a new game', (tester) async {
    final c = await pumpApp(tester);
    await tester.tapAt(cell(tester, 40));
    await tester.pump();
    expect(game(c).status, GameStatus.playing);
    await tester.sendKeyEvent(LogicalKeyboardKey.f2);
    await tester.pump();
    expect(game(c).status, GameStatus.ready);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('face button restarts the game', (tester) async {
    final c = await pumpApp(tester);
    await tester.tapAt(cell(tester, 40));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.sentiment_satisfied));
    await tester.pump();
    expect(game(c).status, GameStatus.ready);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('loss shows banner, sad face, and blocks further input', (
    tester,
  ) async {
    final c = await pumpApp(tester);
    await tester.tapAt(cell(tester, 40));
    await tester.pump();
    final mine = game(c).cells.indexWhere((x) => x.isMine);
    c.read(gameControllerProvider.notifier).reveal(mine);
    await tester.pump();
    expect(game(c).status, GameStatus.lost);
    expect(find.text('Boom! You hit a mine.'), findsOneWidget);
    expect(find.byIcon(Icons.sentiment_very_dissatisfied), findsOneWidget);

    final revealed = game(c).revealed;
    final safe = game(c).cells.indexWhere((x) => !x.isMine && !x.revealed);
    if (safe >= 0) {
      await tester.tapAt(cell(tester, safe));
      await tester.pump();
    }
    expect(game(c).revealed, revealed);
  });

  testWidgets('pause hides the board and resume restores it', (tester) async {
    final c = await pumpApp(tester);
    await tester.tapAt(cell(tester, 40));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.pause));
    await tester.pump();
    expect(find.text('Paused'), findsOneWidget);
    expect(find.byKey(kBoardCanvasKey), findsNothing);
    await tester.tap(find.text('Resume'));
    await tester.pump();
    expect(find.byKey(kBoardCanvasKey), findsOneWidget);
    expect(c.read(gameControllerProvider).paused, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('exposes cell semantics', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    expect(find.bySemanticsLabel('Row 1, column 1, hidden'), findsOneWidget);
    await mouseClick(tester, cell(tester, 0), buttons: kSecondaryMouseButton);
    expect(find.bySemanticsLabel('Row 1, column 1, flagged'), findsOneWidget);
    expect(find.bySemanticsLabel('Mines remaining: 9'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('wide layout shows the settings panel inline', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester);
    expect(find.byType(SettingsPanel), findsOneWidget);
  });

  testWidgets('narrow layout opens settings in a bottom sheet', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester);
    expect(find.byType(SettingsPanel), findsNothing);
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPanel), findsOneWidget);
  });

  testWidgets('choosing Expert rebuilds the board to 480 cells', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = await pumpApp(tester);
    await tester.tap(find.widgetWithText(NeoButton, 'Expert'));
    await tester.pump();
    expect(game(c).config.cellCount, 480);
    expect(find.text('099'), findsOneWidget);
  });

  testWidgets('flag mode: tap flags, nothing is revealed', (tester) async {
    final c = await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.flag));
    await tester.pump();
    await tester.tapAt(cell(tester, 0));
    await tester.pump();
    expect(game(c).cells[0].isFlagged, isTrue);
    expect(game(c).cells[0].revealed, isFalse);
    expect(game(c).status, GameStatus.ready);
  });

  testWidgets('a second finger (pinch) never reveals a cell', (tester) async {
    final c = await pumpApp(tester);
    final a = await tester.startGesture(cell(tester, 0), pointer: 1);
    final b = await tester.startGesture(cell(tester, 1), pointer: 2);
    await a.up();
    await b.up();
    await tester.pump();
    expect(game(c).cells[0].revealed, isFalse);
    expect(game(c).cells[1].revealed, isFalse);
    expect(game(c).status, GameStatus.ready);
  });

  testWidgets('dragging a finger across the board never reveals a cell', (
    tester,
  ) async {
    final c = await pumpApp(tester);
    final g = await tester.startGesture(cell(tester, 40));
    await g.moveBy(const Offset(40, 0));
    await g.up();
    await tester.pump();
    expect(game(c).status, GameStatus.ready);
  });

  testWidgets('zoom in button enlarges the board', (tester) async {
    await pumpApp(tester);
    final controller = tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!;
    final before = controller.value.getMaxScaleOnAxis();
    await tester.tap(find.byIcon(Icons.zoom_in));
    await tester.pumpAndSettle();
    expect(controller.value.getMaxScaleOnAxis(), greaterThan(before));
  });

  testWidgets('result banner / resize never changes zoom or jumps the board', (
    tester,
  ) async {
    await pumpApp(tester);
    final controller = tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!;
    await tester.tap(find.byIcon(Icons.zoom_in));
    await tester.pumpAndSettle();
    final scale = controller.value.getMaxScaleOnAxis();
    tester.view.physicalSize = const Size(700, 900);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpAndSettle();
    expect(controller.value.getMaxScaleOnAxis(), closeTo(scale, 1e-6));
  });

  testWidgets('glass effect toggle persists and keeps the board', (
    tester,
  ) async {
    final c = await pumpApp(tester);
    c.read(settingsProvider.notifier).setGlass(true);
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).glass, isTrue);
    expect(find.byKey(kBoardCanvasKey), findsOneWidget);
    expect(find.byType(NeoBackdrop), findsOneWidget);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getBool('glass'), isTrue);
  });
}
