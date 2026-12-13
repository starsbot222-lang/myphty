import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../engine/mesh3d.dart';
import '../engine/particle_engine.dart';
import '../engine/shapes.dart';
import '../engine/targets.dart';
import '../model/project.dart';
import 'runtime.dart';

// ---------------------------------------------------------------------------
// Shapes / SVG
// ---------------------------------------------------------------------------

/// Evenly spaced stops (dart:ui requires them for more than two colours).
List<double>? evenStops(int n) => n <= 2 ? null : [for (var i = 0; i < n; i++) i / (n - 1)];

Shader? fillShader(List<Color> colors, String type, double angle, Rect r) {
  if (colors.length < 2) return null;
  final a = angle * math.pi / 180;
  final d = Offset(math.cos(a), math.sin(a)) * (r.longestSide / 2);
  final stops = evenStops(colors.length);
  switch (type) {
    case 'radial':
      return ui.Gradient.radial(r.center, r.longestSide / 2, colors, stops);
    case 'sweep':
      return ui.Gradient.sweep(r.center, colors, stops, TileMode.clamp, a, a + math.pi * 2);
    default:
      return ui.Gradient.linear(r.center - d, r.center + d, colors, stops);
  }
}

class ShapePainter extends CustomPainter {
  ShapePainter(this.d);
  final ShapeData d;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final parts = buildShape(d.kind, r, sides: d.sides, inner: d.inner, radius: d.radius, svg: d.svg);
    final base = d.fill.isEmpty ? Colors.pink : d.fill.first;
    final detail = Color.lerp(base, Colors.black, 0.55)!;
    if (d.glow > 0) {
      final gp = Paint()
        ..color = base.withValues(alpha: 0.8)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, d.glow);
      for (final p in parts) {
        if (!p.stroke) canvas.drawPath(p.path, gp);
      }
    }
    final shader = fillShader(d.fill, d.gradient, d.gradientAngle, r);
    for (final p in parts) {
      final paint = Paint()..isAntiAlias = true;
      switch (p.role) {
        case 'fill':
          if (shader != null) {
            paint.shader = shader;
          } else {
            paint.color = base;
          }
        case 'accent':
          paint.color = d.accent;
        default:
          paint.color = detail;
      }
      if (p.stroke) {
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.shortestSide * p.strokeW
          ..strokeCap = StrokeCap.round;
      }
      canvas.drawPath(p.path, paint);
    }
    if (d.strokeWidth > 0) {
      final sp = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = d.strokeWidth
        ..strokeJoin = StrokeJoin.round
        ..color = d.stroke;
      for (final p in parts) {
        if (!p.stroke) canvas.drawPath(p.path, sp);
      }
    }
  }

  @override
  bool shouldRepaint(covariant ShapePainter old) => true;
}

// ---------------------------------------------------------------------------
// Particles & 3D
// ---------------------------------------------------------------------------

class EnginePainter extends CustomPainter {
  EnginePainter(this.lookup, Listenable repaint) : super(repaint: repaint);
  final ParticleEngine? Function() lookup;

  @override
  void paint(Canvas canvas, Size size) => lookup()?.paint(canvas);

  @override
  bool shouldRepaint(covariant EnginePainter old) => true;
}

class FxPainter extends CustomPainter {
  FxPainter(this.rt) : super(repaint: rt.frame);
  final SceneRuntime rt;

  @override
  void paint(Canvas canvas, Size size) {
    for (final e in rt.fxEngines) {
      e.paint(canvas);
    }
  }

  @override
  bool shouldRepaint(covariant FxPainter old) => false;
}

class MeshPainter extends CustomPainter {
  MeshPainter(this.d, this.rt) : super(repaint: rt.frame);
  final Object3DData d;
  final SceneRuntime rt;

  @override
  void paint(Canvas canvas, Size size) => paintMesh(canvas, size, d, rt.realTime);

  @override
  bool shouldRepaint(covariant MeshPainter old) => true;
}

// ---------------------------------------------------------------------------
// Swipe to reveal
// ---------------------------------------------------------------------------

TextPainter _tp(String text, TextStyle style, double maxW, {TextAlign align = TextAlign.center}) =>
    TextPainter(text: TextSpan(text: text, style: style), textAlign: align, textDirection: TextDirection.ltr)
      ..layout(maxWidth: math.max(10, maxW));

