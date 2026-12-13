// High-performance particle simulation.
//
// Data is stored struct-of-arrays in typed lists, simulated in a single pass
// and rendered with one batched drawRawAtlas call (plus one additive glow
// pass). Supports free emission, bursts, morphing into target point clouds
// with ten transition styles, pseudo-3D depth/spin and pointer interaction.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../model/project.dart';
import 'sprites.dart';
import 'targets.dart';

final _rnd = math.Random();

class ParticleEngine {
  ParticleEngine({this.burstOnly = false});

  /// Burst engines only emit on demand (tap effects, smoke puffs...).
  final bool burstOnly;

  int cap = 0;
  int active = 0;
  double w = 100, h = 100, time = 0;

  late Float32List px, py, pz, vx, vy, vz, life, maxLife, wait, size, rot, rotV, seed;
  late Uint8List spr;
  late Int32List col;
  late Float32List sx, sy, sz, sa, tx, ty, tz, delay;
  late Int32List tcol;
  late Float32List rx, ry, rz, ra;
  late Float32List ox, oy, ovx, ovy;
  late Float32List _rst, _rects, _grst, _grects;
  late Int32List _colors, _gcolors;
  int _drawn = 0, _gdrawn = 0;
  bool _additive = true;
  bool _pixelOnly = false;

  String _lookSig = '';
  List<int> _sprIdx = const [0];
  List<int> _cols = const [0xFFFFFF];

  // Morph state.
  String _curSig = 'free';
  MorphStep? _curStep;
  TargetPoints? _curTarget;
  int _trCode = 0;
  bool _freeTarget = true;
  double _asgW = -1, _asgH = -1, _asgScale = -1;
  TargetPoints? _asgTarget;
  bool _has3dTarget = false;
  bool _offsetsActive = false;
  int _burstCursor = 0;

  bool get isEmpty => cap == 0;

  void _alloc(int n) {
    final old = cap > 0;
    final prevCap = cap;
    Float32List grow(Float32List? o) {
      final l = Float32List(n);
      if (o != null) l.setRange(0, math.min(n, o.length), o);
      return l;
    }

    px = grow(old ? px : null);
    py = grow(old ? py : null);
    pz = grow(old ? pz : null);
    vx = grow(old ? vx : null);
    vy = grow(old ? vy : null);
    vz = grow(old ? vz : null);
    life = grow(old ? life : null);
    maxLife = grow(old ? maxLife : null);
    wait = grow(old ? wait : null);
    size = grow(old ? size : null);
    rot = grow(old ? rot : null);
    rotV = grow(old ? rotV : null);
    seed = grow(old ? seed : null);
    sx = grow(old ? sx : null);
    sy = grow(old ? sy : null);
    sz = grow(old ? sz : null);
    sa = grow(old ? sa : null);
    tx = grow(old ? tx : null);
    ty = grow(old ? ty : null);
    tz = grow(old ? tz : null);
    delay = grow(old ? delay : null);
    rx = grow(old ? rx : null);
    ry = grow(old ? ry : null);
    rz = grow(old ? rz : null);
    ra = grow(old ? ra : null);
    ox = grow(old ? ox : null);
    oy = grow(old ? oy : null);
    ovx = grow(old ? ovx : null);
    ovy = grow(old ? ovy : null);
    final nspr = Uint8List(n);
    final ncol = Int32List(n);
    final ntcol = Int32List(n);
    if (old) {
      nspr.setRange(0, math.min(n, prevCap), spr);
      ncol.setRange(0, math.min(n, prevCap), col);
      ntcol.setRange(0, math.min(n, prevCap), tcol);
    }
    spr = nspr;
    col = ncol;
    tcol = ntcol;
    _rst = Float32List(n * 4);
    _rects = Float32List(n * 4);
    _grst = Float32List(n * 4);
    _grects = Float32List(n * 4);
    _colors = Int32List(n);
    _gcolors = Int32List(n);
    for (var i = prevCap; i < n; i++) {
      seed[i] = _rnd.nextDouble();
      life[i] = 0;
      wait[i] = 0;
    }
    cap = n;
    _asgTarget = null; // force target reassignment
  }

