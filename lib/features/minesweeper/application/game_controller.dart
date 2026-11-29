import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/game_state.dart';
import '../domain/minesweeper_engine.dart';
import 'settings.dart';

/// Engine instance; override in tests for deterministic boards.
final engineProvider = Provider<MinesweeperEngine>(
  (ref) => MinesweeperEngine(),
);

/// Maximum value shown by the timer, like the classic game.
const int kMaxElapsedSeconds = 999;

/// Everything the game UI needs: the board plus timer/pause state.
class GameSession {
  const GameSession({
    required this.game,
    this.elapsed = 0,
    this.paused = false,
    this.newBest = false,
  });

  final GameState game;
  final int elapsed;
  final bool paused;

  /// True when the finished game set a new best time.
  final bool newBest;

  GameSession copyWith({
    GameState? game,
    int? elapsed,
    bool? paused,
    bool? newBest,
  }) {
    return GameSession(
      game: game ?? this.game,
      elapsed: elapsed ?? this.elapsed,
      paused: paused ?? this.paused,
      newBest: newBest ?? this.newBest,
    );
  }
}

/// Owns the current game and its timer. Rebuilds into a fresh game whenever the
/// selected board configuration changes.
class GameController extends Notifier<GameSession> {
  Timer? _timer;

  MinesweeperEngine get _engine => ref.read(engineProvider);

  @override
  GameSession build() {
    final config = ref.watch(settingsProvider.select((s) => s.config));
    ref.onDispose(_stopTimer);
    _stopTimer();
    return GameSession(game: _engine.newGame(config));
  }

  /// Reveals a hidden cell.
  void reveal(int index) {
    if (state.paused) return;
    _apply(_engine.reveal(state.game, index));
  }

  /// Flags / unflags (and cycles question marks when enabled).
  void toggleFlag(int index) {
    if (state.paused) return;
    final allowQuestion = ref.read(settingsProvider).questionMarks;
    _apply(_engine.toggleMark(state.game, index, allowQuestion: allowQuestion));
  }

  /// Chords a revealed number.
  void chord(int index) {
    if (state.paused) return;
    _apply(_engine.chord(state.game, index));
  }

  /// Reveals a hidden cell, or chords a revealed number.
  void primaryAction(int index) {
    final cell = state.game.cells[index];
    if (cell.revealed) {
      chord(index);
    } else {
      reveal(index);
    }
  }

  /// Starts a new game with the current configuration.
  void restart() {
    _stopTimer();
    state = GameSession(game: _engine.newGame(state.game.config));
  }

  /// Pauses or resumes a running game. Ignored in any other status.
  void setPaused(bool paused) {
    if (state.game.status != GameStatus.playing || state.paused == paused) {
      return;
    }
    state = state.copyWith(paused: paused);
    if (paused) {
      _stopTimer();
    } else {
      _startTimer();
    }
  }

  void _apply(GameState next) {
    final previous = state.game;
    if (identical(next, previous)) return;
    state = state.copyWith(game: next);

    if (previous.status == GameStatus.ready &&
        next.status == GameStatus.playing) {
      _startTimer();
    }
    if (next.isOver) {
      _stopTimer();
      if (next.isWon) {
        final difficulty = ref.read(settingsProvider).difficulty;
        final best = ref
            .read(bestTimesProvider.notifier)
            .record(difficulty, state.elapsed);
        state = state.copyWith(newBest: best);
      }
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.elapsed < kMaxElapsedSeconds) {
        state = state.copyWith(elapsed: state.elapsed + 1);
      }
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }
}

final gameControllerProvider = NotifierProvider<GameController, GameSession>(
  GameController.new,
);

/// Keyboard cursor on the board (index), or null when the board has no focus.
class BoardCursor extends Notifier<int?> {
  @override
  int? build() => null;

  // ignore: use_setters_to_change_properties
  void set(int? index) => state = index;
}

final boardCursorProvider = NotifierProvider<BoardCursor, int?>(
  BoardCursor.new,
);