class RevealPainter extends CustomPainter {
  RevealPainter(this.d, this.rt, this.id) : super(repaint: rt.frame);
  final RevealData d;
  final SceneRuntime rt;
  final String id;
  TextPainter? _hidden, _label;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(r, Radius.circular(size.shortestSide * 0.08));
    canvas.drawRRect(rr, Paint()..color = d.background);
    _hidden ??= _tp(d.hiddenText,
        fontStyle(d.font, TextStyle(fontSize: d.fontSize, color: d.textColor, fontWeight: FontWeight.w700)),
        size.width * 0.9);
    _hidden!.paint(canvas, r.center - Offset(_hidden!.width / 2, _hidden!.height / 2));

    final st = rt.reveals[id];
    var coverAlpha = 1.0;
    if (st != null && st.done) coverAlpha = (1 - (rt.realTime - st.doneAt) / 0.7).clamp(0.0, 1.0);
    if (coverAlpha <= 0) return;
    canvas.saveLayer(r, Paint()..color = Colors.white.withValues(alpha: coverAlpha));
    canvas.clipRRect(rr);
    canvas.drawRect(
        r,
        Paint()
          ..shader = fillShader(d.cover.length > 1 ? d.cover : [d.cover.first, d.cover.first], 'linear', 45, r));
    // Glitter pattern.
    final rnd = math.Random(5);
    final gp = Paint()..color = Colors.white.withValues(alpha: 0.35);
    for (var i = 0; i < 70; i++) {
      final o = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      final tw = 0.5 + 0.5 * math.sin(rt.realTime * 3 + i);
      canvas.drawCircle(o, 1 + 2 * tw, gp);
    }
    _label ??= _tp(d.coverLabel,
        TextStyle(fontSize: math.max(14, size.shortestSide * 0.09), color: Colors.white, fontWeight: FontWeight.w700),
        size.width * 0.9);
    final pulse = 0.75 + 0.25 * math.sin(rt.realTime * 3);
    canvas.save();
    canvas.translate(r.center.dx, r.center.dy);
    canvas.scale(0.97 + 0.03 * pulse);
    _label!.paint(canvas, Offset(-_label!.width / 2, -_label!.height / 2));
    canvas.restore();
    if (st != null) {
      final ep = Paint()
        ..blendMode = BlendMode.clear
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = d.brush;
      for (final s in st.strokes) {
        if (s.length == 1) {
          canvas.drawCircle(s.first, d.brush / 2, Paint()..blendMode = BlendMode.clear);
        } else {
          canvas.drawPath(Path()..addPolygon(s, false), ep);
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant RevealPainter old) => true;
}

// ---------------------------------------------------------------------------
// Envelope
// ---------------------------------------------------------------------------

class EnvelopePainter extends CustomPainter {
  EnvelopePainter(this.d, this.rt, this.id) : super(repaint: rt.frame);
  final EnvelopeData d;
  final SceneRuntime rt;
  final String id;
  TextPainter? _msg, _label;

  @override
  void paint(Canvas canvas, Size size) {
    final st = rt.envelopes[id];
    final open = st?.open ?? false;
    final ot = open ? rt.realTime - st!.openAt : 0.0;
    final flapP = open ? Curves.easeInOut.transform((ot / 0.6).clamp(0.0, 1.0)) : 0.0;
    final riseP = open ? Curves.easeOutCubic.transform(((ot - 0.45) / 0.9).clamp(0.0, 1.0)) : 0.0;
    final growP = open ? Curves.easeInOutCubic.transform(((ot - 1.4) / 0.8).clamp(0.0, 1.0)) : 0.0;

    final bob = open ? 0.0 : math.sin(rt.realTime * 2.2) * size.height * 0.015;
    final bodyH = size.height * 0.6;
    final body = Rect.fromLTWH(0, size.height - bodyH + bob, size.width, bodyH);
    final dark = Color.lerp(d.color, Colors.black, 0.25)!;
    final light = Color.lerp(d.color, Colors.white, 0.12)!;
    final rad = Radius.circular(size.shortestSide * 0.04);

    // Back.
    canvas.drawRRect(RRect.fromRectAndRadius(body, rad), Paint()..color = dark);

    // Flap (behind letter once opened past halfway).
    void drawFlap() {
      final sy = 1 - 2 * flapP; // 1 -> -1
      final tip = Offset(body.center.dx, body.top + body.height * 0.55 * sy);
      final flap = Path()
        ..moveTo(body.left, body.top)
        ..lineTo(body.right, body.top)
        ..lineTo(tip.dx, tip.dy)
        ..close();
      canvas.drawPath(flap, Paint()..color = sy > 0 ? light : dark);
      if (sy > 0.6) {
        final sealC = Offset(tip.dx, body.top + body.height * 0.5 * sy);
        canvas.drawCircle(sealC, size.shortestSide * 0.07, Paint()..color = d.seal);
        final s = size.shortestSide * 0.08;
        final hp = heartUnitPath().transform(
            Float64List.fromList([s, 0, 0, 0, 0, s, 0, 0, 0, 0, 1, 0, sealC.dx - s / 2, sealC.dy - s / 2, 0, 1]));
        canvas.drawPath(hp, Paint()..color = d.color);
      }
    }

    if (flapP > 0.5) drawFlap();

    // Letter.
    final letterW = size.width * 0.86, letterH = bodyH * 0.9;
    final baseRect = Rect.fromLTWH(
        (size.width - letterW) / 2, body.top + bodyH * 0.08 - riseP * size.height * 0.55, letterW, letterH);
    final fullRect = Rect.fromLTWH(-size.width * 0.05, -size.height * 0.05, size.width * 1.1, size.height * 1.1);
    final lr = Rect.lerp(baseRect, fullRect, growP)!;
    void drawLetter() {
      canvas.drawRRect(RRect.fromRectAndRadius(lr, rad), Paint()..color = d.paper);
      canvas.drawRRect(
          RRect.fromRectAndRadius(lr, rad),
          Paint()
            ..style = PaintingStyle.stroke
            ..color = Colors.black12);
      if (riseP > 0.6) {
        _msg ??= _tp(d.message,
            fontStyle(d.font, TextStyle(fontSize: size.width * 0.085, color: d.messageColor, height: 1.25)),
            size.width * 0.95);
        final s = (lr.width * 0.88) / _msg!.width;
        final sc = math.min(s, (lr.height * 0.8) / math.max(1, _msg!.height));
        canvas.save();
        canvas.translate(lr.center.dx, lr.center.dy);
        canvas.scale(sc);
        _msg!.paint(canvas, Offset(-_msg!.width / 2, -_msg!.height / 2));
        canvas.restore();
      }
    }

    if (growP <= 0) drawLetter();

    // Front pocket.
    final pocket = Path()
      ..moveTo(body.left, body.top)
      ..lineTo(body.center.dx, body.top + body.height * 0.55)
      ..lineTo(body.right, body.top)
      ..lineTo(body.right, body.bottom)
      ..lineTo(body.left, body.bottom)
      ..close();
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(body, rad));
    canvas.drawPath(pocket, Paint()..color = d.color);
    canvas.drawPath(
        Path()
          ..moveTo(body.left, body.bottom)
          ..lineTo(body.center.dx, body.top + body.height * 0.5)
          ..lineTo(body.right, body.bottom),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = dark.withValues(alpha: 0.5));
    canvas.restore();

    if (flapP <= 0.5) drawFlap();
    if (growP > 0) drawLetter();

    if (!open) {
      _label ??= _tp(d.label,
          TextStyle(fontSize: size.width * 0.07, color: Colors.white, fontWeight: FontWeight.w700), size.width);
      final a = 0.6 + 0.4 * math.sin(rt.realTime * 3);
      final lo = Offset(size.width / 2 - _label!.width / 2, body.top - _label!.height - size.height * 0.06);
      canvas.saveLayer(null, Paint()..color = Colors.white.withValues(alpha: a));
      _label!.paint(canvas, lo);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant EnvelopePainter old) => true;
}

// ---------------------------------------------------------------------------
// Birthday candles
// ---------------------------------------------------------------------------

List<Offset> candleFlamePositions(CandleData d, Size size) {
  final n = d.count.clamp(1, 12);
  final topL = size.width * 0.24, topR = size.width * 0.76;
  final y = size.height * 0.36;
  return [
    for (var i = 0; i < n; i++) Offset(topL + (topR - topL) * (n == 1 ? 0.5 : (i + 0.5) / n), y - size.height * 0.12)
  ];
}

class CandlesPainter extends CustomPainter {
  CandlesPainter(this.d, this.rt, this.id) : super(repaint: rt.frame);
  final CandleData d;
  final SceneRuntime rt;
  final String id;
  TextPainter? _label, _done;

  @override
  void paint(Canvas canvas, Size size) {
    final st = rt.candles[id];
    final out = st?.out ?? false;
    final w = size.width, h = size.height;
    final t = rt.realTime;
    // Plate.
    canvas.drawOval(Rect.fromCenter(center: Offset(w / 2, h * 0.93), width: w * 0.95, height: h * 0.08),
        Paint()..color = Colors.white.withValues(alpha: 0.85));
    // Tiers.
    final bottom = RRect.fromLTRBR(w * 0.1, h * 0.6, w * 0.9, h * 0.92, Radius.circular(w * 0.03));
    final top = RRect.fromLTRBR(w * 0.2, h * 0.36, w * 0.8, h * 0.61, Radius.circular(w * 0.03));
    final cakeDark = Color.lerp(d.cake, Colors.black, 0.12)!;
    canvas.drawRRect(bottom, Paint()..color = cakeDark);
    canvas.drawRRect(top, Paint()..color = d.cake);
    void drip(RRect r) {
      final p = Path()..moveTo(r.left, r.top);
      p.lineTo(r.right, r.top);
      p.lineTo(r.right, r.top + h * 0.04);
      const n = 7;
      for (var i = n; i > 0; i--) {
        final x0 = r.left + r.width * i / n, x1 = r.left + r.width * (i - 1) / n;
        p.quadraticBezierTo((x0 + x1) / 2, r.top + h * (i.isEven ? 0.1 : 0.06), x1, r.top + h * 0.04);
      }
      p.close();
      canvas.drawPath(p, Paint()..color = d.frosting);
    }

    drip(bottom);
    drip(top);
    // Sprinkles.
    final rnd = math.Random(9);
    for (var i = 0; i < 26; i++) {
      final x = w * 0.14 + rnd.nextDouble() * w * 0.72, y = h * 0.72 + rnd.nextDouble() * h * 0.17;
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: w * 0.022, height: w * 0.008),
              const Radius.circular(2)),
          Paint()..color = d.candles[i % d.candles.length]);
    }
    // Candles.
    final flames = candleFlamePositions(d, size);
    final cw = w * 0.035, chh = h * 0.12;
    for (var i = 0; i < flames.length; i++) {
      final f = flames[i];
      final body = Rect.fromLTWH(f.dx - cw / 2, f.dy + h * 0.02, cw, chh);
      canvas.drawRRect(RRect.fromRectAndRadius(body, Radius.circular(cw * 0.3)),
          Paint()..color = d.candles[i % d.candles.length]);
      // Stripes.
      for (var k = 1; k < 4; k++) {
        canvas.drawLine(Offset(body.left, body.top + chh * k / 4), Offset(body.right, body.top + chh * k / 4 - cw * 0.6),
            Paint()
              ..color = Colors.white.withValues(alpha: 0.6)
              ..strokeWidth = cw * 0.18);
      }
      canvas.drawLine(Offset(f.dx, f.dy + h * 0.02), Offset(f.dx, f.dy), Paint()..color = Colors.black87..strokeWidth = 2);
      if (!out) {
        final lean = math.sin(t * 7 + i * 1.7) * 2 + rt.micLevel * 60;
        final flick = 1 + 0.12 * math.sin(t * 13 + i * 2.1) + 0.06 * math.sin(t * 23 + i);
        final fh = h * 0.085 * flick, fw = w * 0.032;
        final tip = Offset(f.dx + lean, f.dy - fh);
        canvas.drawCircle(f + Offset(lean * 0.4, -fh * 0.45), fw * 2.4,
            Paint()
              ..shader = ui.Gradient.radial(f + Offset(lean * 0.4, -fh * 0.45), fw * 2.4,
                  [d.flame.withValues(alpha: 0.55), d.flame.withValues(alpha: 0)])
              ..blendMode = BlendMode.plus);
        final flame = Path()
          ..moveTo(f.dx, f.dy)
          ..quadraticBezierTo(f.dx - fw, f.dy - fh * 0.35, tip.dx, tip.dy)
          ..quadraticBezierTo(f.dx + fw, f.dy - fh * 0.35, f.dx, f.dy)
          ..close();
        canvas.drawPath(
            flame,
            Paint()
              ..shader = ui.Gradient.linear(tip, f, [d.flame, Colors.white]));
      } else {
        final since = t - st!.outAt;
        final a = (1 - since / 1.5).clamp(0.0, 1.0);
        if (a > 0) canvas.drawCircle(f, 2.5, Paint()..color = const Color(0xFFFF6A2B).withValues(alpha: a));
      }
    }
    // Label.
    final text = out ? d.doneLabel : d.label;
    if (text.isNotEmpty) {
      final tp = out
          ? (_done ??= _tp(text, TextStyle(fontSize: w * 0.07, color: Colors.white, fontWeight: FontWeight.w700), w))
          : (_label ??= _tp(text, TextStyle(fontSize: w * 0.065, color: Colors.white, fontWeight: FontWeight.w700), w));
      tp.paint(canvas, Offset(w / 2 - tp.width / 2, h * 0.02));
    }
  }

  @override
  bool shouldRepaint(covariant CandlesPainter old) => true;
}

