import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/design/neo_theme.dart';
import 'core/design/neo_widgets.dart';
import 'features/minesweeper/application/settings.dart';
import 'features/minesweeper/presentation/game_screen.dart';

/// Root widget: wires theme mode from settings and shows the game.
class MinesweeperApp extends ConsumerWidget {
  const MinesweeperApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    final glass = ref.watch(settingsProvider.select((s) => s.glass));
    return MaterialApp(
      title: 'Neo Minesweeper',
      debugShowCheckedModeBanner: false,
      theme: buildNeoThemeData(glass ? NeoTheme.lightGlass : NeoTheme.light),
      darkTheme: buildNeoThemeData(glass ? NeoTheme.darkGlass : NeoTheme.dark),
      themeMode: themeMode,
      builder: (context, child) =>
          glass ? NeoBackdrop(child: child!) : child!,
      home: const GameScreen(),
    );
  }
}
