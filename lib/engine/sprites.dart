// Pre-rendered white sprite atlas. Particles are drawn with a single
// drawRawAtlas call per layer (colour applied via BlendMode.modulate), which
// keeps thousands of particles cheap on every platform.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'shapes.dart';

class SpriteInfo {
  final String id;
  final String label;
  const SpriteInfo(this.id, this.label);
}

const sprites = <SpriteInfo>[
  SpriteInfo('circle', 'Dot'),
  SpriteInfo('pixel', 'Pixel'),
  SpriteInfo('glow', 'Glow'),
  SpriteInfo('star', 'Star'),
  SpriteInfo('sparkle', 'Sparkle'),
  SpriteInfo('heart', 'Heart'),
  SpriteInfo('flower', 'Flower'),
  SpriteInfo('petal', 'Petal'),
  SpriteInfo('smoke', 'Smoke'),
  SpriteInfo('droplet', 'Liquid'),
  SpriteInfo('triangle', 'Triangle'),
  SpriteInfo('hexagon', 'Hexagon'),
  SpriteInfo('ring', 'Ring'),
  SpriteInfo('sphere', '3D sphere'),
  SpriteInfo('snowflake', 'Snowflake'),
  SpriteInfo('streak', 'Rain streak'),
  SpriteInfo('confetti', 'Confetti'),
  SpriteInfo('bokeh', 'Bokeh'),
  SpriteInfo('leaf', 'Leaf'),
  SpriteInfo('diamond', 'Diamond'),
  SpriteInfo('cube', '3D cube'),
  SpriteInfo('butterfly', 'Butterfly'),
  SpriteInfo('rose', 'Rose'),
  SpriteInfo('square', 'Square'),
  SpriteInfo('firefly', 'Firefly'),
];

class SpriteAtlas {
  static const cell = 64.0;
  static const cols = 5;
  static ui.Image? _image;
  static final Map<String, int> _index = {for (var i = 0; i < sprites.length; i++) sprites[i].id: i};

  static ui.Image get image => _image ??= _build();

  static int indexOf(String id) => _index[id] ?? 0;

  static Rect rectOf(int i) => Rect.fromLTWH((i % cols) * cell, (i ~/ cols) * cell, cell, cell);

  static ui.Image _build() {
    final rows = (sprites.length / cols).ceil();
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    for (var i = 0; i < sprites.length; i++) {
      final r = rectOf(i);
      c.save();
      c.clipRect(r);
      c.translate(r.left, r.top);
      _draw(c, sprites[i].id);
      c.restore();
    }
    return rec.endRecording().toImageSync((cols * cell).toInt(), (rows * cell).toInt());
  }

