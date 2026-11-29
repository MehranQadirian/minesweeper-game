/// Difficulty presets. [custom] uses user supplied dimensions.
enum Difficulty {
  beginner,
  intermediate,
  expert,
  custom;

  GameConfig? get preset => switch (this) {
    Difficulty.beginner => GameConfig.beginner,
    Difficulty.intermediate => GameConfig.intermediate,
    Difficulty.expert => GameConfig.expert,
    Difficulty.custom => null,
  };
}

/// Board dimensions and mine count.
class GameConfig {
  const GameConfig({
    required this.rows,
    required this.cols,
    required this.mines,
  });

  static const beginner = GameConfig(rows: 9, cols: 9, mines: 10);
  static const intermediate = GameConfig(rows: 16, cols: 16, mines: 40);
  static const expert = GameConfig(rows: 16, cols: 30, mines: 99);

  /// Limits for the custom difficulty UI (same as classic Windows).
  static const minSide = 8;
  static const maxRows = 24;
  static const maxCols = 30;

  final int rows;
  final int cols;
  final int mines;

  int get cellCount => rows * cols;

  /// A board is valid when at least one safe cell and one mine exist.
  bool get isValid => rows >= 1 && cols >= 1 && mines >= 1 && mines < cellCount;

  bool contains(int index) => index >= 0 && index < cellCount;

  int index(int row, int col) => row * cols + col;
  int rowOf(int index) => index ~/ cols;
  int colOf(int index) => index % cols;

  /// Indices of the up to 8 neighbours of [index].
  List<int> neighbors(int index) {
    final r = rowOf(index);
    final c = colOf(index);
    final result = <int>[];
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final nr = r + dr;
        final nc = c + dc;
        if (nr < 0 || nr >= rows || nc < 0 || nc >= cols) continue;
        result.add(nr * cols + nc);
      }
    }
    return result;
  }

  /// Largest mine count offered for custom boards of this size.
  static int maxMinesFor(int rows, int cols) => (rows - 1) * (cols - 1);

  /// Returns a copy clamped to the custom-board limits.
  GameConfig clampedCustom() {
    final r = rows.clamp(minSide, maxRows);
    final c = cols.clamp(minSide, maxCols);
    final m = mines.clamp(1, maxMinesFor(r, c));
    return GameConfig(rows: r, cols: c, mines: m);
  }

  GameConfig copyWith({int? rows, int? cols, int? mines}) => GameConfig(
    rows: rows ?? this.rows,
    cols: cols ?? this.cols,
    mines: mines ?? this.mines,
  );

  @override
  bool operator ==(Object other) =>
      other is GameConfig &&
      other.rows == rows &&
      other.cols == cols &&
      other.mines == mines;

  @override
  int get hashCode => Object.hash(rows, cols, mines);

  @override
  String toString() => 'GameConfig(${rows}x$cols, $mines mines)';
}
