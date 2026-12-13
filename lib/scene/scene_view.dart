import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:video_player/video_player.dart';

import '../model/animation_eval.dart';
import '../model/project.dart';
import '../platform/video_source.dart';
import 'layer_painters.dart';
import 'runtime.dart';

/// Drives the clock + runtime with a single ticker.
class SceneHost extends StatefulWidget {
  const SceneHost({super.key, required this.project, required this.clock, required this.runtime, required this.child});
  final Project Function() project;
  final SceneClock clock;
  final SceneRuntime runtime;
  final Widget child;

  @override
  State<SceneHost> createState() => _SceneHostState();
}

class _SceneHostState extends State<SceneHost> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  void _tick(Duration e) {
    final dt = ((e - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = e;
    final p = widget.project();
    widget.clock
      ..duration = p.duration
      ..loop = p.loop;
    widget.clock.tick(dt);
    widget.runtime.update(dt, p, widget.clock.t);
    widget.runtime.frame.tick();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Renders all layers at stage resolution.
class StageView extends StatelessWidget {
  const StageView({
    super.key,
    required this.project,
    required this.runtime,
    required this.clock,
    this.showBackground = true,
    this.editor = false,
  });
  final Project project;
  final SceneRuntime runtime;
  final SceneClock clock;
  final bool showBackground;
  final bool editor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: project.width,
      height: project.height,
      child: Stack(
        clipBehavior: editor ? Clip.hardEdge : Clip.none,
        children: [
          if (showBackground)
            Positioned.fill(child: BackgroundView(project: project, runtime: runtime, clock: clock)),
          for (final l in project.layers)
            LayerView(key: ValueKey(l.id), layer: l, project: project, runtime: runtime, clock: clock, editor: editor),
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: FxPainter(runtime)))),
        ],
      ),
    );
  }
}

class LayerView extends StatelessWidget {
  const LayerView({
    super.key,
    required this.layer,
    required this.project,
    required this.runtime,
    required this.clock,
    this.editor = false,
  });
  final Layer layer;
  final Project project;
  final SceneRuntime runtime;
  final SceneClock clock;
  final bool editor;

  bool get _dynamicContent =>
      layer.type == LayerType.text && layer.clips.any((c) => c.effect == 'typewriter');

  @override
  Widget build(BuildContext context) {
    final staticChild = _dynamicContent ? null : buildLayerContent(layer, project, runtime);
    final st = LayerState();
    return AnimatedBuilder(
      animation: runtime.frame,
      child: staticChild,
      builder: (context, child) {
        evalLayer(layer, clock.t, into: st);
        var op = st.opacity;
        if (!layer.visible || !st.active) op = 0;
        if (op <= 0.002) return const SizedBox.shrink();
        final content = child ?? buildLayerContent(layer, project, runtime, reveal: st.reveal);
        final m = Matrix4.identity()
          ..setEntry(3, 2, 0.0012)
          ..rotateZ(st.rotation * math.pi / 180)
          ..rotateX(st.rotX * math.pi / 180)
          ..rotateY(st.rotY * math.pi / 180);
        return Positioned(
          left: st.x - layer.width / 2,
          top: st.y - layer.height / 2,
          width: layer.width,
          height: layer.height,
          child: IgnorePointer(
            child: Transform(
              alignment: Alignment.center,
              transform: m,
              child: Transform.scale(
                scale: st.scale,
                child: op >= 0.999 ? content : Opacity(opacity: op, child: content),
              ),
            ),
          ),
        );
      },
    );
  }
}