  void _updateLooks(ParticleConfig cfg) {
    final sig = '${cfg.sprites.join(',')}|${cfg.colors.map((c) => c.toARGB32()).join(',')}';
    if (sig == _lookSig) return;
    _lookSig = sig;
    _sprIdx = cfg.sprites.isEmpty ? [0] : cfg.sprites.map(SpriteAtlas.indexOf).toList();
    _cols = cfg.colors.isEmpty ? [0xFFFFFF] : cfg.colors.map((c) => c.toARGB32() & 0xFFFFFF).toList();
    _pixelOnly = cfg.sprites.every((s) => s == 'pixel');
    for (var i = 0; i < cap; i++) {
      _look(i);
    }
  }

  void _look(int i) {
    final s = seed[i];
    spr[i] = _sprIdx[(s * 9973).floor() % _sprIdx.length];
    col[i] = _cols[(s * 7919).floor() % _cols.length];
  }

  void _spawn(int i, ParticleConfig cfg, {bool prewarm = false}) {
    seed[i] = _rnd.nextDouble();
    _look(i);
    double x, y;
    switch (cfg.emitter) {
      case 'top':
        x = _rnd.nextDouble() * w;
        y = -20;
      case 'bottom':
        x = _rnd.nextDouble() * w;
        y = h + 20;
      case 'left':
        x = -20;
        y = _rnd.nextDouble() * h;
      case 'right':
        x = w + 20;
        y = _rnd.nextDouble() * h;
      case 'center':
        final a = _rnd.nextDouble() * math.pi * 2, r = _rnd.nextDouble() * math.min(w, h) * 0.05;
        x = w / 2 + math.cos(a) * r;
        y = h / 2 + math.sin(a) * r;
      case 'ring':
        final a = _rnd.nextDouble() * math.pi * 2, r = math.min(w, h) * 0.45;
        x = w / 2 + math.cos(a) * r;
        y = h / 2 + math.sin(a) * r;
      default:
        x = _rnd.nextDouble() * w;
        y = _rnd.nextDouble() * h;
    }
    final ang = (cfg.direction + (_rnd.nextDouble() - 0.5) * cfg.spread) * math.pi / 180;
    final sp = cfg.speed * (1 - cfg.speedVar * _rnd.nextDouble());
    vx[i] = math.cos(ang) * sp;
    vy[i] = math.sin(ang) * sp;
    vz[i] = cfg.depth > 0 ? (_rnd.nextDouble() - 0.5) * sp * 0.3 : 0;
    pz[i] = cfg.depth > 0 ? (_rnd.nextDouble() * 2 - 1) * cfg.depth * math.max(w, h) * 0.5 : 0;
    maxLife[i] = math.max(0.2, cfg.lifetime * (1 - cfg.lifeVar * _rnd.nextDouble()));
    life[i] = maxLife[i];
    size[i] = cfg.size * (1 - cfg.sizeVar * _rnd.nextDouble());
    rot[i] = _rnd.nextDouble() * math.pi * 2;
    rotV[i] = cfg.rotationSpeed * math.pi / 180 * (0.5 + _rnd.nextDouble()) * (_rnd.nextBool() ? 1 : -1);
    if (prewarm) {
      final age = _rnd.nextDouble() * maxLife[i];
      life[i] = maxLife[i] - age;
      if (cfg.emitter != 'area') {
        x += vx[i] * age;
        y += vy[i] * age + 0.5 * cfg.gravity * age * age;
      }
    }
    px[i] = x;
    py[i] = y;
  }