  static void _draw(Canvas c, String id) {
    const s = cell;
    const ctr = Offset(s / 2, s / 2);
    final white = Paint()..color = Colors.white;
    Paint radial(List<Color> colors, List<double> stops, [double r = s / 2]) => Paint()
      ..shader = ui.Gradient.radial(ctr, r, colors, stops);
    void shape(String kind, double inset, {int sides = 5, double inner = 0.45}) {
      for (final part in buildShape(kind, Rect.fromLTWH(inset, inset, s - inset * 2, s - inset * 2),
          sides: sides, inner: inner)) {
        final p = Paint()..color = Colors.white.withValues(alpha: part.role == 'fill' ? 1 : 0.8);
        if (part.stroke) {
          p
            ..style = PaintingStyle.stroke
            ..strokeWidth = (s - inset * 2) * part.strokeW;
        }
        c.drawPath(part.path, p);
      }
    }

    switch (id) {
      case 'circle':
        c.drawCircle(ctr, s * 0.42, white);
      case 'pixel':
      case 'square':
        c.drawRect(Rect.fromCenter(center: ctr, width: s * 0.8, height: s * 0.8), white);
      case 'glow':
        c.drawCircle(
            ctr, s / 2, radial([Colors.white, Colors.white.withValues(alpha: 0.35), Colors.transparent], [0, 0.25, 1]));
      case 'firefly':
        c.drawCircle(ctr, s / 2,
            radial([Colors.white, Colors.white.withValues(alpha: 0.6), Colors.transparent], [0, 0.12, 1]));
      case 'star':
        shape('star', 4, sides: 5, inner: 0.45);
      case 'sparkle':
        shape('sparkle', 2);
        c.drawCircle(ctr, s * 0.12, white);
      case 'heart':
        shape('heart', 4);
      case 'flower':
        shape('flower', 3, sides: 6);
      case 'petal':
        shape('petal', 6);
      case 'leaf':
        shape('leaf', 6);
      case 'butterfly':
        shape('butterfly', 3);
      case 'rose':
        shape('rose', 3);
      case 'smoke':
        final rnd = math.Random(7);
        for (var k = 0; k < 7; k++) {
          final o = ctr + Offset((rnd.nextDouble() - 0.5) * s * 0.35, (rnd.nextDouble() - 0.5) * s * 0.35);
          c.drawCircle(
              o,
              s * 0.25,
              Paint()
                ..shader = ui.Gradient.radial(o, s * 0.25,
                    [Colors.white.withValues(alpha: 0.35), Colors.white.withValues(alpha: 0)]));
        }
      case 'droplet':
        final p = Path()
          ..moveTo(s / 2, s * 0.06)
          ..cubicTo(s * 0.62, s * 0.3, s * 0.84, s * 0.48, s * 0.84, s * 0.64)
          ..arcToPoint(Offset(s * 0.16, s * 0.64), radius: Radius.circular(s * 0.34))
          ..cubicTo(s * 0.16, s * 0.48, s * 0.38, s * 0.3, s / 2, s * 0.06)
          ..close();
        c.drawPath(p, Paint()..color = Colors.white.withValues(alpha: 0.85));
        c.drawCircle(Offset(s * 0.38, s * 0.62), s * 0.08, white);
      case 'triangle':
        shape('triangle', 6);
      case 'hexagon':
        shape('polygon', 4, sides: 6);
      case 'diamond':
        shape('polygon', 4, sides: 4);
      case 'ring':
        c.drawCircle(
            ctr,
            s * 0.36,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = s * 0.1
              ..color = Colors.white);
      case 'bokeh':
        c.drawCircle(ctr, s * 0.46, Paint()..color = Colors.white.withValues(alpha: 0.35));
        c.drawCircle(
            ctr,
            s * 0.44,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = s * 0.04
              ..color = Colors.white.withValues(alpha: 0.8));
      case 'sphere':
        c.drawCircle(
            ctr,
            s * 0.46,
            Paint()
              ..shader = ui.Gradient.radial(Offset(s * 0.36, s * 0.34), s * 0.6,
                  [Colors.white, const Color(0xFFBDBDBD), const Color(0xFF3A3A3A)], [0, 0.45, 1]));
      case 'cube':
        final top = Path()
          ..moveTo(s * 0.5, s * 0.08)
          ..lineTo(s * 0.9, s * 0.28)
          ..lineTo(s * 0.5, s * 0.48)
          ..lineTo(s * 0.1, s * 0.28)
          ..close();
        final left = Path()
          ..moveTo(s * 0.1, s * 0.28)
          ..lineTo(s * 0.5, s * 0.48)
          ..lineTo(s * 0.5, s * 0.92)
          ..lineTo(s * 0.1, s * 0.72)
          ..close();
        final right = Path()
          ..moveTo(s * 0.9, s * 0.28)
          ..lineTo(s * 0.5, s * 0.48)
          ..lineTo(s * 0.5, s * 0.92)
          ..lineTo(s * 0.9, s * 0.72)
          ..close();
        c.drawPath(top, white);
        c.drawPath(left, Paint()..color = const Color(0xFFB0B0B0));
        c.drawPath(right, Paint()..color = const Color(0xFF6E6E6E));
      case 'snowflake':
        final p = Paint()
          ..color = Colors.white
          ..strokeWidth = s * 0.06
          ..strokeCap = StrokeCap.round;
        for (var k = 0; k < 6; k++) {
          final a = k * math.pi / 3;
          final d = Offset(math.cos(a), math.sin(a));
          c.drawLine(ctr, ctr + d * s * 0.44, p);
          final m = ctr + d * s * 0.26;
          final n1 = Offset(math.cos(a + 0.7), math.sin(a + 0.7));
          final n2 = Offset(math.cos(a - 0.7), math.sin(a - 0.7));
          c.drawLine(m, m + n1 * s * 0.12, p);
          c.drawLine(m, m + n2 * s * 0.12, p);
        }
      case 'streak':
        c.drawRRect(
            RRect.fromRectAndRadius(Rect.fromCenter(center: ctr, width: s * 0.08, height: s * 0.9),
                Radius.circular(s * 0.04)),
            Paint()
              ..shader = ui.Gradient.linear(const Offset(0, 0), const Offset(0, s),
                  [Colors.white.withValues(alpha: 0), Colors.white]));
      case 'confetti':
        c.drawRect(Rect.fromCenter(center: ctr, width: s * 0.5, height: s * 0.85), white);
    }
  }
}