Widget buildLayerContent(Layer l, Project p, SceneRuntime rt, {double reveal = 1}) {
  switch (l.type) {
    case LayerType.text:
      return TextLayerView(d: l.text!, reveal: reveal);
    case LayerType.image:
      final d = l.image!;
      final bytes = d.assetId == null ? null : p.assets[d.assetId];
      if (bytes == null) {
        return Container(
          decoration: BoxDecoration(
              color: Colors.white10,
              borderRadius: BorderRadius.circular(d.radius),
              border: Border.all(color: Colors.white24)),
          child: const Center(child: Icon(Icons.image_outlined, color: Colors.white54, size: 48)),
        );
      }
      final fit = switch (d.fit) { 'contain' => BoxFit.contain, 'fill' => BoxFit.fill, _ => BoxFit.cover };
      Widget img = ClipRRect(
        borderRadius: BorderRadius.circular(d.radius),
        child: Image.memory(bytes, fit: fit, gaplessPlayback: true, width: l.width, height: l.height),
      );
      if (d.glow > 0) {
        img = DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(d.radius),
            boxShadow: [BoxShadow(color: d.glowColor.withValues(alpha: 0.7), blurRadius: d.glow, spreadRadius: d.glow / 4)],
          ),
          child: img,
        );
      }
      return img;
    case LayerType.shape:
      return CustomPaint(painter: ShapePainter(l.shape!), size: Size(l.width, l.height));
    case LayerType.object3d:
      return CustomPaint(painter: MeshPainter(l.obj3d!, rt), size: Size(l.width, l.height));
    case LayerType.particles:
      final id = l.id;
      return CustomPaint(painter: EnginePainter(() => rt.engines[id], rt.frame), size: Size(l.width, l.height));
    case LayerType.reveal:
      return CustomPaint(painter: RevealPainter(l.reveal!, rt, l.id), size: Size(l.width, l.height));
    case LayerType.envelope:
      return CustomPaint(painter: EnvelopePainter(l.envelope!, rt, l.id), size: Size(l.width, l.height));
    case LayerType.candles:
      return CustomPaint(painter: CandlesPainter(l.candles!, rt, l.id), size: Size(l.width, l.height));
  }
}

class BackgroundView extends StatelessWidget {
  const BackgroundView({super.key, required this.project, required this.runtime, required this.clock});
  final Project project;
  final SceneRuntime runtime;
  final SceneClock clock;

  @override
  Widget build(BuildContext context) {
    final bg = project.background;
    final img = bg.imageAsset == null ? null : project.assets[bg.imageAsset];
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: BgBasePainter(bg, runtime, () => clock.t)),
          if (img != null)
            Opacity(
              opacity: bg.imageOpacity.clamp(0.0, 1.0),
              child: Image.memory(img,
                  fit: bg.imageFit == 'contain' ? BoxFit.contain : BoxFit.cover, gaplessPlayback: true),
            ),
          if (bg.videoUrl.isNotEmpty)
            Opacity(
                opacity: bg.videoOpacity.clamp(0.0, 1.0),
                child: VideoBackground(key: ValueKey(bg.videoUrl), url: bg.videoUrl)),
          for (final e in bg.effects)
            if (e.enabled)
              switch (e.type) {
                'fluid' => CustomPaint(painter: FluidPainter(e, runtime)),
                'aurora' => CustomPaint(painter: AuroraPainter(e, runtime)),
                _ => CustomPaint(painter: EnginePainter(() => runtime.bgEngines[e.id], runtime.frame)),
              },
        ],
      ),
    );
  }
}

class VideoBackground extends StatefulWidget {
  const VideoBackground({super.key, required this.url});
  final String url;

  @override
  State<VideoBackground> createState() => _VideoBackgroundState();
}

class _VideoBackgroundState extends State<VideoBackground> {
  VideoPlayerController? _c;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final c = createVideoController(widget.url);
      _c = c;
      await c.initialize();
      await c.setLooping(true);
      await c.setVolume(0);
      await c.play();
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      // Unsupported platform or bad URL: background simply stays hidden.
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (!_ready || c == null) return const SizedBox.shrink();
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
    );
  }
}

/// The published experience: full-bleed background, fitted stage, live
/// visitor interactions and an optional "tap to start" cover.
class GreetingViewer extends StatefulWidget {
  const GreetingViewer({super.key, required this.project, this.startAt = 0});
  final Project project;

  /// Timeline position to start from (deep links, previews).
  final double startAt;

