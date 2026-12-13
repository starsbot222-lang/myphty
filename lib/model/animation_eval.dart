// Evaluates a layer's animated state at a given time: keyframe tracks first,
// then effect clips (entrance / emphasis / exit) layered on top.

import 'dart:math' as math;
import 'dart:ui';

import 'easing.dart';
import 'project.dart';

class ClipEffect {
  final String id;
  final String label;

  /// entrance, emphasis, exit
  final String kind;
  const ClipEffect(this.id, this.label, this.kind);
}

const clipEffects = <ClipEffect>[
  ClipEffect('fadeIn', 'Fade in', 'entrance'),
  ClipEffect('slideUp', 'Slide up', 'entrance'),
  ClipEffect('slideDown', 'Slide down', 'entrance'),
  ClipEffect('slideLeft', 'Slide from right', 'entrance'),
  ClipEffect('slideRight', 'Slide from left', 'entrance'),
  ClipEffect('zoomIn', 'Zoom in', 'entrance'),
  ClipEffect('pop', 'Pop', 'entrance'),
  ClipEffect('spinIn', 'Spin in', 'entrance'),
  ClipEffect('flipIn', 'Flip in (3D)', 'entrance'),
  ClipEffect('drop', 'Drop & bounce', 'entrance'),
  ClipEffect('bloom', 'Bloom', 'entrance'),
  ClipEffect('typewriter', 'Typewriter', 'entrance'),
  ClipEffect('pulse', 'Pulse', 'emphasis'),
  ClipEffect('heartbeat', 'Heartbeat', 'emphasis'),
  ClipEffect('float', 'Float', 'emphasis'),
  ClipEffect('shake', 'Shake', 'emphasis'),
  ClipEffect('wobble', 'Wobble', 'emphasis'),
  ClipEffect('swing', 'Swing', 'emphasis'),
  ClipEffect('spin', 'Spin', 'emphasis'),
  ClipEffect('bounce', 'Bounce', 'emphasis'),
  ClipEffect('flicker', 'Flicker', 'emphasis'),
  ClipEffect('flip3d', 'Flip 3D', 'emphasis'),
  ClipEffect('fadeOut', 'Fade out', 'exit'),
  ClipEffect('slideOutUp', 'Slide out up', 'exit'),
  ClipEffect('slideOutDown', 'Slide out down', 'exit'),
  ClipEffect('zoomOut', 'Zoom out', 'exit'),
  ClipEffect('shrink', 'Shrink away', 'exit'),
  ClipEffect('spinOut', 'Spin out', 'exit'),
  ClipEffect('flipOut', 'Flip out (3D)', 'exit'),
];

ClipEffect effectInfo(String id) =>
    clipEffects.firstWhere((e) => e.id == id, orElse: () => const ClipEffect('fadeIn', 'Fade in', 'entrance'));

class LayerState {
  double x = 0;
  double y = 0;
  double scale = 1;
  double rotation = 0;
  double opacity = 1;
  double rotX = 0;
  double rotY = 0;
  double reveal = 1;
  bool active = true;

  Offset get center => Offset(x, y);
}

double evalTrack(List<Keyframe> kfs, double t, double base) {
  if (kfs.isEmpty) return base;
  if (kfs.length == 1 || t <= kfs.first.time) return kfs.first.value;
  if (t >= kfs.last.time) return kfs.last.value;
  for (var i = 0; i < kfs.length - 1; i++) {
    final a = kfs[i], b = kfs[i + 1];
    if (t >= a.time && t <= b.time) {
      final span = b.time - a.time;
      final p = span <= 0 ? 1.0 : (t - a.time) / span;
      return a.value + (b.value - a.value) * ease(a.easing, p);
    }
  }
  return kfs.last.value;
}

void sortTracks(Layer l) {
  for (final t in l.tracks.values) {
    t.sort((a, b) => a.time.compareTo(b.time));
  }
}

LayerState evalLayer(Layer l, double t, {LayerState? into}) {
  final s = into ?? LayerState();
  s.x = evalTrack(l.tracks['x'] ?? const [], t, l.x);
  s.y = evalTrack(l.tracks['y'] ?? const [], t, l.y);
  s.scale = evalTrack(l.tracks['scale'] ?? const [], t, l.scale);
  s.rotation = evalTrack(l.tracks['rotation'] ?? const [], t, l.rotation);
  s.opacity = evalTrack(l.tracks['opacity'] ?? const [], t, l.opacity);
  s.rotX = 0;
  s.rotY = 0;
  s.reveal = 1;
  s.active = t >= l.inTime && (l.outTime == null || t <= l.outTime!);
  final h = l.height * s.scale;
  for (final c in l.clips) {
    _applyClip(c, t, s, l.width, h);
  }
  s.opacity = s.opacity.clamp(0.0, 1.0);
  return s;
}

