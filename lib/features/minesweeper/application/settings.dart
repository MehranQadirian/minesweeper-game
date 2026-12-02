import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/game_config.dart';

/// Overridden in `main()` with the loaded instance (and in tests).
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw StateError('sharedPreferencesProvider must be overridden'),
);

/// User settings (persisted).
class Settings {
  const Settings({
    this.difficulty = Difficulty.beginner,
    this.custom = const GameConfig(rows: 12, cols: 12, mines: 25),
    this.questionMarks = false,
    this.themeMode = ThemeMode.system,
    this.seenHelp = false,
    this.glass = false,
  });

  final Difficulty difficulty;
  final GameConfig custom;
  final bool questionMarks;
  final ThemeMode themeMode;
  final bool seenHelp;

  /// Neomorphism + glassmorphism hybrid look (pure neomorphism when false).
  final bool glass;

  /// The board configuration implied by the settings.
  GameConfig get config => difficulty.preset ?? custom;

  Settings copyWith({
    Difficulty? difficulty,
    GameConfig? custom,
    bool? questionMarks,
    ThemeMode? themeMode,
    bool? seenHelp,
    bool? glass,
  }) {
    return Settings(
      difficulty: difficulty ?? this.difficulty,
      custom: custom ?? this.custom,
      questionMarks: questionMarks ?? this.questionMarks,
      themeMode: themeMode ?? this.themeMode,
      seenHelp: seenHelp ?? this.seenHelp,
      glass: glass ?? this.glass,
    );
  }
}

class SettingsController extends Notifier<Settings> {
  static const _kDifficulty = 'difficulty';
  static const _kRows = 'custom.rows';
  static const _kCols = 'custom.cols';
  static const _kMines = 'custom.mines';
  static const _kQuestion = 'questionMarks';
  static const _kTheme = 'themeMode';
  static const _kHelp = 'seenHelp';
  static const _kGlass = 'glass';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  Settings build() {
    final p = _prefs;
    final custom = GameConfig(
      rows: p.getInt(_kRows) ?? 12,
      cols: p.getInt(_kCols) ?? 12,
      mines: p.getInt(_kMines) ?? 25,
    ).clampedCustom();
    return Settings(
      difficulty:
          Difficulty.values.asNameMap()[p.getString(_kDifficulty)] ??
          Difficulty.beginner,
      custom: custom,
      questionMarks: p.getBool(_kQuestion) ?? false,
      themeMode:
          ThemeMode.values.asNameMap()[p.getString(_kTheme)] ??
          ThemeMode.system,
      seenHelp: p.getBool(_kHelp) ?? false,
      glass: p.getBool(_kGlass) ?? false,
    );
  }

  void setDifficulty(Difficulty value) {
    if (value == state.difficulty) return;
    state = state.copyWith(difficulty: value);
    _prefs.setString(_kDifficulty, value.name);
  }

  void setCustom(GameConfig value) {
    final clamped = value.clampedCustom();
    state = state.copyWith(custom: clamped);
    _prefs
      ..setInt(_kRows, clamped.rows)
      ..setInt(_kCols, clamped.cols)
      ..setInt(_kMines, clamped.mines);
  }

  void setQuestionMarks(bool value) {
    state = state.copyWith(questionMarks: value);
    _prefs.setBool(_kQuestion, value);
  }

  void setThemeMode(ThemeMode value) {
    state = state.copyWith(themeMode: value);
    _prefs.setString(_kTheme, value.name);
  }

  void setGlass(bool value) {
    if (value == state.glass) return;
    state = state.copyWith(glass: value);
    _prefs.setBool(_kGlass, value);
  }

  void markHelpSeen() {
    if (state.seenHelp) return;
    state = state.copyWith(seenHelp: true);
    _prefs.setBool(_kHelp, true);
  }
}

final settingsProvider = NotifierProvider<SettingsController, Settings>(
  SettingsController.new,
);

/// Best times in seconds per preset difficulty (persisted).
class BestTimesController extends Notifier<Map<Difficulty, int>> {
  String _key(Difficulty d) => 'best.${d.name}';

  @override
  Map<Difficulty, int> build() {
    final p = ref.read(sharedPreferencesProvider);
    return {
      for (final d in Difficulty.values)
        if (d != Difficulty.custom && p.getInt(_key(d)) != null)
          d: p.getInt(_key(d))!,
    };
  }

  /// Records [seconds] and returns true when it is a new best time.
  bool record(Difficulty difficulty, int seconds) {
    if (difficulty == Difficulty.custom) return false;
    final current = state[difficulty];
    if (current != null && current <= seconds) return false;
    state = {...state, difficulty: seconds};
    ref.read(sharedPreferencesProvider).setInt(_key(difficulty), seconds);
    return true;
  }
}

final bestTimesProvider =
    NotifierProvider<BestTimesController, Map<Difficulty, int>>(
      BestTimesController.new,
    );