  /// Emits [n] particles from a point (tap bursts, smoke, confetti...).
  void burst(double x, double y, int n, ParticleConfig cfg, {double speedMul = 1, double spreadRadius = 0}) {
    if (cap != cfg.count) _alloc(cfg.count);
    _updateLooks(cfg);
    var emitted = 0;
    for (var k = 0; k < cap && emitted < n; k++) {
      final i = (_burstCursor + k) % cap;
      if (life[i] > 0) continue;
      seed[i] = _rnd.nextDouble();
      _look(i);
      final ang = (cfg.direction + (_rnd.nextDouble() - 0.5) * cfg.spread) * math.pi / 180;
      final sp = cfg.speed * (0.35 + 0.65 * _rnd.nextDouble()) * speedMul;
      final ra0 = _rnd.nextDouble() * math.pi * 2, rr = _rnd.nextDouble() * spreadRadius;
      px[i] = x + math.cos(ra0) * rr;
      py[i] = y + math.sin(ra0) * rr;
      pz[i] = 0;
      vx[i] = math.cos(ang) * sp;
      vy[i] = math.sin(ang) * sp;
      vz[i] = 0;
      maxLife[i] = math.max(0.2, cfg.lifetime * (1 - cfg.lifeVar * _rnd.nextDouble()));
      life[i] = maxLife[i];
      size[i] = cfg.size * (1 - cfg.sizeVar * _rnd.nextDouble());
      rot[i] = _rnd.nextDouble() * math.pi * 2;
      rotV[i] = cfg.rotationSpeed * math.pi / 180 * (0.5 + _rnd.nextDouble()) * (_rnd.nextBool() ? 1 : -1);
      ox[i] = oy[i] = ovx[i] = ovy[i] = 0;
      emitted++;
      _burstCursor = (i + 1) % cap;
    }
  }

  /// Advances the simulation. [t] is timeline time (drives morph steps),
  /// [dt] is real frame time (drives physics).
  void update(
    double dt,
    double t,
    ParticleConfig cfg,
    double width,
    double height, {
    Offset? pointer,
    double force = 1,
    double quality = 1,
    Map<String, Uint8List> assets = const {},
  }) {
    w = math.max(1, width);
    h = math.max(1, height);
    time += dt;
    final want = cfg.count.clamp(1, 60000);
    final fresh = cap == 0;
    if (want != cap) _alloc(want);
    active = burstOnly ? cap : (cap * quality).round().clamp(1, cap);
    _updateLooks(cfg);
    _additive = cfg.additive;
    if (fresh && !burstOnly) {
      for (var i = 0; i < cap; i++) {
        _spawn(i, cfg, prewarm: true);
        rx[i] = px[i];
        ry[i] = py[i];
        rz[i] = pz[i];
      }
    }
    _simulate(dt, cfg);
    _morph(t, cfg, assets);
    _interact(dt, cfg, pointer, force);
    _build(cfg);
  }

  void _simulate(double dt, ParticleConfig cfg) {
    final g = cfg.gravity;
    final turb = cfg.turbulence * 60;
    final swirl = cfg.swirl;
    final cx = w / 2, cy = h / 2;
    final margin = math.max(w, h) * 0.3 + 60;
    final damp = burstOnly ? math.pow(0.35, dt).toDouble() : 1.0;
    final bounce = cfg.bounce;
    for (var i = 0; i < active; i++) {
      if (life[i] <= 0) {
        if (burstOnly) continue;
        wait[i] -= dt;
        if (wait[i] > 0) continue;
        _spawn(i, cfg);
      }
      life[i] -= dt;
      if (life[i] <= 0) {
        wait[i] = (1 - cfg.density.clamp(0.0, 1.0)) * maxLife[i] * 2 * _rnd.nextDouble();
        continue;
      }
      var ax = 0.0, ay = g;
      if (turb > 0) {
        final s = seed[i];
        ax += math.sin(py[i] * 0.011 + time * 0.8 + s * 6.283) * turb;
        ay += math.cos(px[i] * 0.013 + time * 0.6 + s * 12.0) * turb;
      }
      if (swirl != 0) {
        final dx = px[i] - cx, dy = py[i] - cy;
        final r = math.sqrt(dx * dx + dy * dy) + 1;
        ax += (-dy / r) * swirl * 90 - dx / r * swirl.abs() * 25;
        ay += (dx / r) * swirl * 90 - dy / r * swirl.abs() * 25;
      }
      vx[i] = (vx[i] + ax * dt) * damp;
      vy[i] = (vy[i] + ay * dt) * damp;
      px[i] += vx[i] * dt;
      py[i] += vy[i] * dt;
      pz[i] += vz[i] * dt;
      rot[i] += rotV[i] * dt;
      if (bounce > 0 && py[i] > h) {
        py[i] = h;
        vy[i] = -vy[i].abs() * bounce;
        vx[i] *= 0.92;
      }
      if (!burstOnly && (px[i] < -margin || px[i] > w + margin || py[i] < -margin || py[i] > h + margin)) {
        life[i] = 0;
        wait[i] = _rnd.nextDouble() * 0.3;
      }
    }
  }

