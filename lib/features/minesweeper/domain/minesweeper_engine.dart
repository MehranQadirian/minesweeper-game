import 'dart:math';

import 'cell.dart';
import 'game_config.dart';
import 'game_state.dart';

/// Pure Dart rules engine. No Flutter imports; randomness is injectable.
///
/// Every operation returns a new [GameState], or the *same instance* when the
/// action is invalid or has no effect (callers can use `identical` to detect it).
///
/// First-click policy: the first revealed cell and all its neighbours are mine
/// free (guaranteeing an opening). When the mine count is too high for that,
/// only the clicked cell is guaranteed safe.
class MinesweeperEngine {
  MinesweeperEngine({Random? random}) : _random = random ?? Random();

  final Random _random;

  GameState newGame(GameConfig config) {
    if (!config.isValid) {
      throw ArgumentError.value(
        config,
        'config',
        'Invalid board configuration',
      );
    }
    return GameState.initial(config);
  }

  /// Reveals the cell at [index]; flood-reveals when it has no adjacent mines.
  GameState reveal(GameState state, int index) {
    if (state.isOver || !state.config.contains(index)) return state;
    final cell = state.cells[index];
    if (cell.revealed || cell.isFlagged) return state;

    final cells = List<Cell>.of(state.cells);
    if (state.status == GameStatus.ready) {
      _placeMines(state.config, cells, index);
    }
    return _resolve(state, cells, [index]);
  }

  /// Cycles none -> flag -> (question ->) none on a hidden cell.
  GameState toggleMark(
    GameState state,
    int index, {
    bool allowQuestion = false,
  }) {
    if (state.isOver || !state.config.contains(index)) return state;
    final cell = state.cells[index];
    if (cell.revealed) return state;

    final next = switch (cell.mark) {
      CellMark.none => CellMark.flag,
      CellMark.flag => allowQuestion ? CellMark.question : CellMark.none,
      CellMark.question => CellMark.none,
    };
    final cells = List<Cell>.of(state.cells);
    cells[index] = cell.copyWith(mark: next);
    var flags = state.flags;
    if (next == CellMark.flag) flags++;
    if (cell.mark == CellMark.flag) flags--;
    return state.copyWith(cells: List<Cell>.unmodifiable(cells), flags: flags);
  }

  /// Chording: on a revealed number whose adjacent flag count equals the
  /// number, reveals all other hidden neighbours. Wrong flags cause a loss.
  GameState chord(GameState state, int index) {
    if (state.isOver || !state.config.contains(index)) return state;
    final cell = state.cells[index];
    if (!cell.revealed || cell.adjacent == 0) return state;
    if (state.flaggedNeighbors(index) != cell.adjacent) return state;

    final targets = state.config
        .neighbors(index)
        .where((n) => !state.cells[n].revealed && !state.cells[n].isFlagged)
        .toList();
    if (targets.isEmpty) return state;
    return _resolve(state, List<Cell>.of(state.cells), targets);
  }

  // ---------------------------------------------------------------------------

  void _placeMines(GameConfig config, List<Cell> cells, int safeIndex) {
    var protectedCells = <int>{safeIndex, ...config.neighbors(safeIndex)};
    if (config.cellCount - protectedCells.length < config.mines) {
      protectedCells = {safeIndex};
    }
    final candidates = <int>[
      for (var i = 0; i < config.cellCount; i++)
        if (!protectedCells.contains(i)) i,
    ]..shuffle(_random);
    final mines = candidates.take(config.mines).toSet();

    for (var i = 0; i < config.cellCount; i++) {
      final adjacent = config.neighbors(i).where(mines.contains).length;
      cells[i] = cells[i].copyWith(
        isMine: mines.contains(i),
        adjacent: adjacent,
      );
    }
  }

  /// Reveals [starts] (iterative flood fill, no recursion) and derives the
  /// resulting status.
  GameState _resolve(GameState state, List<Cell> cells, List<int> starts) {
    final config = state.config;
    var newlyRevealed = 0;
    int? exploded;

    final stack = List<int>.of(starts);
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      final cell = cells[i];
      if (cell.revealed || cell.isFlagged) continue;
      if (cell.isMine) {
        exploded ??= i;
        cells[i] = cell.copyWith(revealed: true, mark: CellMark.none);
        continue;
      }
      cells[i] = cell.copyWith(revealed: true, mark: CellMark.none);
      newlyRevealed++;
      if (cell.adjacent == 0) {
        // Inline neighbour walk: no per-cell list allocation, and already
        // revealed / flagged cells are never pushed again.
        final r = i ~/ config.cols;
        final c = i % config.cols;
        for (var dr = -1; dr <= 1; dr++) {
          final nr = r + dr;
          if (nr < 0 || nr >= config.rows) continue;
          for (var dc = -1; dc <= 1; dc++) {
            final nc = c + dc;
            if ((dr == 0 && dc == 0) || nc < 0 || nc >= config.cols) continue;
            final n = nr * config.cols + nc;
            final nb = cells[n];
            if (!nb.revealed && !nb.isFlagged) stack.add(n);
          }
        }
      }
    }

    final revealed = state.revealed + newlyRevealed;

    if (exploded != null) {
      for (var i = 0; i < cells.length; i++) {
        final c = cells[i];
        if (c.isMine && !c.revealed && !c.isFlagged) {
          cells[i] = c.copyWith(revealed: true, mark: CellMark.none);
        }
      }
      return GameState(
        config: config,
        cells: List<Cell>.unmodifiable(cells),
        status: GameStatus.lost,
        flags: state.flags,
        revealed: revealed,
        explodedIndex: exploded,
      );
    }

    if (revealed == config.cellCount - config.mines) {
      for (var i = 0; i < cells.length; i++) {
        final c = cells[i];
        if (c.isMine) cells[i] = c.copyWith(mark: CellMark.flag);
      }
      return GameState(
        config: config,
        cells: List<Cell>.unmodifiable(cells),
        status: GameStatus.won,
        flags: config.mines,
        revealed: revealed,
      );
    }

    return GameState(
      config: config,
      cells: List<Cell>.unmodifiable(cells),
      status: GameStatus.playing,
      flags: state.flags,
      revealed: revealed,
    );
  }
}
