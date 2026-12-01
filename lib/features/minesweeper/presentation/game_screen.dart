import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/neo_theme.dart';
import '../../../core/design/neo_widgets.dart';
import '../application/game_controller.dart';
import '../application/input_state.dart';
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
        'Neo Minesweeper',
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

/// Cell size at 100 % zoom. Large on touch screens (finger-sized targets);
/// the board is then scaled to fit and can be zoomed in further.
double get _baseCell => _isTouchPlatform ? 48.0 : 36.0;

/// Space around the board panel inside the zoomable area (room for its shadow).
const double _contentMargin = 24;

/// Owns the zoom/pan transform of the board and the animated zoom buttons.
class BoardZoom {
  BoardZoom(TickerProvider vsync)
    : _anim = AnimationController(
        vsync: vsync,
        duration: const Duration(milliseconds: 240),
      ) {
    _anim.addListener(_onTick);
  }

  static const double maxScale = 3.0;

  final TransformationController transform = TransformationController();
  final AnimationController _anim;

  Size _viewport = Size.zero;

  /// Size of the visible area (the board uses it to draw only visible cells).
  Size get viewportSize => _viewport;
  Size _content = Size.zero;
  Object? _layoutKey;
  bool animationsEnabled = true;
  bool _disposed = false;

  double _s0 = 1, _x0 = 0, _y0 = 0, _s1 = 1, _x1 = 0, _y1 = 0;

  void dispose() {
    _disposed = true;
    _anim.dispose();
    transform.dispose();
  }

  double get scale => transform.value.getMaxScaleOnAxis();

  /// Scale at which the whole board is visible.
  double get fitScale => (_viewport.isEmpty || _content.isEmpty)
      ? 1.0
      : math.min(
          _viewport.width / _content.width,
          _viewport.height / _content.height,
        );

  double get minScale => math.max(0.1, math.min(fitScale, 1.0) * 0.85);

  /// Start scale: the whole board if it is reasonably big, otherwise a
  /// comfortable size to pan around at.
  double get _startScale {
    final fit = fitScale;
    if (fit >= 0.55) return fit.clamp(0.55, 1.5);
    return _isTouchPlatform ? 0.7 : 0.6;
  }

  static Matrix4 _matrix(double s, double x, double y) =>
      Matrix4(s, 0, 0, 0, 0, s, 0, 0, 0, 0, 1, 0, x, y, 0, 1);

  void _onTick() {
    final v = Curves.easeOutCubic.transform(_anim.value);
    transform.value = _matrix(
      _s0 + (_s1 - _s0) * v,
      _x0 + (_x1 - _x0) * v,
      _y0 + (_y1 - _y0) * v,
    );
  }

  void _go(double s, double x, double y, {required bool animate}) {
    _anim.stop();
    final from = transform.value;
    final t = from.getTranslation();
    _s0 = from.getMaxScaleOnAxis();
    _x0 = t.x;
    _y0 = t.y;
    _s1 = s;
    _x1 = x;
    _y1 = y;
    if (animate && animationsEnabled) {
      _anim.forward(from: 0);
    } else {
      transform.value = _matrix(s, x, y);
    }
  }

  void _centered(double s, {required bool animate}) => _go(
    s,
    (_viewport.width - _content.width * s) / 2,
    (_viewport.height - _content.height * s) / 2,
    animate: animate,
  );

  /// Called by the viewport on every layout; re-fits when the available space,
  /// board size or game configuration changed (never on a user zoom).
  void layout(Size viewport, Size content, Object key) {
    _viewport = viewport;
    _content = content;
    if (_layoutKey == key) return;
    final first = _layoutKey == null;
    _layoutKey = key;
    if (first) {
      // Nothing listens to the controller yet, so set it synchronously and the
      // very first frame is already correctly zoomed.
      final s = _startScale;
      transform.value = _matrix(
        s,
        (viewport.width - content.width * s) / 2,
        (viewport.height - content.height * s) / 2,
      );
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) _centered(_startScale, animate: true);
      });
    }
  }

  void stopAnimation() => _anim.stop();

  /// Show the whole board.
  void showAll() => _centered(fitScale.clamp(minScale, 1.5), animate: true);

  void zoomBy(double factor) {
    final s = scale;
    final s1 = (s * factor).clamp(minScale, maxScale);
    final f = s1 / s;
    final t = transform.value.getTranslation();
    final cx = _viewport.width / 2;
    final cy = _viewport.height / 2;
    _go(s1, f * (t.x - cx) + cx, f * (t.y - cy) + cy, animate: true);
  }
}

/// Header, result banner, board viewport and the bottom tool bar.
class _PlayArea extends ConsumerStatefulWidget {
  const _PlayArea();

  @override
  ConsumerState<_PlayArea> createState() => _PlayAreaState();
}