  double _env(int i) {
    if (life[i] <= 0) return 0;
    final f = life[i] / maxLife[i];
    if (burstOnly) return math.min(1, f / 0.45);
    return math.min(1.0, (1 - f) / 0.12) * math.min(1.0, f / 0.3);
  }

  static int _code(String tr) => switch (tr) {
        'morph' => 1,
        'explode' => 2,
        'implode' => 3,
        'dissolve' => 4,
        'disassemble' => 5,
        'wave' => 6,
        'spiral' => 7,
        'scatter' => 8,
        'fade' => 9,
        _ => 0,
      };

  void _morph(double t, ParticleConfig cfg, Map<String, Uint8List> assets) {
    MorphStep? st;
    for (final m in cfg.morphs) {
      if (m.time <= t && (st == null || m.time >= st.time)) st = m;
    }
    final wantsTarget = st != null && st.target.kind != 'none';
    final tp = wantsTarget ? TargetLibrary.get(st.target, assets) : null;
    final sig = st == null ? 'free' : '${st.id}|${st.target.cacheKey}|${st.transition}';
    if (sig != _curSig && (!wantsTarget || tp != null)) {
      // Snapshot current rendered state as the transition start.
      for (var i = 0; i < cap; i++) {
        sx[i] = rx[i];
        sy[i] = ry[i];
        sz[i] = rz[i];
        sa[i] = ra[i];
      }
      _curSig = sig;
      _curStep = st;
      _curTarget = tp;
      _freeTarget = !wantsTarget;
      _trCode = st == null ? 0 : _code(st.transition);
      _asgTarget = null;
    } else if (_curStep != null && st != null && _curStep!.id == st.id) {
      _curStep = st; // pick up live edits (duration, stagger...)
      _trCode = _code(st.transition);
    }
    if (!_freeTarget && _curTarget != null) _assignTargets(cfg);
    final step = _curStep;
    final cx = w / 2, cy = h / 2;
    final big = math.max(w, h);
    final jitter = cfg.formationJitter;
    final spinA = step == null ? 0.0 : cfg.formationSpin * math.pi / 180 * math.max(0, t - step.time);
    final cs = math.cos(spinA), sn = math.sin(spinA);
    final p = step == null ? 1.0 : ((t - step.time) / math.max(0.01, step.duration)).clamp(0.0, 1.0);
    final stg = step == null ? 0.0 : step.stagger.clamp(0.0, 0.9);
    final useTc = step != null && step.useTargetColors && _curTarget?.colors != null && !_freeTarget;
    for (var i = 0; i < active; i++) {
      final fa = _env(i);
      if (step == null) {
        rx[i] = px[i];
        ry[i] = py[i];
        rz[i] = pz[i];
        ra[i] = fa;
        _colors[i] = col[i];
        continue;
      }
      double dx, dy, dz, da;
      if (_freeTarget) {
        dx = px[i];
        dy = py[i];
        dz = pz[i];
        da = fa;
      } else {
        final lx = tx[i] - cx, ly = ty[i] - cy;
        final s = seed[i] * 40;
        dx = cx + lx * cs - ly * sn + math.sin(time * 1.3 + s) * jitter;
        dy = cy + lx * sn + ly * cs + math.cos(time * 1.1 + s * 1.3) * jitter;
        dz = tz[i];
        da = 1;
      }
      final q = stg <= 0 ? p : ((p - delay[i] * stg) / (1 - stg)).clamp(0.0, 1.0);
      final x0 = sx[i], y0 = sy[i], z0 = sz[i], a0 = sa[i];
      double x, y, z, a;
      final r = seed[i];
      switch (_trCode) {
        case 1: // morph
          final e = _eio3(q);
          x = x0 + (dx - x0) * e;
          y = y0 + (dy - y0) * e;
          z = z0 + (dz - z0) * e;
          a = a0 + (da - a0) * e;
        case 2: // explode
          var ex = x0 - cx, ey = y0 - cy;
          var l = math.sqrt(ex * ex + ey * ey);
          if (l < 1) {
            ex = math.cos(r * 40);
            ey = math.sin(r * 40);
            l = 1;
          }
          final blast = big * 0.35 * (0.5 + r);
          final bx = x0 + ex / l * blast, by = y0 + ey / l * blast;
          if (q < 0.35) {
            final k = _eo3(q / 0.35);
            x = x0 + (bx - x0) * k;
            y = y0 + (by - y0) * k;
            z = z0;
          } else {
            final k = _eio3((q - 0.35) / 0.65);
            x = bx + (dx - bx) * k;
            y = by + (dy - by) * k;
            z = z0 + (dz - z0) * k;
          }
          a = a0 + (da - a0) * q;
        case 3: // implode
          final ix = cx + math.cos(r * 50) * big * 0.02, iy = cy + math.sin(r * 50) * big * 0.02;
          if (q < 0.4) {
            final k = _ei3(q / 0.4);
            x = x0 + (ix - x0) * k;
            y = y0 + (iy - y0) * k;
            z = z0 * (1 - k);
          } else {
            final k = _eoBack((q - 0.4) / 0.6);
            x = ix + (dx - ix) * k;
            y = iy + (dy - iy) * k;
            z = dz * k;
          }
          a = a0 + (da - a0) * q;
        case 4: // dissolve
          final sw = 0.25 + 0.5 * r;
          if (q < sw) {
            x = x0;
            y = y0 - 25 * q / sw;
            z = z0;
            a = a0 * (1 - q / sw);
          } else {
            x = dx;
            y = dy;
            z = dz;
            a = da * ((q - sw) / (1 - sw));
          }
        case 5: // disassemble
          final e = _eio3(q);
          final n = math.sin(math.pi * e) * big * 0.22;
          x = x0 + (dx - x0) * e + math.cos(r * 20) * n;
          y = y0 + (dy - y0) * e + math.sin(r * 31) * n;
          z = z0 + (dz - z0) * e;
          a = a0 + (da - a0) * e;
        case 6: // wave
          final e = 0.5 - 0.5 * math.cos(math.pi * q);
          x = x0 + (dx - x0) * e;
          y = y0 + (dy - y0) * e + math.sin(math.pi * e) * big * 0.12 * math.sin(r * 6.283 + q * 8);
          z = z0 + (dz - z0) * e;
          a = a0 + (da - a0) * e;
        case 7: // spiral
          final e = _eio3(q);
          final rs = math.sqrt((x0 - cx) * (x0 - cx) + (y0 - cy) * (y0 - cy));
          final rd = math.sqrt((dx - cx) * (dx - cx) + (dy - cy) * (dy - cy));
          final as0 = math.atan2(y0 - cy, x0 - cx);
          var ad = math.atan2(dy - cy, dx - cx);
          while (ad - as0 > math.pi) {
            ad -= 2 * math.pi;
          }
          while (ad - as0 < -math.pi) {
            ad += 2 * math.pi;
          }
          final ang = as0 + (ad - as0) * e + 3 * math.pi * math.sin(math.pi * e);
          final rad = rs + (rd - rs) * e + math.sin(math.pi * e) * big * 0.05;
          x = cx + math.cos(ang) * rad;
          y = cy + math.sin(ang) * rad;
          z = z0 + (dz - z0) * e;
          a = a0 + (da - a0) * e;
        case 8: // scatter
          final scx = -0.2 * w + r * w * 1.4;
          final scy = -0.2 * h + ((r * 7.31) % 1) * h * 1.4;
          if (q < 0.45) {
            final k = _eo3(q / 0.45);
            x = x0 + (scx - x0) * k;
            y = y0 + (scy - y0) * k;
            z = z0;
          } else {
            final k = _eio3((q - 0.45) / 0.55);
            x = scx + (dx - scx) * k;
            y = scy + (dy - scy) * k;
            z = z0 + (dz - z0) * k;
          }
          a = a0 + (da - a0) * q;
        case 9: // fade
          if (q < 0.5) {
            x = x0;
            y = y0;
            z = z0;
            a = a0 * (1 - q * 2);
          } else {
            x = dx;
            y = dy;
            z = dz;
            a = da * (q * 2 - 1);
          }
        default: // assemble
          final e = _eo3(q);
          final ddx = dx - x0, ddy = dy - y0;
          final l = math.sqrt(ddx * ddx + ddy * ddy) + 0.001;
          final off = math.sin(math.pi * e) * (r - 0.5) * 0.5 * l;
          x = x0 + ddx * e + (-ddy / l) * off;
          y = y0 + ddy * e + (ddx / l) * off;
          z = z0 + (dz - z0) * e;
          a = a0 + (da - a0) * e;
      }
      rx[i] = x;
      ry[i] = y;
      rz[i] = z;
      ra[i] = a;
      _colors[i] = useTc ? _lerpRgb(col[i], tcol[i], q) : col[i];
    }
  }

