import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:neo_minesweeper/features/minesweeper/domain/cell.dart';
import 'package:neo_minesweeper/features/minesweeper/domain/game_config.dart';
import 'package:neo_minesweeper/features/minesweeper/domain/game_state.dart';
import 'package:neo_minesweeper/features/minesweeper/domain/minesweeper_engine.dart';

int mineCount(GameState s) => s.cells.where((c) => c.isMine).length;

void main() {
  late MinesweeperEngine engine;

  setUp(() => engine = MinesweeperEngine(random: Random(42)));

  group('GameConfig', () {
    test('presets are valid', () {
      expect(GameConfig.beginner.isValid, isTrue);
      expect(GameConfig.intermediate.isValid, isTrue);
      expect(GameConfig.expert.isValid, isTrue);
    });

    test('rejects zero mines and all-mine boards', () {
      expect(const GameConfig(rows: 5, cols: 5, mines: 0).isValid, isFalse);
      expect(const GameConfig(rows: 5, cols: 5, mines: 25).isValid, isFalse);
      expect(const GameConfig(rows: 0, cols: 5, mines: 1).isValid, isFalse);
    });

    test('neighbour counts at corner, edge and centre', () {
      const c = GameConfig(rows: 5, cols: 5, mines: 1);
      expect(c.neighbors(0).length, equals(3));
      expect(c.neighbors(24).length, equals(3));
      expect(c.neighbors(2).length, equals(5));
      expect(c.neighbors(12).length, equals(8));
    });

    test('neighbours do not wrap around rows', () {
      const c = GameConfig(rows: 3, cols: 3, mines: 1);
      expect(c.neighbors(2).contains(3), isFalse);
      expect(c.neighbors(3).contains(2), isFalse);
    });

    test('clampedCustom enforces limits', () {
      final c = const GameConfig(
        rows: 2,
        cols: 99,
        mines: 9999,
      ).clampedCustom();
      expect(c.rows, equals(GameConfig.minSide));
      expect(c.cols, equals(GameConfig.maxCols));
      expect(c.mines, equals(GameConfig.maxMinesFor(c.rows, c.cols)));
    });
  });

  group('newGame', () {
    test('creates a ready board without mines', () {
      final s = engine.newGame(GameConfig.beginner);
      expect(s.status, equals(GameStatus.ready));
      expect(s.cells.length, equals(81));
      expect(mineCount(s), equals(0));
      expect(s.flags, equals(0));
      expect(s.minesLeft, equals(10));
    });

    test('throws on invalid configuration', () {
      expect(
        () => engine.newGame(const GameConfig(rows: 3, cols: 3, mines: 9)),
        throwsArgumentError,
      );
    });
  });

  group('mine placement', () {
    test('places exactly the configured mines for every preset', () {
      for (final config in [
        GameConfig.beginner,
        GameConfig.intermediate,
        GameConfig.expert,
      ]) {
        final s = engine.reveal(engine.newGame(config), config.index(1, 1));
        expect(mineCount(s), equals(config.mines), reason: '$config');
      }
    });

    test('first click and its neighbours are always safe', () {
      for (var seed = 0; seed < 200; seed++) {
        final e = MinesweeperEngine(random: Random(seed));
        const config = GameConfig.beginner;
        final first = seed % config.cellCount;
        final s = e.reveal(e.newGame(config), first);
        expect(s.cells[first].isMine, isFalse);
        expect(s.status == GameStatus.lost, isFalse);
        for (final n in config.neighbors(first)) {
          expect(s.cells[n].isMine, isFalse, reason: 'seed $seed first $first');
        }
      }
    });

    test('dense board falls back to only the clicked cell being safe', () {
      const config = GameConfig(rows: 3, cols: 3, mines: 8);
      for (var i = 0; i < config.cellCount; i++) {
        final e = MinesweeperEngine(random: Random(i));
        final s = e.reveal(e.newGame(config), i);
        expect(s.cells[i].isMine, isFalse);
        expect(mineCount(s), equals(8));
        expect(s.status, equals(GameStatus.won));
      }
    });

    test('adjacent numbers match the mine layout', () {
      final s = engine.reveal(engine.newGame(GameConfig.expert), 0);
      for (var i = 0; i < s.cells.length; i++) {
        final expected = s.config
            .neighbors(i)
            .where((n) => s.cells[n].isMine)
            .length;
        expect(s.cells[i].adjacent, equals(expected));
      }
    });

    test('same seed gives same layout', () {
      GameState play(int seed) {
        final e = MinesweeperEngine(random: Random(seed));
        return e.reveal(e.newGame(GameConfig.beginner), 40);
      }

      final a = play(7);
      final b = play(7);
      for (var i = 0; i < a.cells.length; i++) {
        expect(a.cells[i], equals(b.cells[i]));
      }
    });
  });

  group('reveal', () {
    // 5x5, mines in the whole centre column (index % 5 == 2).
    const config = GameConfig(rows: 5, cols: 5, mines: 5);
    final columnMines = {2, 7, 12, 17, 22};

    test('numbered cell reveals only itself', () {
      final s = GameState.fromMines(config, columnMines);
      final r = engine.reveal(s, 1);
      expect(r.revealed, equals(1));
      expect(r.cells[1].revealed, isTrue);
      expect(r.cells[0].revealed, isFalse);
      expect(r.status, equals(GameStatus.playing));
    });

    test('zero cell flood reveals the connected open area and its border', () {
      final s = GameState.fromMines(config, columnMines);
      final r = engine.reveal(s, 0);
      expect(r.revealed, equals(10));
      for (var row = 0; row < 5; row++) {
        expect(r.cellAt(row, 0).revealed, isTrue);
        expect(r.cellAt(row, 1).revealed, isTrue);
        expect(r.cellAt(row, 2).revealed, isFalse);
        expect(r.cellAt(row, 3).revealed, isFalse);
      }
      expect(r.status, equals(GameStatus.playing));
    });

    test('flags stop the flood fill', () {
      var s = GameState.fromMines(config, columnMines);
      s = engine.toggleMark(s, 5);
      final r = engine.reveal(s, 0);
      expect(r.cells[5].revealed, isFalse);
      expect(r.cells[5].isFlagged, isTrue);
      // The flag blocks the only open path down column 0: only 0, 1 and 6 open.
      expect(r.revealed, equals(3));
      expect(r.cells[10].revealed, isFalse);
    });

    test('large boards flood without stack overflow', () {
      const big = GameConfig(rows: 200, cols: 200, mines: 1);
      final s = GameState.fromMines(big, {0});
      final r = engine.reveal(s, big.cellCount - 1);
      expect(r.status, equals(GameStatus.won));
      expect(r.revealed, equals(big.cellCount - 1));
    });

    test('revealing a revealed or flagged cell is a no-op', () {
      var s = GameState.fromMines(config, columnMines);
      s = engine.reveal(s, 1);
      expect(identical(engine.reveal(s, 1), s), isTrue);
      s = engine.toggleMark(s, 3);
      expect(identical(engine.reveal(s, 3), s), isTrue);
    });

    test('out of range index is ignored', () {
      final s = GameState.fromMines(config, columnMines);
      expect(identical(engine.reveal(s, -1), s), isTrue);
      expect(identical(engine.reveal(s, 25), s), isTrue);
    });
  });

  group('flags and counters', () {
    const config = GameConfig(rows: 5, cols: 5, mines: 3);

    test('flag and unflag update the counter', () {
      var s = GameState.fromMines(config, {0, 1, 2});
      s = engine.toggleMark(s, 10);
      expect(s.flags, equals(1));
      expect(s.minesLeft, equals(2));
      s = engine.toggleMark(s, 10);
      expect(s.flags, equals(0));
      expect(s.minesLeft, equals(3));
    });

    test('minesLeft can go negative when over-flagging', () {
      var s = GameState.fromMines(config, {0, 1, 2});
      for (var i = 10; i < 15; i++) {
        s = engine.toggleMark(s, i);
      }
      expect(s.minesLeft, equals(-2));
    });

    test('question marks cycle only when enabled', () {
      var s = GameState.fromMines(config, {0, 1, 2});
      s = engine.toggleMark(s, 10, allowQuestion: true);
      expect(s.cells[10].mark, equals(CellMark.flag));
      s = engine.toggleMark(s, 10, allowQuestion: true);
      expect(s.cells[10].mark, equals(CellMark.question));
      expect(s.flags, equals(0));
      s = engine.toggleMark(s, 10, allowQuestion: true);
      expect(s.cells[10].mark, equals(CellMark.none));

      s = engine.toggleMark(s, 11);
      s = engine.toggleMark(s, 11);
      expect(s.cells[11].mark, equals(CellMark.none));
    });

    test('revealed cells cannot be flagged', () {
      var s = GameState.fromMines(config, {0, 1, 2});
      s = engine.reveal(s, 24);
      final r = engine.toggleMark(s, 24);
      expect(identical(r, s), isTrue);
    });

    test('flags can be placed before the first click', () {
      var s = engine.newGame(GameConfig.beginner);
      s = engine.toggleMark(s, 0);
      expect(s.status, equals(GameStatus.ready));
      expect(s.flags, equals(1));
      s = engine.reveal(s, 40);
      expect(s.cells[0].isFlagged, isTrue);
      expect(s.flags, equals(1));
    });

    test('revealing a question-marked cell clears the mark', () {
      var s = GameState.fromMines(config, {0, 1, 2});
      s = engine.toggleMark(s, 20);
      s = engine.toggleMark(s, 20, allowQuestion: true);
      expect(s.cells[20].mark, equals(CellMark.question));
      s = engine.reveal(s, 20);
      expect(s.cells[20].revealed, isTrue);
      expect(s.cells[20].mark, equals(CellMark.none));
    });
  });

  group('win and loss', () {
    const config = GameConfig(rows: 3, cols: 3, mines: 1);

    test('revealing a mine loses and exposes mines', () {
      final s = GameState.fromMines(
        const GameConfig(rows: 3, cols: 3, mines: 2),
        {0, 8},
      );
      final r = engine.reveal(s, 0);
      expect(r.status, equals(GameStatus.lost));
      expect(r.explodedIndex, equals(0));
      expect(r.cells[8].revealed, isTrue);
    });

    test(
      'flagged mines stay flagged and wrong flags stay visible after loss',
      () {
        const c = GameConfig(rows: 3, cols: 3, mines: 2);
        var s = GameState.fromMines(c, {0, 8});
        s = engine.toggleMark(s, 8); // correct
        s = engine.toggleMark(s, 4); // wrong
        final r = engine.reveal(s, 0);
        expect(r.status, equals(GameStatus.lost));
        expect(r.cells[8].isFlagged, isTrue);
        expect(r.cells[8].revealed, isFalse);
        expect(r.cells[4].isFlagged, isTrue);
        expect(r.cells[4].isMine, isFalse);
      },
    );

    test('revealing all safe cells wins and flags every mine', () {
      var s = GameState.fromMines(config, {0});
      for (var i = 1; i < 9; i++) {
        s = engine.reveal(s, i);
      }
      expect(s.status, equals(GameStatus.won));
      expect(s.flags, equals(1));
      expect(s.cells[0].isFlagged, isTrue);
      expect(s.minesLeft, equals(0));
    });

    test('no actions are possible after the game is over', () {
      final lost = engine.reveal(
        GameState.fromMines(const GameConfig(rows: 3, cols: 3, mines: 2), {
          0,
          8,
        }),
        0,
      );
      expect(identical(engine.reveal(lost, 1), lost), isTrue);
      expect(identical(engine.toggleMark(lost, 1), lost), isTrue);
      expect(identical(engine.chord(lost, 1), lost), isTrue);

      var won = GameState.fromMines(config, {0});
      for (var i = 1; i < 9; i++) {
        won = engine.reveal(won, i);
      }
      expect(identical(engine.reveal(won, 0), won), isTrue);
      expect(identical(engine.toggleMark(won, 0), won), isTrue);
    });
  });

  group('chording', () {
    const config = GameConfig(rows: 3, cols: 3, mines: 1);

    test('opens neighbours when flags match the number', () {
      var s = GameState.fromMines(config, {0});
      s = engine.reveal(s, 4);
      s = engine.toggleMark(s, 0);
      final r = engine.chord(s, 4);
      expect(r.status, equals(GameStatus.won));
      expect(r.revealed, equals(8));
    });

    test('does nothing when flag count differs from the number', () {
      var s = GameState.fromMines(config, {0});
      s = engine.reveal(s, 4);
      expect(identical(engine.chord(s, 4), s), isTrue);
      s = engine.toggleMark(s, 1);
      s = engine.toggleMark(s, 2);
      expect(identical(engine.chord(s, 4), s), isTrue);
    });

    test('a wrong flag makes chording lose the game', () {
      var s = GameState.fromMines(config, {0});
      s = engine.reveal(s, 4);
      s = engine.toggleMark(s, 1); // wrong flag
      final r = engine.chord(s, 4);
      expect(r.status, equals(GameStatus.lost));
      expect(r.explodedIndex, equals(0));
    });

    test('ignores hidden cells and zero cells', () {
      var s = GameState.fromMines(
        const GameConfig(rows: 5, cols: 5, mines: 1),
        {0},
      );
      expect(identical(engine.chord(s, 12), s), isTrue); // hidden
      s = engine.reveal(s, 24);
      expect(identical(engine.chord(s, 24), s), isTrue); // revealed zero
    });
  });

  group('restart', () {
    test('newGame after a finished game resets everything', () {
      var s = GameState.fromMines(
        const GameConfig(rows: 3, cols: 3, mines: 2),
        {0, 8},
      );
      s = engine.reveal(s, 0);
      expect(s.status, equals(GameStatus.lost));
      final fresh = engine.newGame(s.config);
      expect(fresh.status, equals(GameStatus.ready));
      expect(fresh.flags, equals(0));
      expect(fresh.revealed, equals(0));
      expect(fresh.explodedIndex, isNull);
      expect(mineCount(fresh), equals(0));
    });
  });
}
