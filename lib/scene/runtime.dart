// Per-scene runtime: timeline clock, adaptive quality, particle engines for
// layers / backgrounds / interaction effects, and visitor interaction state.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../engine/particle_engine.dart';
import '../engine/presets.dart';
import '../model/animation_eval.dart';
import '../model/project.dart';
import '../platform/mic.dart';
import 'layer_painters.dart';

class SceneClock extends ChangeNotifier {
  SceneClock({this.duration = 12, this.loop = true, this.playing = true});
  double t = 0;
  bool playing;
  double duration;
  bool loop;

  void tick(double dt) {
    if (!playing) return;
    t += dt;
    if (t >= duration) {
      if (loop) {
        t = t % math.max(0.1, duration);
      } else {
        t = duration;
        playing = false;
        notifyListeners();
      }
    }
  }

  void seek(double v) {
    t = v.clamp(0.0, duration);
    notifyListeners();
  }

  void play() {
    if (t >= duration) t = 0;
    playing = true;
    notifyListeners();
  }

  void pause() {
    playing = false;
    notifyListeners();
  }

  void toggle() => playing ? pause() : play();

  void restart() {
    t = 0;
    playing = true;
    notifyListeners();
  }
}

class FrameSignal extends ChangeNotifier {
  void tick() => notifyListeners();
}

/// Measures frame time and scales particle counts to keep animation smooth.
class QualityController {
  String mode = 'auto';
  double scale = 1;
  double _ema = 1 / 60;
  double _acc = 0;
  double get fps => 1 / _ema;

  void sample(double dt) {
    if (dt <= 0) return;
    _ema = _ema * 0.93 + dt.clamp(0.001, 0.2) * 0.07;
    _acc += dt;
    if (_acc < 0.8) return;
    _acc = 0;
    switch (mode) {
      case 'high':
        scale = 1;
      case 'medium':
        scale = 0.6;
      case 'low':
        scale = 0.3;
      default:
        if (fps < 45) {
          scale = math.max(0.15, scale * 0.85);
        } else if (fps > 56 && scale < 1) {
          scale = math.min(1, scale * 1.06);
        }
    }
  }
}

class RevealState {
  final List<List<Offset>> strokes = [];
  final Set<int> cells = {};
  bool done = false;
  double doneAt = 0;
  static const grid = 24;
  double get coverage => cells.length / (grid * grid);
}

class EnvelopeState {
  bool open = false;
  double openAt = 0;
}

class CandleState {
  bool out = false;
  double outAt = 0;
}

class SceneRuntime {
  SceneRuntime({this.interactive = false});

  /// Viewer mode: visitor interactions are live.
  final bool interactive;

  final engines = <String, ParticleEngine>{};
  final bgEngines = <String, ParticleEngine>{};
  final _fx = <String, (ParticleEngine, ParticleConfig, String)>{};
  final reveals = <String, RevealState>{};
  final envelopes = <String, EnvelopeState>{};
  final candles = <String, CandleState>{};
  final quality = QualityController();
  final frame = FrameSignal();

  double realTime = 0;
  Offset? pointer; // stage coordinates
  Offset? bgPointer; // background coordinates
  Size bgSize = const Size(1080, 1080);
  Size stageSize = const Size(1080, 1080);

  MicLevel? _mic;
  bool micActive = false;
  double micLevel = 0;
  double _blowAcc = 0;
  String? _activeReveal;
  Offset? _lastTrail;

  RevealState revealOf(String id) => reveals.putIfAbsent(id, RevealState.new);
  EnvelopeState envelopeOf(String id) => envelopes.putIfAbsent(id, EnvelopeState.new);
  CandleState candleOf(String id) => candles.putIfAbsent(id, CandleState.new);

  int get particleCount {
    var n = 0;
    for (final e in engines.values) {
      n += e.drawnCount;
    }
    for (final e in bgEngines.values) {
      n += e.drawnCount;
    }
    for (final e in _fx.values) {
      n += e.$1.drawnCount;
    }
    return n;
  }

