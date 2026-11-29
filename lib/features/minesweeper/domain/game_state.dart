import 'cell.dart';
import 'game_config.dart';

/// Explicit game phases.
///
/// ready -> playing -> won | lost. `won` and `lost` are terminal.
enum GameStatus { ready, playing, won, lost }

/// Immutable snapshot of a game. Created and transformed only by the engine.
class GameState {
  const GameState({
    required this.config,
    required this.cells,
    this.status = GameStatus.ready,
    this.flags = 0,
    this.revealed = 0,
    this.explodedIndex,
  });

  /// Fresh board: nothing revealed, mines not placed yet (first-click safety).
  factory GameState.initial(GameConfig config) => GameState(
    config: config,
    cells: List<Cell>.unmodifiable(
      List<Cell>.filled(config.cellCount, const Cell()),
    ),
  );

  /// Board with an explicit mine layout (custom/seeded boards and tests).
  factory GameState.fromMines(
    GameConfig config,
    Set<int> mines, {
    GameStatus status = GameStatus.playing,
  }) {
    final cells = <Cell>[];
    for (var i = 0; i < config.cellCount; i++) {
      final isMine = mines.contains(i);
      final adjacent = config.neighbors(i).where(mines.contains).length;
      cells.add(Cell(isMine: isMine, adjacent: adjacent));
    }
    return GameState(
      config: config,
      cells: List<Cell>.unmodifiable(cells),
      status: status,
    );
  }

  final GameConfig config;
  final List<Cell> cells;
  final GameStatus status;

  /// Number of flagged cells (not question marks).
  final int flags;

  /// Number of revealed safe cells.
  final int revealed;

  /// The mine the player detonated, when [status] is [GameStatus.lost].
  final int? explodedIndex;

  bool get isOver => status == GameStatus.won || status == GameStatus.lost;
  bool get isWon => status == GameStatus.won;
  bool get isLost => status == GameStatus.lost;

  /// Mines minus flags; may be negative when over-flagging, like the classic game.
  int get minesLeft => config.mines - flags;

  Cell cellAt(int row, int col) => cells[config.index(row, col)];

  int flaggedNeighbors(int index) =>
      config.neighbors(index).where((n) => cells[n].isFlagged).length;

  GameState copyWith({
    List<Cell>? cells,
    GameStatus? status,
    int? flags,
    int? revealed,
    int? explodedIndex,
  }) {
    return GameState(
      config: config,
      cells: cells ?? this.cells,
      status: status ?? this.status,
      flags: flags ?? this.flags,
      revealed: revealed ?? this.revealed,
      explodedIndex: explodedIndex ?? this.explodedIndex,
    );
  }
}