  void _assignTargets(ParticleConfig cfg) {
    final tp = _curTarget!;
    final scale = _curStep?.target.scale ?? 1;
    if (identical(_asgTarget, tp) && _asgW == w && _asgH == h && _asgScale == scale) return;
    _asgTarget = tp;
    _asgW = w;
    _asgH = h;
    _asgScale = scale;
    final s = math.min(w / tp.bw, h / tp.bh) * scale;
    final m = tp.count;
    final pts = tp.pts;
    var any3d = false;
    final wave = _curStep?.transition == 'wave';
    for (var i = 0; i < cap; i++) {
      final j = i % m;
      final dup = i >= m;
      tx[i] = w / 2 + pts[j * 3] * s + (dup ? (_rnd.nextDouble() - 0.5) * 3 : 0);
      ty[i] = h / 2 + pts[j * 3 + 1] * s + (dup ? (_rnd.nextDouble() - 0.5) * 3 : 0);
      tz[i] = pts[j * 3 + 2] * s;
      if (tz[i] != 0) any3d = true;
      tcol[i] = tp.colors != null ? (tp.colors![j] & 0xFFFFFF) : col[i];
      delay[i] = wave ? (pts[j * 3] / tp.bw + 0.5).clamp(0.0, 1.0) : seed[i];
    }
    _has3dTarget = any3d;
  }