  Iterable<ParticleEngine> get fxEngines => _fx.values.map((e) => e.$1);

  void resetInteractions() {
    reveals.clear();
    envelopes.clear();
    candles.clear();
    _blowAcc = 0;
  }

  void update(double dt, Project p, double t) {
    realTime += dt;
    stageSize = Size(p.width, p.height);
    quality.mode = p.quality;
    quality.sample(dt);
    final q = quality.scale;
    final alive = <String>{};
    for (final l in p.layers) {
      final cfg = l.particles;
      if (cfg == null) continue;
      alive.add(l.id);
      final e = engines.putIfAbsent(l.id, ParticleEngine.new);
      if (!l.visible) continue;
      Offset? local;
      if (pointer != null) {
        final st = evalLayer(l, t);
        local = toLayerLocal(pointer!, st, l.width, l.height);
      }
      e.update(dt, t, cfg, l.width, l.height,
          pointer: local, force: p.interactions.pointerForce, quality: q, assets: p.assets);
    }
    engines.removeWhere((k, _) => !alive.contains(k));

    final bgAlive = <String>{};
    for (final ef in p.background.effects) {
      final cfg = ef.particles;
      if (cfg == null || !ef.enabled) continue;
      bgAlive.add(ef.id);
      final e = bgEngines.putIfAbsent(ef.id, ParticleEngine.new);
      e.update(dt * ef.speed, t, cfg, bgSize.width, bgSize.height,
          pointer: bgPointer,
          force: p.interactions.pointerForce,
          quality: q * ef.intensity.clamp(0.05, 1.0),
          assets: p.assets);
    }
    bgEngines.removeWhere((k, _) => !bgAlive.contains(k));

    for (final f in _fx.values) {
      f.$1.update(dt, t, f.$2, stageSize.width, stageSize.height);
    }

    if (micActive && _mic != null) {
      micLevel = micLevel * 0.6 + _mic!.level() * 0.4;
      if (micLevel > 0.16) {
        _blowAcc += dt;
      } else {
        _blowAcc = math.max(0, _blowAcc - dt * 0.5);
      }
      if (_blowAcc > 0.35) {
        _blowAcc = 0;
        for (final l in p.layers) {
          if (l.type == LayerType.candles && l.candles!.useMic) _blowOut(l, evalLayer(l, t));
        }
      }
    }
  }

  // -------------------------------------------------------------------------
  // Effects
  // -------------------------------------------------------------------------

  void spawnFx(String effect, List<Color> colors, Offset at, int n, {double speedMul = 1, double radius = 0}) {
    if (effect == 'none' || n <= 0) return;
    final sig = colors.map((c) => c.toARGB32()).join(',');
    var entry = _fx[effect];
    if (entry == null || entry.$3 != sig) {
      final isTrail = effect.startsWith('trail_');
      final cfg = fxConfig(effect.replaceFirst('trail_', ''), colors);
      if (isTrail) {
        cfg
          ..lifetime = math.min(cfg.lifetime, 1.0)
          ..gravity = cfg.gravity * 0.2
          ..size = cfg.size * 0.8;
      }
      entry = (entry?.$1 ?? ParticleEngine(burstOnly: true), cfg, sig);
      _fx[effect] = entry;
    }
    entry.$1.burst(at.dx, at.dy, n, entry.$2, speedMul: speedMul, spreadRadius: radius);
  }

  Future<void> ensureMic(Project p) async {
    if (micActive || !interactive) return;
    if (!p.layers.any((l) => l.type == LayerType.candles && l.candles!.useMic)) return;
    _mic ??= MicLevel();
    if (!_mic!.supported) return;
    micActive = await _mic!.start();
  }

  void dispose() {
    _mic?.stop();
  }

  // -------------------------------------------------------------------------
  // Visitor input (viewer only)
  // -------------------------------------------------------------------------