// ---------------------------------------------------------------------------
// Text
// ---------------------------------------------------------------------------

FontWeight fontWeightOf(int w) => FontWeight.values[((w ~/ 100) - 1).clamp(0, 8)];

class TextLayerView extends StatelessWidget {
  const TextLayerView({super.key, required this.d, this.reveal = 1});
  final TextData d;
  final double reveal;

  @override
  Widget build(BuildContext context) {
    final align = switch (d.align) {
      'left' => TextAlign.left,
      'right' => TextAlign.right,
      _ => TextAlign.center,
    };
    final base = TextStyle(
      fontSize: d.size,
      fontWeight: fontWeightOf(d.weight),
      fontStyle: d.italic ? FontStyle.italic : FontStyle.normal,
      letterSpacing: d.letterSpacing,
      height: d.lineHeight,
    );
    final styled = fontStyle(d.font, base);
    final gradient = d.colors.length > 1;
    final shown = (d.text.length * reveal.clamp(0.0, 1.0)).round();
    final visible = d.text.substring(0, shown), hidden = d.text.substring(shown);
    final shadows = d.glow > 0
        ? [Shadow(color: d.glowColor, blurRadius: d.glow), Shadow(color: d.glowColor, blurRadius: d.glow * 2.2)]
        : const <Shadow>[];

    // Script fonts draw outside their layout box; padding keeps those parts
    // inside the gradient mask and the FittedBox.
    final pad = EdgeInsets.symmetric(horizontal: d.size * 0.35, vertical: d.size * 0.3);
    Widget rich(TextStyle s, {bool glow = false}) => Padding(
          padding: pad,
          child: RichText(
            textAlign: align,
            text: TextSpan(children: [
              TextSpan(text: visible, style: s.copyWith(shadows: glow ? shadows : null)),
              TextSpan(text: hidden, style: s.copyWith(color: Colors.transparent, foreground: null, shadows: const [])),
            ]),
          ),
        );

    Widget fill = rich(styled.copyWith(color: gradient ? Colors.white : d.colors.first), glow: !gradient);
    if (gradient) {
      fill = ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (b) => LinearGradient(colors: d.colors).createShader(b),
        child: fill,
      );
      if (d.glow > 0) {
        fill = Stack(children: [rich(styled.copyWith(color: Colors.transparent), glow: true), fill]);
      }
    }
    Widget out = fill;
    if (d.strokeWidth > 0) {
      out = Stack(children: [
        Padding(
          padding: pad,
          child: RichText(
          textAlign: align,
          text: TextSpan(children: [
            TextSpan(
                text: visible,
                style: styled.copyWith(
                    foreground: Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = d.strokeWidth * 2
                      ..strokeJoin = StrokeJoin.round
                      ..color = d.strokeColor)),
            TextSpan(text: hidden, style: styled.copyWith(color: Colors.transparent)),
          ]),
        )),
        fill,
      ]);
    }
    return d.fitBox ? FittedBox(fit: BoxFit.contain, child: out) : Center(child: out);
  }
}