class _PlayAreaState extends ConsumerState<_PlayArea>
    with SingleTickerProviderStateMixin {
  late final BoardZoom _zoom = BoardZoom(this);

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.read(gameControllerProvider.notifier);
    final (status, paused) = ref.watch(
      gameControllerProvider.select((s) => (s.game.status, s.paused)),
    );
    _zoom.animationsEnabled =
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

    return Padding(
      padding: const EdgeInsets.all(NeoSpacing.md),
      child: Column(
        children: [
          const GameHeader(),
          const SizedBox(height: NeoSpacing.sm),
          const ResultBanner(),
          const SizedBox(height: NeoSpacing.sm),
          Expanded(
            child: _BoardViewport(
              zoom: _zoom,
              paused: paused,
              onResume: () => controller.setPaused(false),
            ),
          ),
          const SizedBox(height: NeoSpacing.sm),
          _ToolBar(zoom: _zoom, showPause: status == GameStatus.playing),
        ],
      ),
    );
  }
}

/// Flag mode, pause and zoom buttons. Below the board so a thumb reaches them
/// and they never cover cells.
class _ToolBar extends ConsumerWidget {
  const _ToolBar({required this.zoom, required this.showPause});

  final BoardZoom zoom;
  final bool showPause;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final neo = context.neo;
    final controller = ref.read(gameControllerProvider.notifier);
    final paused = ref.watch(gameControllerProvider.select((s) => s.paused));
    final flagMode = ref.watch(flagModeProvider);

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: NeoSpacing.md,
      runSpacing: NeoSpacing.sm,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isTouchPlatform) ...[
              NeoButton(
                selected: flagMode,
                semanticLabel: flagMode
                    ? 'Flag mode on. Tap places flags'
                    : 'Flag mode off. Tap reveals cells',
                tooltip: 'Flag mode: tap places flags, long press reveals',
                onPressed: ref.read(flagModeProvider.notifier).toggle,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.flag,
                      size: 22,
                      color: flagMode ? neo.danger : neo.textPrimary,
                    ),
                    const SizedBox(width: NeoSpacing.sm),
                    Text(
                      flagMode ? 'Flag' : 'Dig',
                      style: TextStyle(
                        color: flagMode ? neo.danger : neo.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: NeoSpacing.sm),
            ],
            if (showPause)
              NeoButton(
                semanticLabel: paused ? 'Resume game' : 'Pause game',
                tooltip: paused ? 'Resume (P)' : 'Pause (P)',
                onPressed: () => controller.setPaused(!paused),
                child: Icon(paused ? Icons.play_arrow : Icons.pause, size: 22),
              ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            NeoButton(
              semanticLabel: 'Zoom out',
              tooltip: 'Zoom out',
              onPressed: paused ? null : () => zoom.zoomBy(1 / 1.3),
              child: const Icon(Icons.zoom_out, size: 24),
            ),
            const SizedBox(width: NeoSpacing.sm),
            NeoButton(
              semanticLabel: 'Show whole board',
              tooltip: 'Fit board to screen',
              onPressed: paused ? null : zoom.showAll,
              child: const Icon(Icons.fit_screen, size: 22),
            ),
            const SizedBox(width: NeoSpacing.sm),
            NeoButton(
              semanticLabel: 'Zoom in',
              tooltip: 'Zoom in',
              onPressed: paused ? null : () => zoom.zoomBy(1.3),
              child: const Icon(Icons.zoom_in, size: 24),
            ),
          ],
        ),
      ],
    );
  }
}

/// The zoomable, pannable board area. Pinch or scroll wheel to zoom, drag to
/// pan; the tool bar offers buttons for the same.
class _BoardViewport extends ConsumerWidget {
  const _BoardViewport({
    required this.zoom,
    required this.paused,
    required this.onResume,
  });

  final BoardZoom zoom;
  final bool paused;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(
      gameControllerProvider.select((s) => s.game.config),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final cell = _baseCell;
        final boardW = cell * config.cols + 2 * kBoardPadding;
        final boardH = cell * config.rows + 2 * kBoardPadding;
        final content = Size(
          boardW + 2 * _contentMargin,
          boardH + 2 * _contentMargin,
        );
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);

        if (paused) {
          return Center(
            child: SizedBox(
              width: math.min(boardW, viewport.width),
              child: PauseOverlay(onResume: onResume),
            ),
          );
        }

        zoom.layout(viewport, content, (config, viewport));

        return ClipRect(
          child: InteractiveViewer(
            transformationController: zoom.transform,
            constrained: false,
            minScale: zoom.minScale,
            maxScale: BoardZoom.maxScale,
            boundaryMargin: const EdgeInsets.all(160),
            onInteractionStart: (_) => zoom.stopAnimation(),
            child: Padding(
              padding: const EdgeInsets.all(_contentMargin),
              child: MineBoard(
                cellSize: cell,
                viewTransform: zoom.transform,
                viewportSize: () => zoom.viewportSize,
                viewOrigin: const Offset(
                  _contentMargin + kBoardPadding,
                  _contentMargin + kBoardPadding,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
