/// Marker a player can put on a hidden cell.
enum CellMark { none, flag, question }

/// One board cell. Immutable; the engine replaces cells instead of mutating.
class Cell {
  const Cell({
    this.isMine = false,
    this.adjacent = 0,
    this.revealed = false,
    this.mark = CellMark.none,
  });

  final bool isMine;

  /// Number of mines in the (up to) 8 neighbouring cells.
  final int adjacent;
  final bool revealed;
  final CellMark mark;

  bool get isFlagged => mark == CellMark.flag;

  Cell copyWith({bool? isMine, int? adjacent, bool? revealed, CellMark? mark}) {
    return Cell(
      isMine: isMine ?? this.isMine,
      adjacent: adjacent ?? this.adjacent,
      revealed: revealed ?? this.revealed,
      mark: mark ?? this.mark,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Cell &&
      other.isMine == isMine &&
      other.adjacent == adjacent &&
      other.revealed == revealed &&
      other.mark == mark;

  @override
  int get hashCode => Object.hash(isMine, adjacent, revealed, mark);

  @override
  String toString() =>
      'Cell(mine: $isMine, adj: $adjacent, revealed: $revealed, mark: $mark)';
}