  void _interact(double dt, ParticleConfig cfg, Offset? pointer, double force) {
    final strength = cfg.interaction * force;
    final on = pointer != null && strength > 0 && cfg.interactionMode != 'none';
    if (!on && !_offsetsActive) return;
    final radius = 50 + 70 * strength.clamp(0.0, 3.0);
    final r2 = radius * radius;
    final pow = 2600 * strength;
    final mode = cfg.interactionMode;
    final dampK = math.pow(0.03, dt).toDouble();
    var maxOff = 0.0;
    for (var i = 0; i < active; i++) {
      if (on) {
        final dx = rx[i] + ox[i] - pointer.dx, dy = ry[i] + oy[i] - pointer.dy;
        final d2 = dx * dx + dy * dy;
        if (d2 < r2 && d2 > 0.01) {
          final d = math.sqrt(d2);
          final f = (1 - d / radius) * pow * dt;
          switch (mode) {
            case 'attract':
              ovx[i] -= dx / d * f;
              ovy[i] -= dy / d * f;
            case 'swirl':
              ovx[i] += -dy / d * f;
              ovy[i] += dx / d * f;
            default:
              ovx[i] += dx / d * f;
              ovy[i] += dy / d * f;
          }
        }
      }
      ovx[i] = (ovx[i] - ox[i] * 9 * dt) * dampK;
      ovy[i] = (ovy[i] - oy[i] * 9 * dt) * dampK;
      ox[i] += ovx[i] * dt * 6;
      oy[i] += ovy[i] * dt * 6;
      final m = ox[i].abs() + oy[i].abs();
      if (m > maxOff) maxOff = m;
    }
    _offsetsActive = on || maxOff > 0.05;
  }

