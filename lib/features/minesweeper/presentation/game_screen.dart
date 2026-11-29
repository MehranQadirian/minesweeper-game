import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/neo_theme.dart';
import '../../../core/design/neo_widgets.dart';
import '../application/game_controller.dart';
import '../application/settings.dart';
import '../domain/game_state.dart';
import 'widgets/game_header.dart';
import 'widgets/help_dialog.dart';
import 'widgets/mine_board.dart';
import 'widgets/pause_overlay.dart';
import 'widgets/result_banner.dart';
import 'widgets/settings_panel.dart';

/// Width from which the settings live in a permanent side panel.
const double kWideLayoutMinWidth = 840;

bool get _isTouchPlatform =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS;

/// Top-level screen: adaptive shell around header, board and settings.
class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final settings = ref.read(settingsProvider);
      if (!settings.seenHelp) {
        ref.read(settingsProvider.notifier).markHelpSeen();
        showHelpDialog(context);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Pause a running game when the app goes to the background / is minimised.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      ref.read(gameControllerProvider.notifier).setPaused(true);
    }
  }

  void _openSettingsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.neo.surface,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            NeoSpacing.lg,
            0,
            NeoSpacing.lg,
            NeoSpacing.lg,
          ),
          child: const SettingsPanel(),
        ),
      ),
    );
  }

  void _togglePause() {
    final session = ref.read(gameControllerProvider);
    ref.read(gameControllerProvider.notifier).setPaused(!session.paused);
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.read(gameControllerProvider.notifier);
    final (status, paused) = ref.watch(
      gameControllerProvider.select((s) => (s.game.status, s.paused)),
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.f2): controller.restart,
        const SingleActivator(LogicalKeyboardKey.keyN, control: true):
            controller.restart,
        const SingleActivator(LogicalKeyboardKey.keyP): _togglePause,
      },
      // Android back: pause a running game first, a second back exits.
      child: PopScope(
        canPop: !(status == GameStatus.playing && !paused),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) controller.setPaused(true);
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= kWideLayoutMinWidth;
                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 320,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(NeoSpacing.lg),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Expanded(child: _Title()),
                                    _HelpButton(),
                                  ],
                                ),
                                const SizedBox(height: NeoSpacing.lg),
                                const SettingsPanel(),
                              ],
                            ),
                          ),
                        ),
                        const Expanded(child: _PlayArea()),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          NeoSpacing.md,
                          NeoSpacing.sm,
                          NeoSpacing.md,
                          0,
                        ),
                        child: Row(
                          children: [
                            const Expanded(child: _Title()),
                            NeoButton(
                              semanticLabel: 'Difficulty and settings',
                              tooltip: 'Settings',
                              onPressed: _openSettingsSheet,
                              child: const Icon(Icons.tune, size: 22),
                            ),
                            const SizedBox(width: NeoSpacing.sm),
                            _HelpButton(),
                          ],
                        ),
                      ),
                      const Expanded(child: _PlayArea()),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        'Minesweeper',
        style: TextStyle(
          color: context.neo.textPrimary,
          fontSize: 24,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _HelpButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return NeoButton(
      semanticLabel: 'How to play',
      tooltip: 'How to play',
      onPressed: () => showHelpDialog(context),
      child: const Icon(Icons.question_mark, size: 22),
    );
  }
}

/// Header, result banner, pause button and the board viewport.
class _PlayArea extends ConsumerWidget {
  const _PlayArea();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(gameControllerProvider.notifier);
    final (status, paused) = ref.watch(
      gameControllerProvider.select((s) => (s.game.status, s.paused)),
    );

    return Padding(
      padding: const EdgeInsets.all(NeoSpacing.md),
      child: Column(
        children: [
          const GameHeader(),
          const SizedBox(height: NeoSpacing.sm),
          const ResultBanner(),
          if (status == GameStatus.playing)
            Padding(
              padding: const EdgeInsets.only(top: NeoSpacing.sm),
              child: NeoButton(
                semanticLabel: paused ? 'Resume game' : 'Pause game',
                tooltip: paused ? 'Resume (P)' : 'Pause (P)',
                onPressed: () => controller.setPaused(!paused),
                child: Icon(paused ? Icons.play_arrow : Icons.pause, size: 22),
              ),
            ),
          const SizedBox(height: NeoSpacing.md),
          Expanded(
            child: _BoardViewport(
              paused: paused,
              onResume: () => controller.setPaused(false),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sizes the board to the available space. Boards that cannot fit at the
/// minimum cell size become pannable and zoomable.
class _BoardViewport extends ConsumerWidget {
  const _BoardViewport({required this.paused, required this.onResume});

  final bool paused;
  final VoidCallback onResume;

  static const double _boardPadding = 2 * (NeoSpacing.sm + NeoSpacing.xs);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(
      gameControllerProvider.select((s) => s.game.config),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Reserve room for the floating shadow of the board surface.
        final availW = (constraints.maxWidth - 24).clamp(0.0, double.infinity);
        final availH = (constraints.maxHeight - 24).clamp(0.0, double.infinity);
        final fit = ((availW - _boardPadding) / config.cols).clamp(
          0.0,
          double.infinity,
        );
        final fitH = ((availH - _boardPadding) / config.rows).clamp(
          0.0,
          double.infinity,
        );
        final minCell = _isTouchPlatform ? 30.0 : 22.0;
        final cell = (fit < fitH ? fit : fitH).floorToDouble().clamp(
          minCell,
          44.0,
        );

        final boardW = cell * config.cols + _boardPadding;
        final boardH = cell * config.rows + _boardPadding;

        if (paused) {
          return Center(
            child: SizedBox(
              width: boardW.clamp(0.0, availW),
              child: PauseOverlay(onResume: onResume),
            ),
          );
        }

        final board = MineBoard(cellSize: cell);
        if (boardW <= availW && boardH <= availH) {
          return Center(child: board);
        }
        return InteractiveViewer(
          constrained: false,
          minScale: 0.5,
          maxScale: 2.5,
          boundaryMargin: const EdgeInsets.all(48),
          child: Padding(padding: const EdgeInsets.all(12), child: board),
        );
      },
    );
  }
}
