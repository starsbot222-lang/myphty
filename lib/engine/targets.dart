// Morph targets: turns text, shapes, SVG, uploaded images and 3D forms into
// normalised point clouds that particles can assemble into.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../model/project.dart';
import 'shapes.dart';

class TargetKind {
  final String id;
  final String label;
  final String group;
  const TargetKind(this.id, this.label, this.group);
}

const targetKinds = <TargetKind>[
  TargetKind('none', 'Release (free particles)', 'Basic'),
  TargetKind('text', 'Text / name', 'Basic'),
  TargetKind('image', 'Uploaded image / silhouette', 'Basic'),
  TargetKind('svg', 'Custom SVG', 'Basic'),
  TargetKind('heart', 'Heart', 'Shapes'),
  TargetKind('rose', 'Rose', 'Shapes'),
  TargetKind('flower', 'Flower', 'Shapes'),
  TargetKind('butterfly', 'Butterfly', 'Shapes'),
  TargetKind('cake', 'Birthday cake', 'Shapes'),
  TargetKind('star', 'Star', 'Shapes'),
  TargetKind('circle', 'Circle', 'Shapes'),
  TargetKind('ring', 'Ring', 'Shapes'),
  TargetKind('crown', 'Crown', 'Shapes'),
  TargetKind('balloon', 'Balloon', 'Shapes'),
  TargetKind('moon', 'Moon', 'Shapes'),
  TargetKind('sparkle', 'Sparkle', 'Shapes'),
  TargetKind('gift', 'Gift', 'Shapes'),
  TargetKind('music', 'Music note', 'Shapes'),
  TargetKind('galaxy', 'Spiral galaxy', '3D'),
  TargetKind('sphere', 'Sphere', '3D'),
  TargetKind('torus', 'Torus', '3D'),
  TargetKind('helix', 'DNA helix', '3D'),
  TargetKind('cube', 'Cube', '3D'),
  TargetKind('heart3d', '3D heart', '3D'),
];

const transitions = <String>[
  'assemble',
  'morph',
  'explode',
  'implode',
  'dissolve',
  'disassemble',
  'wave',
  'spiral',
  'scatter',
  'fade',
];

class TargetPoints {
  /// x, y, z triplets, centred on 0, max extent 1.
  final Float32List pts;
  final Int32List? colors;
  final double bw;
  final double bh;
  int get count => pts.length ~/ 3;
  const TargetPoints(this.pts, this.colors, this.bw, this.bh);
}

/// Loads (asynchronously) and caches target point clouds.
class TargetLibrary {
  static final Map<String, TargetPoints?> _cache = {};
  static final Set<String> _loading = {};

  /// Fired whenever a target finishes loading.
  static final ValueNotifier<int> loaded = ValueNotifier(0);

  static TargetPoints? get(MorphTarget t, Map<String, Uint8List> assets) {
    if (t.kind == 'none') return null;
    final key = t.cacheKey;
    if (_cache.containsKey(key)) return _cache[key];
    if (!_loading.contains(key)) {
      _loading.add(key);
      _load(t, assets).then((v) {
        _cache[key] = v;
        _loading.remove(key);
        loaded.value++;
      }, onError: (_) {
        _cache[key] = null;
        _loading.remove(key);
      });
    }
    return null;
  }

  static bool isLoading(MorphTarget t) => _loading.contains(t.cacheKey);

  static Future<TargetPoints?> _load(MorphTarget t, Map<String, Uint8List> assets) async {
    switch (t.kind) {
      case 'sphere':
      case 'torus':
      case 'helix':
      case 'cube':
      case 'heart3d':
      case 'galaxy':
        return _procedural3d(t.kind);
      case 'text':
        return _text(t);
      case 'image':
        final bytes = t.assetId == null ? null : assets[t.assetId];
        if (bytes == null) return null;
        return _image(bytes, t);
      case 'svg':
        final p = parseSvg(t.svg);
        if (p == null) return null;
        return _raster((c, size) {
          c.drawPath(fitPathContain(p, Offset.zero & size), Paint()..color = Colors.white);
        }, const Size(400, 400), t);
      default:
        return _raster((c, size) {
          final r = Offset.zero & size;
          for (final part in buildShape(t.kind, r, sides: t.kind == 'flower' ? 6 : 5)) {
            final p = Paint()..color = part.defaultColor.withValues(alpha: 1);
            if (part.stroke) {
              p
                ..style = PaintingStyle.stroke
                ..strokeWidth = size.shortestSide * part.strokeW * 1.6
                ..strokeCap = StrokeCap.round;
            }
            c.drawPath(part.path, p);
          }
        }, const Size(400, 400), t, keepColors: true);
    }
  }