  void _build(ParticleConfig cfg) {
    final cx = w / 2, cy = h / 2;
    final spin = cfg.spin3d * math.pi / 180 * time;
    final tilt = cfg.tilt3d * math.pi / 180;
    final use3d = cfg.depth > 0 || cfg.spin3d != 0 || cfg.tilt3d != 0 || (_has3dTarget && !_freeTarget);
    final cS = math.cos(spin), sS = math.sin(spin), cT = math.cos(tilt), sT = math.sin(tilt);
    final f = math.max(w, h) * 1.4;
    const half = SpriteAtlas.cell / 2;
    final glow = cfg.glow.clamp(0.0, 1.0);
    final glowIdx = SpriteAtlas.indexOf('glow');
    final gRect = SpriteAtlas.rectOf(glowIdx);
    final freeMode = _curStep == null || _freeTarget;
    final streakIdx = SpriteAtlas.indexOf('streak');
    final opacity = cfg.opacity.clamp(0.0, 1.0);
    final twinkle = cfg.twinkle;
    var m = 0, g = 0;
    for (var i = 0; i < active; i++) {
      var a = ra[i] * opacity;
      if (twinkle > 0) {
        a *= 1 - twinkle * (0.5 + 0.5 * math.sin(time * (2 + seed[i] * 4) + seed[i] * 20));
      }
      if (a < 0.01) continue;
      var x = rx[i], y = ry[i];
      var persp = 1.0;
      if (use3d) {
        final X = x - cx, Y = y - cy, Z = rz[i];
        final x1 = X * cS - Z * sS;
        final z1 = X * sS + Z * cS;
        final y2 = Y * cT - z1 * sT;
        final z2 = Y * sT + z1 * cT;
        persp = f / math.max(f * 0.1, f + z2);
        x = cx + x1 * persp;
        y = cy + y2 * persp;
        a *= (0.35 + 0.65 * persp).clamp(0.0, 1.0);
      }
      x += ox[i];
      y += oy[i];
      var sz = size[i] * persp;
      if (freeMode && cfg.sizeOverLife != 'constant' && life[i] > 0) {
        final lt = 1 - life[i] / maxLife[i];
        sz *= switch (cfg.sizeOverLife) {
          'grow' => 0.4 + 1.4 * lt,
          'shrink' => 1 - lt * 0.85,
          'pulse' => 1 + 0.35 * math.sin(time * 4 + seed[i] * 10),
          _ => 1.0,
        };
      }
      if (sz < 0.3) continue;
      final sc = sz / SpriteAtlas.cell;
      final si = spr[i];
      final ang = si == streakIdx ? math.atan2(vy[i], vx[i]) - math.pi / 2 : rot[i];
      final scos = sc * math.cos(ang), ssin = sc * math.sin(ang);
      final o4 = m * 4;
      _rst[o4] = scos;
      _rst[o4 + 1] = ssin;
      _rst[o4 + 2] = x - scos * half + ssin * half;
      _rst[o4 + 3] = y - ssin * half - scos * half;
      final rect = SpriteAtlas.rectOf(si);
      _rects[o4] = rect.left;
      _rects[o4 + 1] = rect.top;
      _rects[o4 + 2] = rect.right;
      _rects[o4 + 3] = rect.bottom;
      final rgb = _colors[i] & 0xFFFFFF;
      _colors2[m] = ((a.clamp(0.0, 1.0) * 255).round() << 24) | rgb;
      m++;
      if (glow > 0.01) {
        final gs = sc * (2.2 + glow * 1.6);
        final ga = a * glow * 0.55;
        if (ga > 0.01) {
          final g4 = g * 4;
          _grst[g4] = gs;
          _grst[g4 + 1] = 0;
          _grst[g4 + 2] = x - gs * half;
          _grst[g4 + 3] = y - gs * half;
          _grects[g4] = gRect.left;
          _grects[g4 + 1] = gRect.top;
          _grects[g4 + 2] = gRect.right;
          _grects[g4 + 3] = gRect.bottom;
          _gcolors[g] = ((ga.clamp(0.0, 1.0) * 255).round() << 24) | rgb;
          g++;
        }
      }
    }
    _drawn = m;
    _gdrawn = g;
  }