  void pointerDown(Project p, double t, Offset s) {
    pointer = s;
    ensureMic(p);
    for (final l in p.layers.reversed) {
      if (!l.visible || !l.isInteractive) continue;
      final st = evalLayer(l, t);
      if (!st.active || st.opacity < 0.05 || !hitLayer(s, st, l.width, l.height)) continue;
      final local = toLayerLocal(s, st, l.width, l.height);
      switch (l.type) {
        case LayerType.reveal:
          final rs = revealOf(l.id);
          if (rs.done) break;
          rs.strokes.add([local]);
          _activeReveal = l.id;
          _scratch(l, st, local);
          return;
        case LayerType.envelope:
          final es = envelopeOf(l.id);
          if (es.open) break;
          es
            ..open = true
            ..openAt = realTime;
          spawnFx('sparkles', const [Color(0xFFFFF3B0), Color(0xFFFFB3D9), Color(0xFFFFFFFF)], s, 60);
          return;
        case LayerType.candles:
          final cs = candleOf(l.id);
          if (cs.out) break;
          _blowOut(l, st);
          return;
        default:
          break;
      }
    }
    final it = p.interactions;
    spawnFx(it.tapEffect, it.tapColors, s, it.tapCount);
  }

  void pointerMove(Project p, double t, Offset s, bool down) {
    pointer = s;
    if (down && _activeReveal != null) {
      final l = p.layerById(_activeReveal);
      if (l != null) {
        final st = evalLayer(l, t);
        final local = toLayerLocal(s, st, l.width, l.height);
        final stroke = revealOf(l.id).strokes.last;
        final from = stroke.isEmpty ? local : stroke.last;
        stroke.add(local);
        // Mark coverage along the whole segment so fast swipes count fully.
        final steps = math.max(1, ((local - from).distance / (l.reveal!.brush / 3)).ceil());
        for (var i = 1; i <= steps; i++) {
          _scratch(l, st, Offset.lerp(from, local, i / steps)!);
        }
      }
      return;
    }
    final it = p.interactions;
    if (it.trailEffect != 'none' && (_lastTrail == null || (_lastTrail! - s).distance > 14)) {
      _lastTrail = s;
      spawnFx('trail_${it.trailEffect}', it.trailColors, s, 2, speedMul: 0.25);
    }
  }

  void pointerUp() {
    _activeReveal = null;
  }

  void pointerExit() {
    pointer = null;
    bgPointer = null;
  }

  void _scratch(Layer l, LayerState st, Offset local) {
    final rs = revealOf(l.id);
    final d = l.reveal!;
    const g = RevealState.grid;
    final cw = l.width / g, ch = l.height / g;
    final r = d.brush / 2;
    for (var gy = 0; gy < g; gy++) {
      for (var gx = 0; gx < g; gx++) {
        final c = Offset((gx + 0.5) * cw, (gy + 0.5) * ch);
        if ((c - local).distance <= r + math.max(cw, ch) * 0.35) rs.cells.add(gy * g + gx);
      }
    }
    if (!rs.done && rs.coverage >= d.threshold) {
      rs.done = true;
      rs.doneAt = realTime;
      spawnFx('confetti', const [Color(0xFFFF4F8B), Color(0xFFFFD36F), Color(0xFF3FD0FF), Color(0xFF7B5CFF)],
          st.center, 120);
    }
  }

  void _blowOut(Layer l, LayerState st) {
    final cs = candleOf(l.id);
    if (cs.out) return;
    cs
      ..out = true
      ..outAt = realTime;
    for (final f in candleFlamePositions(l.candles!, Size(l.width, l.height))) {
      spawnFx('smoke', const [], fromLayerLocal(f, st, l.width, l.height), 8, radius: 4);
    }
    spawnFx('confetti', const [Color(0xFFFF4F8B), Color(0xFFFFD36F), Color(0xFF3FD0FF), Color(0xFF4FE3A1)],
        fromLayerLocal(Offset(l.width / 2, l.height * 0.3), st, l.width, l.height), 160);
  }

  bool get debugHasFx => kDebugMode && _fx.isNotEmpty;
}