void _applyClip(AnimClip c, double t, LayerState s, double w, double h) {
  final kind = effectInfo(c.effect).kind;
  final k = c.intensity;
  double p;
  if (kind == 'entrance') {
    if (t >= c.end) return;
    p = t <= c.start ? 0 : ease(c.easing, (t - c.start) / c.duration);
  } else if (kind == 'exit') {
    if (t <= c.start) return;
    p = t >= c.end ? 1 : ease(c.easing, (t - c.start) / c.duration);
  } else {
    if (t < c.start || (!c.loop && t > c.end)) return;
    // Emphasis: phase cycles once per duration.
    final cycle = (t - c.start) / math.max(0.05, c.duration);
    _emphasis(c.effect, cycle, k, s, w, h);
    return;
  }
  final q = kind == 'entrance' ? 1 - p : p; // amount of "away" from rest
  final dist = 160.0 * k;
  switch (c.effect) {
    case 'fadeIn':
    case 'fadeOut':
      s.opacity *= 1 - q;
    case 'slideUp':
      s.y += dist * q;
      s.opacity *= 1 - q;
    case 'slideDown':
      s.y -= dist * q;
      s.opacity *= 1 - q;
    case 'slideLeft':
      s.x += dist * q;
      s.opacity *= 1 - q;
    case 'slideRight':
      s.x -= dist * q;
      s.opacity *= 1 - q;
    case 'slideOutUp':
      s.y -= dist * q;
      s.opacity *= 1 - q;
    case 'slideOutDown':
      s.y += dist * q;
      s.opacity *= 1 - q;
    case 'zoomIn':
      s.scale *= 1 - 0.7 * q * k.clamp(0, 1.4);
      s.opacity *= 1 - q;
    case 'zoomOut':
      s.scale *= 1 + 0.8 * q * k;
      s.opacity *= 1 - q;
    case 'pop':
      s.scale *= (1 - q).clamp(0.0, 2.0);
      s.opacity *= q >= 1 ? 0 : 1;
    case 'shrink':
      s.scale *= 1 - q;
    case 'spinIn':
    case 'spinOut':
      s.rotation += (kind == 'entrance' ? -360 : 360) * q * k;
      s.scale *= 1 - q * 0.9;
      s.opacity *= 1 - q;
    case 'flipIn':
    case 'flipOut':
      s.rotY += 90 * q;
      s.opacity *= q > 0.98 ? 0 : 1;
    case 'drop':
      s.y -= 500 * q * k;
      s.opacity *= q > 0.98 ? 0 : 1;
    case 'bloom':
      s.scale *= 1 - q;
      s.rotation -= 120 * q * k;
      s.opacity *= 1 - q * 0.5;
    case 'typewriter':
      s.reveal = 1 - q;
  }
}

void _emphasis(String effect, double cycle, double k, LayerState s, double w, double h) {
  final ph = cycle * 2 * math.pi;
  switch (effect) {
    case 'pulse':
      s.scale *= 1 + 0.08 * k * math.sin(ph);
    case 'heartbeat':
      final f = cycle - cycle.floorToDouble();
      final beat = f < 0.15
          ? math.sin(f / 0.15 * math.pi)
          : (f < 0.35 ? 0.6 * math.sin((f - 0.15) / 0.2 * math.pi) : 0.0);
      s.scale *= 1 + 0.14 * k * beat;
    case 'float':
      s.y += 14 * k * math.sin(ph);
      s.rotation += 2 * k * math.sin(ph * 0.5);
    case 'shake':
      s.x += 10 * k * math.sin(ph * 4);
    case 'wobble':
      s.rotation += 6 * k * math.sin(ph * 2);
      s.x += 6 * k * math.sin(ph * 2 + 1);
    case 'swing':
      s.rotation += 15 * k * math.sin(ph);
    case 'spin':
      s.rotation += 360 * cycle * k;
    case 'bounce':
      s.y -= 40 * k * (math.sin(ph)).abs();
    case 'flicker':
      s.opacity *= 0.75 + 0.25 * math.sin(ph * 3) * math.sin(ph * 7.3);
    case 'flip3d':
      s.rotY += 360 * cycle * k;
  }
}

/// Converts a stage-space point into a layer's local box coordinates.
Offset toLayerLocal(Offset p, LayerState s, double w, double h) {
  final a = -s.rotation * math.pi / 180;
  final d = p - s.center;
  final rx = d.dx * math.cos(a) - d.dy * math.sin(a);
  final ry = d.dx * math.sin(a) + d.dy * math.cos(a);
  final sc = s.scale.abs() < 1e-4 ? 1e-4 : s.scale;
  return Offset(rx / sc + w / 2, ry / sc + h / 2);
}

/// Converts layer-local coordinates back into stage space.
Offset fromLayerLocal(Offset p, LayerState s, double w, double h) {
  final a = s.rotation * math.pi / 180;
  final dx = (p.dx - w / 2) * s.scale, dy = (p.dy - h / 2) * s.scale;
  return s.center + Offset(dx * math.cos(a) - dy * math.sin(a), dx * math.sin(a) + dy * math.cos(a));
}

bool hitLayer(Offset p, LayerState s, double w, double h) {
  final l = toLayerLocal(p, s, w, h);
  return l.dx >= 0 && l.dy >= 0 && l.dx <= w && l.dy <= h;
}