  // Colours for the main pass are written into a separate buffer so the
  // morph colour buffer is not clobbered.
  Int32List get _colors2 => _drawColors.length >= cap ? _drawColors : (_drawColors = Int32List(cap));
  Int32List _drawColors = Int32List(0);

  void paint(Canvas canvas) {
    if (cap == 0) return;
    final atlas = SpriteAtlas.image;
    if (_gdrawn > 0) {
      canvas.drawRawAtlas(
        atlas,
        Float32List.sublistView(_grst, 0, _gdrawn * 4),
        Float32List.sublistView(_grects, 0, _gdrawn * 4),
        Int32List.sublistView(_gcolors, 0, _gdrawn),
        BlendMode.modulate,
        null,
        Paint()
          ..blendMode = BlendMode.plus
          ..filterQuality = FilterQuality.low,
      );
    }
    if (_drawn > 0) {
      canvas.drawRawAtlas(
        atlas,
        Float32List.sublistView(_rst, 0, _drawn * 4),
        Float32List.sublistView(_rects, 0, _drawn * 4),
        Int32List.sublistView(_drawColors, 0, _drawn),
        BlendMode.modulate,
        null,
        Paint()
          ..blendMode = _additive ? BlendMode.plus : BlendMode.srcOver
          ..filterQuality = _pixelOnly ? FilterQuality.none : FilterQuality.low,
      );
    }
  }

  int get drawnCount => _drawn;
}

double _eo3(double t) {
  final u = 1 - t;
  return 1 - u * u * u;
}

double _ei3(double t) => t * t * t;

double _eio3(double t) => t < 0.5 ? 4 * t * t * t : 1 - math.pow(-2 * t + 2, 3) / 2;

double _eoBack(double t) {
  const c1 = 1.70158, c3 = c1 + 1;
  return 1 + c3 * math.pow(t - 1, 3) + c1 * math.pow(t - 1, 2);
}

int _lerpRgb(int a, int b, double t) {
  final ar = (a >> 16) & 255, ag = (a >> 8) & 255, ab = a & 255;
  final br = (b >> 16) & 255, bg = (b >> 8) & 255, bb = b & 255;
  return ((ar + (br - ar) * t).round() << 16) | ((ag + (bg - ag) * t).round() << 8) | (ab + (bb - ab) * t).round();
}