  @override
  State<GreetingViewer> createState() => GreetingViewerState();
}

class GreetingViewerState extends State<GreetingViewer> {
  late SceneClock clock;
  late SceneRuntime runtime;
  bool started = true;
  bool _down = false;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    final p = widget.project;
    started = p.interactions.startMode != 'tap';
    clock = SceneClock(duration: p.duration, loop: p.loop, playing: started)..t = widget.startAt.clamp(0, p.duration);
    runtime = SceneRuntime(interactive: true);
  }

  void restart() {
    runtime.dispose();
    setState(_reset);
  }

  @override
  void dispose() {
    runtime.dispose();
    super.dispose();
  }

  void _start() {
    setState(() => started = true);
    clock.restart();
    runtime.ensureMic(widget.project);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    return SceneHost(
      key: ObjectKey(runtime),
      project: () => p,
      clock: clock,
      runtime: runtime,
      child: LayoutBuilder(builder: (context, c) {
        final sw = p.width, sh = p.height;
        final scale = p.fit == 'cover'
            ? math.max(c.maxWidth / sw, c.maxHeight / sh)
            : math.min(c.maxWidth / sw, c.maxHeight / sh);
        final off = Offset((c.maxWidth - sw * scale) / 2, (c.maxHeight - sh * scale) / 2);
        runtime.bgSize = Size(c.maxWidth / scale, c.maxHeight / scale);
        Offset toStage(Offset l) => (l - off) / scale;
        return ClipRect(
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) {
              if (!started) return;
              _down = true;
              runtime.bgPointer = e.localPosition / scale;
              runtime.pointerDown(p, clock.t, toStage(e.localPosition));
            },
            onPointerMove: (e) {
              if (!started) return;
              runtime.bgPointer = e.localPosition / scale;
              runtime.pointerMove(p, clock.t, toStage(e.localPosition), _down);
            },
            onPointerHover: (e) {
              if (!started) return;
              runtime.bgPointer = e.localPosition / scale;
              runtime.pointerMove(p, clock.t, toStage(e.localPosition), false);
            },
            onPointerUp: (e) {
              _down = false;
              runtime.pointerUp();
              if (e.kind == PointerDeviceKind.touch) runtime.pointerExit();
            },
            onPointerCancel: (_) {
              _down = false;
              runtime.pointerUp();
              runtime.pointerExit();
            },
            child: MouseRegion(
              onExit: (_) => runtime.pointerExit(),
              child: Stack(children: [
                Positioned.fill(
                  child: FittedBox(
                    fit: BoxFit.fill,
                    child: SizedBox(
                      width: runtime.bgSize.width,
                      height: runtime.bgSize.height,
                      child: BackgroundView(project: p, runtime: runtime, clock: clock),
                    ),
                  ),
                ),
                Positioned(
                  left: off.dx,
                  top: off.dy,
                  width: sw * scale,
                  height: sh * scale,
                  child: FittedBox(
                    child: StageView(project: p, runtime: runtime, clock: clock, showBackground: false),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: started,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 600),
                      opacity: started ? 0 : 1,
                      child: _StartCover(label: p.interactions.startLabel, onTap: _start),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        );
      }),
    );
  }
}

class _StartCover extends StatefulWidget {
  const _StartCover({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  State<_StartCover> createState() => _StartCoverState();
}

class _StartCoverState extends State<_StartCover> with SingleTickerProviderStateMixin {
  late final AnimationController _a =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        color: Colors.black.withValues(alpha: 0.55),
        alignment: Alignment.center,
        child: ScaleTransition(
          scale: Tween(begin: 0.94, end: 1.06).animate(CurvedAnimation(parent: _a, curve: Curves.easeInOut)),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFFF4F8B), Color(0xFF7B5CFF)]),
              borderRadius: BorderRadius.circular(40),
              boxShadow: [BoxShadow(color: const Color(0xFFFF4F8B).withValues(alpha: 0.5), blurRadius: 30)],
            ),
            child: Text(widget.label,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    );
  }
}