// ---------------------------------------------------------------------------
// Background base + procedural effects
// ---------------------------------------------------------------------------

class BgBasePainter extends CustomPainter {
  BgBasePainter(this.bg, this.rt, this.clockT) : super(repaint: rt.frame);
  final BackgroundConfig bg;
  final SceneRuntime rt;
  final double Function() clockT;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final t = rt.realTime * bg.animSpeed;
    var colors = bg.colors.isEmpty ? [Colors.black] : bg.colors;
    var angle = bg.angle;
    switch (bg.animate) {
      case 'rotate':
        angle += t * 40;
      case 'hue':
        colors = [for (final c in colors) HSLColor.fromColor(c).withHue((HSLColor.fromColor(c).hue + t * 40) % 360).toColor()];
      case 'pulse':
        final k = 0.5 + 0.5 * math.sin(t * 2);
        colors = [for (final c in colors) Color.lerp(c, Colors.white, 0.12 * k)!];
      case 'flow':
        angle += math.sin(t * 0.8) * 35;
    }
    if (bg.gradient == 'solid' || colors.length < 2) {
      canvas.drawRect(r, Paint()..color = colors.first);
      return;
    }
    Shader shader;
    if (bg.gradient == 'radial') {
      final c = bg.animate == 'flow'
          ? r.center + Offset(math.sin(t) * size.width * 0.15, math.cos(t * 0.7) * size.height * 0.15)
          : r.center;
      shader = ui.Gradient.radial(c, size.longestSide * 0.75, colors, evenStops(colors.length));
    } else {
      shader = fillShader(colors, bg.gradient, angle, r)!;
    }
    canvas.drawRect(r, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant BgBasePainter old) => true;
}

