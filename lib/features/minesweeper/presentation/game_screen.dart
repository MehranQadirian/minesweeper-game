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
///
/// Stability rules (each one fixes a "board jumps / suddenly zooms out" bug):
///  * A re-fit happens ONLY when the game configuration changes. Viewport size
///    changes (result banner animating, window resize, keyboard, rotation)
///    just shift the view so the point at the viewport centre stays put.
///  * Pan is unbounded while the finger is down; on release the view is eased
///    back so that part of the board always stays on screen. No fling, so
///    nothing fights the settle animation.
///  * Button zooms chain from the animation target, not the half-way value.
///  * Every user gesture stops a running animation first.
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
  Object? _configKey;
  bool animationsEnabled = true;
  bool _disposed = false;
  bool _pendingFit = false;
  Size _pendingShift = Size.zero;
  bool _shiftScheduled = false;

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

  /// Called by the viewport on every layout. [configKey] identifies the game
  /// configuration; only a change of it re-fits the board.
  void layout(Size viewport, Size content, Object configKey) {
    final old = _viewport;
    _viewport = viewport;
    _content = content;
    if (_configKey == null) {
      _configKey = configKey;
      // Nothing listens to the controller yet, so set it synchronously and the
      // very first frame is already correctly zoomed.
      final s = _startScale;
      transform.value = _matrix(
        s,
        (viewport.width - content.width * s) / 2,
        (viewport.height - content.height * s) / 2,
      );
      return;
    }
    if (_configKey != configKey) {
      _configKey = configKey;
      if (!_pendingFit) {
        _pendingFit = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _pendingFit = false;
          if (!_disposed) _centered(_startScale, animate: true);
        });
      }
      return;
    }
    if (old != viewport && !old.isEmpty) {
      // Keep whatever is at the viewport centre where it is.
      _pendingShift += Size(
        (viewport.width - old.width) / 2,
        (viewport.height - old.height) / 2,
      );
      if (!_shiftScheduled) {
        _shiftScheduled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _shiftScheduled = false;
          final d = _pendingShift;
          _pendingShift = Size.zero;
          if (_disposed || _pendingFit) return;
          if (_anim.isAnimating) {
            _x0 += d.width;
            _x1 += d.width;
            _y0 += d.height;
            _y1 += d.height;
            return;
          }
          final t = transform.value.getTranslation();
          transform.value = _matrix(scale, t.x + d.width, t.y + d.height);
          settle(animate: false);
        });
      }
    }
  }

  /// A gesture begins: stop any running animation.
  void stopAnimation() => _anim.stop();

  /// Keeps at least a quarter of the board (min 96 px) on screen. Called when
  /// a gesture ends so a pan can never lose the board.
  void settle({bool animate = true}) {
    if (_disposed || _viewport.isEmpty) return;
    final s = scale;
    final t = transform.value.getTranslation();
    double fix(double pos, double content, double view) {
      final size = content * s;
      final keep = math.min(math.max(96.0, size * 0.25), math.min(size, view));
      return pos.clamp(keep - size, view - keep).toDouble();
    }

    final x = fix(t.x, _content.width, _viewport.width);
    final y = fix(t.y, _content.height, _viewport.height);
    if ((x - t.x).abs() < 0.5 && (y - t.y).abs() < 0.5) return;
    _go(s, x, y, animate: animate);
  }

  /// Show the whole board.
  void showAll() => _centered(fitScale.clamp(minScale, 1.5), animate: true);

  void zoomBy(double factor) {
    // Chain from where a running animation is heading, not where it is now.
    final animating = _anim.isAnimating;
    final s = animating ? _s1 : scale;
    final t = transform.value.getTranslation();
    final tx = animating ? _x1 : t.x;
    final ty = animating ? _y1 : t.y;
    final s1 = (s * factor).clamp(minScale, maxScale);
    final f = s1 / s;
    final cx = _viewport.width / 2;
    final cy = _viewport.height / 2;
    if (animating) {
      // Re-base the animation from the current value to the new target.
      final from = transform.value;
      final ft = from.getTranslation();
      _anim.stop();
      _s0 = from.getMaxScaleOnAxis();
      _x0 = ft.x;
      _y0 = ft.y;
      _s1 = s1;
      _x1 = f * (tx - cx) + cx;
      _y1 = f * (ty - cy) + cy;
      _anim.forward(from: 0);
      return;
    }
    _go(s1, f * (tx - cx) + cx, f * (ty - cy) + cy, animate: true);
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

        zoom.layout(viewport, content, config);

        return ClipRect(
          child: InteractiveViewer(
            transformationController: zoom.transform,
            constrained: false,
            minScale: zoom.minScale,
            maxScale: BoardZoom.maxScale,
            boundaryMargin: const EdgeInsets.all(double.infinity),
            scaleFactor: 600,
            interactionEndFrictionCoefficient: 1e-9,
            onInteractionStart: (_) => zoom.stopAnimation(),
            onInteractionEnd: (_) => zoom.settle(),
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