  static Future<TargetPoints?> _text(MorphTarget t) async {
    final base = TextStyle(
      fontSize: 150,
      fontWeight: FontWeight.values[((t.weight ~/ 100) - 1).clamp(0, 8)],
      color: Colors.white,
      height: 1.05,
    );
    final style = fontStyle(t.font, base);
    try {
      await GoogleFonts.pendingFonts();
    } catch (_) {}
    final tp = TextPainter(
      text: TextSpan(text: t.text.isEmpty ? ' ' : t.text, style: style),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 2400);
    final size = Size(tp.width + 40, tp.height + 40);
    return _raster((c, s) => tp.paint(c, const Offset(20, 20)), size, t);
  }

  static Future<TargetPoints?> _image(Uint8List bytes, MorphTarget t) async {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 240);
    final frame = await codec.getNextFrame();
    final img = frame.image;
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) return null;
    final w = img.width, h = img.height;
    final px = data.buffer.asUint8List();
    // Use alpha mask when the image has transparency, else luminance.
    var transparent = 0;
    for (var i = 3; i < px.length; i += 16) {
      if (px[i] < 128) transparent++;
    }
    final useAlpha = transparent > px.length / 16 * 0.05;
    return _sample(px, w, h, t, keepColors: true, useLum: !useAlpha);
  }

  static Future<TargetPoints?> _raster(void Function(Canvas, Size) draw, Size size, MorphTarget t,
      {bool keepColors = false}) async {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    draw(c, size);
    final w = size.width.ceil(), h = size.height.ceil();
    final img = await rec.endRecording().toImage(w, h);
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) return null;
    return _sample(data.buffer.asUint8List(), w, h, t, keepColors: keepColors);
  }

  static TargetPoints? _sample(Uint8List px, int w, int h, MorphTarget t, {bool keepColors = false, bool useLum = false}) {
    final step = math.max(1, math.sqrt(w * h / 45000).floor());
    final thr = t.threshold.clamp(0.0, 1.0);
    bool on(int x, int y) {
      if (x < 0 || y < 0 || x >= w || y >= h) return false;
      final i = (y * w + x) * 4;
      if (useLum) {
        if (thr <= 0.01) return true;
        final lum = (px[i] * 0.299 + px[i + 1] * 0.587 + px[i + 2] * 0.114) / 255;
        final dark = lum < thr;
        return t.invert ? !dark : dark;
      }
      final a = px[i + 3] / 255;
      final inside = a > (thr * 0.9 + 0.05);
      return t.invert ? !inside : inside;
    }

    final xs = <double>[], ys = <double>[];
    final cols = <int>[];
    for (var y = 0; y < h; y += step) {
      for (var x = 0; x < w; x += step) {
        if (!on(x, y)) continue;
        if (t.outline && on(x - step, y) && on(x + step, y) && on(x, y - step) && on(x, y + step)) continue;
        xs.add(x.toDouble());
        ys.add(y.toDouble());
        if (keepColors) {
          final i = (y * w + x) * 4;
          cols.add(0xFF000000 | (px[i] << 16) | (px[i + 1] << 8) | px[i + 2]);
        }
      }
    }
    if (xs.isEmpty) return null;
    var minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
    for (var i = 0; i < xs.length; i++) {
      minX = math.min(minX, xs[i]);
      maxX = math.max(maxX, xs[i]);
      minY = math.min(minY, ys[i]);
      maxY = math.max(maxY, ys[i]);
    }
    final ext = math.max(1.0, math.max(maxX - minX, maxY - minY));
    final cx = (minX + maxX) / 2, cy = (minY + maxY) / 2;
    // Shuffle so any prefix covers the shape uniformly (adaptive quality).
    final order = List<int>.generate(xs.length, (i) => i)..shuffle(math.Random(42));
    final n = math.min(order.length, 24000);
    final pts = Float32List(n * 3);
    final colors = keepColors ? Int32List(n) : null;
    for (var k = 0; k < n; k++) {
      final i = order[k];
      pts[k * 3] = (xs[i] - cx) / ext;
      pts[k * 3 + 1] = (ys[i] - cy) / ext;
      pts[k * 3 + 2] = 0;
      if (colors != null) colors[k] = cols[i];
    }
    return TargetPoints(pts, colors, math.max(0.05, (maxX - minX) / ext), math.max(0.05, (maxY - minY) / ext));
  }

  static TargetPoints _procedural3d(String kind) {
    final rnd = math.Random(3);
    const n = 7000;
    final pts = Float32List(n * 3);
    Int32List? colors;
    double g() => (rnd.nextDouble() + rnd.nextDouble() + rnd.nextDouble() - 1.5) / 1.5;
    for (var i = 0; i < n; i++) {
      double x = 0, y = 0, z = 0;
      switch (kind) {
        case 'sphere':
          final phi = math.acos(1 - 2 * (i + 0.5) / n);
          final th = math.pi * (1 + math.sqrt(5)) * i;
          x = 0.5 * math.cos(th) * math.sin(phi);
          y = 0.5 * math.cos(phi);
          z = 0.5 * math.sin(th) * math.sin(phi);
        case 'torus':
          final u = rnd.nextDouble() * 2 * math.pi, v = rnd.nextDouble() * 2 * math.pi;
          x = (0.33 + 0.14 * math.cos(v)) * math.cos(u);
          z = (0.33 + 0.14 * math.cos(v)) * math.sin(u);
          y = 0.14 * math.sin(v);
        case 'helix':
          final tt = rnd.nextDouble();
          final a = tt * math.pi * 6;
          y = tt - 0.5;
          final kindPt = i % 5;
          if (kindPt < 2) {
            final off = kindPt == 0 ? 0.0 : math.pi;
            x = 0.22 * math.cos(a + off);
            z = 0.22 * math.sin(a + off);
          } else {
            final rung = (tt * 24).floorToDouble() / 24;
            final ra = rung * math.pi * 6;
            y = rung - 0.5;
            final f = rnd.nextDouble() * 2 - 1;
            x = 0.22 * math.cos(ra) * f;
            z = 0.22 * math.sin(ra) * f;
          }
        case 'cube':
          final face = rnd.nextInt(6);
          final a = rnd.nextDouble() - 0.5, b = rnd.nextDouble() - 0.5;
          const h = 0.32;
          switch (face) {
            case 0:
              x = h;
              y = a * 0.64;
              z = b * 0.64;
            case 1:
              x = -h;
              y = a * 0.64;
              z = b * 0.64;
            case 2:
              y = h;
              x = a * 0.64;
              z = b * 0.64;
            case 3:
              y = -h;
              x = a * 0.64;
              z = b * 0.64;
            case 4:
              z = h;
              x = a * 0.64;
              y = b * 0.64;
            default:
              z = -h;
              x = a * 0.64;
              y = b * 0.64;
          }
        case 'heart3d':
          for (var tries = 0; tries < 400; tries++) {
            final px = rnd.nextDouble() * 3 - 1.5, py = rnd.nextDouble() * 3 - 1.5, pz = rnd.nextDouble() * 3 - 1.5;
            final a = px * px + 2.25 * pz * pz + py * py - 1;
            final f = a * a * a - px * px * py * py * py - 0.1125 * pz * pz * py * py * py;
            if (f <= 0 && f > -0.03) {
              x = px / 3;
              y = -py / 3;
              z = pz / 3;
              break;
            }
          }
        case 'galaxy':
          colors ??= Int32List(n);
          final arm = i % 3;
          final r = math.pow(rnd.nextDouble(), 0.8) * 0.5;
          final a = arm * 2 * math.pi / 3 + r * 9 + g() * (0.5 * (0.55 - r));
          x = r * math.cos(a) + g() * 0.02;
          y = r * math.sin(a) + g() * 0.02;
          z = g() * 0.04 * (1 - r * 1.5);
          final tcol = Color.lerp(const Color(0xFFFFF1C1),
              arm == 1 ? const Color(0xFFFF6FD8) : const Color(0xFF7B9CFF), (r * 2.4).clamp(0.0, 1.0))!;
          colors[i] = tcol.toARGB32();
      }
      pts[i * 3] = x;
      pts[i * 3 + 1] = y;
      pts[i * 3 + 2] = z;
    }
    return TargetPoints(pts, colors, 1, 1);
  }
}

/// Resolves a Google Font by name, falling back to the base style.
TextStyle fontStyle(String family, TextStyle base) {
  if (family.trim().isEmpty) return base;
  try {
    return GoogleFonts.getFont(family.trim(), textStyle: base);
  } catch (_) {
    return base;
  }
}