class FluidPainter extends CustomPainter {
  FluidPainter(this.e, this.rt) : super(repaint: rt.frame);
  final BackgroundEffect e;
  final SceneRuntime rt;

  @override
  void paint(Canvas canvas, Size size) {
    final t = rt.realTime * e.speed;
    final colors = e.colors.isEmpty ? [Colors.purple] : e.colors;
    final n = math.max(5, colors.length * 2);
    final big = size.longestSide;
    for (var i = 0; i < n; i++) {
      final c = colors[i % colors.length];
      final o = Offset(
        size.width * (0.5 + 0.42 * math.sin(t * 0.31 + i * 1.7) * math.cos(t * 0.13 + i)),
        size.height * (0.5 + 0.42 * math.cos(t * 0.23 + i * 2.3)),
      );
      final rad = big * (0.28 + 0.1 * math.sin(t * 0.5 + i));
      canvas.drawCircle(
          o,
          rad,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = ui.Gradient.radial(
                o, rad, [c.withValues(alpha: 0.5 * e.intensity.clamp(0.0, 1.0)), c.withValues(alpha: 0)]));
    }
  }

  @override
  bool shouldRepaint(covariant FluidPainter old) => true;
}

class AuroraPainter extends CustomPainter {
  AuroraPainter(this.e, this.rt) : super(repaint: rt.frame);
  final BackgroundEffect e;
  final SceneRuntime rt;

  @override
  void paint(Canvas canvas, Size size) {
    final t = rt.realTime * e.speed;
    final colors = e.colors.isEmpty ? [Colors.green] : e.colors;
    for (var k = 0; k < 3; k++) {
      final c = colors[k % colors.length];
      final baseY = size.height * (0.22 + k * 0.12);
      // A wavy curtain: soft-edged (blurred) band following a moving wave.
      final w = size.width;
      final path = Path();
      final top = <Offset>[], bottom = <Offset>[];
      for (var x = -0.1 * w; x <= 1.1 * w; x += w / 40) {
        final y = baseY +
            math.sin(x / w * 5 + t * 0.7 + k * 1.3) * size.height * 0.06 +
            math.sin(x / w * 11 - t * 0.4 + k) * size.height * 0.02;
        final thick = size.height * (0.08 + 0.1 * (0.5 + 0.5 * math.sin(x / w * 3 + t * 0.3 + k)));
        top.add(Offset(x, y - thick));
        bottom.add(Offset(x, y + size.height * 0.18));
      }
      path.addPolygon([...top, ...bottom.reversed], true);
      canvas.drawPath(
          path,
          Paint()
            ..blendMode = BlendMode.plus
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.height * 0.035)
            ..shader = ui.Gradient.linear(Offset(0, baseY - size.height * 0.2), Offset(0, baseY + size.height * 0.35), [
              c.withValues(alpha: 0),
              c.withValues(alpha: 0.4 * e.intensity.clamp(0.0, 1.0)),
              c.withValues(alpha: 0),
            ], const [0, 0.45, 1]));
    }
  }

  @override
  bool shouldRepaint(covariant AuroraPainter old) => true;
}
