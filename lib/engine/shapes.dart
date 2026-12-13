// Vector shape library + SVG parser.
//
// Every shape is a list of [ShapePart]s with a colour role so the same
// geometry can be painted as a styled layer, or rasterised and sampled into
// particle morph targets.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

class ShapeKind {
  final String id;
  final String label;
  const ShapeKind(this.id, this.label);
}

const shapeKinds = <ShapeKind>[
  ShapeKind('rect', 'Rectangle'),
  ShapeKind('circle', 'Circle'),
  ShapeKind('triangle', 'Triangle'),
  ShapeKind('polygon', 'Polygon'),
  ShapeKind('star', 'Star'),
  ShapeKind('heart', 'Heart'),
  ShapeKind('ring', 'Ring'),
  ShapeKind('flower', 'Flower'),
  ShapeKind('rose', 'Rose'),
  ShapeKind('butterfly', 'Butterfly'),
  ShapeKind('cake', 'Birthday cake'),
  ShapeKind('crown', 'Crown'),
  ShapeKind('balloon', 'Balloon'),
  ShapeKind('moon', 'Moon'),
  ShapeKind('sparkle', 'Sparkle'),
  ShapeKind('cloud', 'Cloud'),
  ShapeKind('gift', 'Gift'),
  ShapeKind('petal', 'Petal'),
  ShapeKind('leaf', 'Leaf'),
  ShapeKind('music', 'Music note'),
  ShapeKind('svg', 'Custom SVG'),
];

/// fill = primary fill colours, accent = secondary colour, detail = line art.
class ShapePart {
  final Path path;
  final String role;
  final bool stroke;

  /// Stroke width relative to the shape's smaller side.
  final double strokeW;
  final Color defaultColor;
  const ShapePart(this.path, this.role, this.defaultColor, {this.stroke = false, this.strokeW = 0.02});
}

Float64List _fitMatrix(Rect r) => Float64List.fromList([
      r.width, 0, 0, 0, //
      0, r.height, 0, 0,
      0, 0, 1, 0,
      r.left, r.top, 0, 1,
    ]);

/// Builds the parts for [kind] inside [r].
List<ShapePart> buildShape(String kind, Rect r,
    {int sides = 5, double inner = 0.45, double radius = 0, String svg = ''}) {
  switch (kind) {
    case 'rect':
      return [
        ShapePart(Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(radius))), 'fill',
            const Color(0xFFFF4F8B))
      ];
    case 'circle':
      return [ShapePart(Path()..addOval(r), 'fill', const Color(0xFFFF4F8B))];
    case 'svg':
      final p = parseSvg(svg);
      if (p == null) {
        return [ShapePart(Path()..addRect(r.deflate(r.shortestSide * 0.3)), 'fill', const Color(0x55FFFFFF))];
      }
      return [ShapePart(fitPathContain(p, r), 'fill', const Color(0xFFFF4F8B))];
  }
  final unit = _unitShape(kind, sides, inner);
  final m = _fitMatrix(r);
  return [
    for (final u in unit) ShapePart(u.path.transform(m), u.role, u.defaultColor, stroke: u.stroke, strokeW: u.strokeW)
  ];
}

final Map<String, List<ShapePart>> _unitCache = {};

List<ShapePart> _unitShape(String kind, int sides, double inner) {
  final key = '$kind|$sides|${inner.toStringAsFixed(3)}';
  return _unitCache.putIfAbsent(key, () => _buildUnit(kind, sides, inner));
}

List<Offset> _polyPoints(int n, double r, {double start = -math.pi / 2, Offset c = const Offset(0.5, 0.5)}) => [
      for (var i = 0; i < n; i++)
        c + Offset(math.cos(start + i * 2 * math.pi / n), math.sin(start + i * 2 * math.pi / n)) * r
    ];

Path _poly(List<Offset> pts) => Path()..addPolygon(pts, true);

Path heartUnitPath() {
  final p = Path();
  for (var i = 0; i <= 120; i++) {
    final t = i / 120 * 2 * math.pi;
    final x = 16 * math.pow(math.sin(t), 3);
    final y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t));
    final u = (x + 16) / 32;
    final v = (y + 12) / 32 + (1 - 29 / 32) / 2;
    if (i == 0) {
      p.moveTo(u, v);
    } else {
      p.lineTo(u, v);
    }
  }
  return p..close();
}

Path _ellipseRotated(Offset c, double rx, double ry, double ang) {
  final pts = <Offset>[];
  for (var i = 0; i < 28; i++) {
    final t = i / 28 * 2 * math.pi;
    final x = rx * math.cos(t), y = ry * math.sin(t);
    pts.add(c + Offset(x * math.cos(ang) - y * math.sin(ang), x * math.sin(ang) + y * math.cos(ang)));
  }
  return _poly(pts);
}

Path _leafShape(Offset base, Offset tip, double width) {
  final mid = Offset.lerp(base, tip, 0.5)!;
  final d = tip - base;
  final n = Offset(-d.dy, d.dx) / d.distance * width;
  return Path()
    ..moveTo(base.dx, base.dy)
    ..quadraticBezierTo(mid.dx + n.dx, mid.dy + n.dy, tip.dx, tip.dy)
    ..quadraticBezierTo(mid.dx - n.dx, mid.dy - n.dy, base.dx, base.dy)
    ..close();
}

List<ShapePart> _buildUnit(String kind, int sides, double inner) {
  const pink = Color(0xFFFF4F8B);
  switch (kind) {
    case 'triangle':
      return [ShapePart(_poly([const Offset(0.5, 0.04), const Offset(0.97, 0.94), const Offset(0.03, 0.94)]), 'fill', pink)];
    case 'polygon':
      return [ShapePart(_poly(_polyPoints(math.max(3, sides), 0.5)), 'fill', pink)];
    case 'star':
      final n = math.max(3, sides);
      final pts = <Offset>[];
      for (var i = 0; i < n * 2; i++) {
        final r = i.isEven ? 0.5 : 0.5 * inner.clamp(0.05, 1.0);
        final a = -math.pi / 2 + i * math.pi / n;
        pts.add(Offset(0.5 + r * math.cos(a), 0.5 + r * math.sin(a)));
      }
      return [ShapePart(_poly(pts), 'fill', const Color(0xFFFFD36F))];
    case 'heart':
      return [ShapePart(heartUnitPath(), 'fill', const Color(0xFFFF2E63))];
    case 'ring':
      final p = Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(const Rect.fromLTWH(0, 0, 1, 1))
        ..addOval(Rect.fromCircle(center: const Offset(0.5, 0.5), radius: 0.5 * inner.clamp(0.05, 0.95)));
      return [ShapePart(p, 'fill', const Color(0xFFFFD36F))];
    case 'flower':
      final n = math.max(3, sides);
      final petals = Path();
      for (var i = 0; i < n; i++) {
        final a = -math.pi / 2 + i * 2 * math.pi / n;
        final c = Offset(0.5 + 0.24 * math.cos(a), 0.5 + 0.24 * math.sin(a));
        petals.addPath(_ellipseRotated(c, 0.25, 0.13 + 0.25 / n, a), Offset.zero);
      }
      return [
        ShapePart(petals, 'fill', const Color(0xFFFF8FC0)),
        ShapePart(Path()..addOval(Rect.fromCircle(center: const Offset(0.5, 0.5), radius: 0.12)), 'accent',
            const Color(0xFFFFC93C)),
      ];
    case 'rose':
      final head = Path()
        ..moveTo(0.27, 0.27)
        ..cubicTo(0.24, 0.45, 0.36, 0.58, 0.5, 0.58)
        ..cubicTo(0.64, 0.58, 0.76, 0.45, 0.73, 0.27)
        ..quadraticBezierTo(0.68, 0.12, 0.6, 0.17)
        ..quadraticBezierTo(0.55, 0.06, 0.47, 0.13)
        ..quadraticBezierTo(0.37, 0.07, 0.35, 0.18)
        ..quadraticBezierTo(0.27, 0.16, 0.27, 0.27)
        ..close();
      final detail = Path();
      // Inner spiral of petals.
      for (var i = 0; i <= 90; i++) {
        final t = i / 90;
        final a = t * math.pi * 5;
        final r = 0.015 + t * 0.15;
        final pt = Offset(0.5 + r * 1.15 * math.cos(a), 0.3 + r * 0.75 * math.sin(a));
        i == 0 ? detail.moveTo(pt.dx, pt.dy) : detail.lineTo(pt.dx, pt.dy);
      }
      detail
        ..moveTo(0.3, 0.33)
        ..quadraticBezierTo(0.38, 0.52, 0.5, 0.53)
        ..moveTo(0.7, 0.33)
        ..quadraticBezierTo(0.62, 0.52, 0.5, 0.53);
      final stem = Path()
        ..moveTo(0.488, 0.56)
        ..quadraticBezierTo(0.465, 0.77, 0.494, 0.98)
        ..lineTo(0.51, 0.98)
        ..quadraticBezierTo(0.483, 0.77, 0.513, 0.56)
        ..close()
        ..addPath(_leafShape(const Offset(0.485, 0.74), const Offset(0.26, 0.62), 0.07), Offset.zero)
        ..addPath(_leafShape(const Offset(0.495, 0.84), const Offset(0.73, 0.73), 0.07), Offset.zero);
      return [
        ShapePart(stem, 'accent', const Color(0xFF2E9B4F)),
        ShapePart(head, 'fill', const Color(0xFFE0234E)),
        ShapePart(detail, 'detail', const Color(0xFFFFA3BC), stroke: true, strokeW: 0.018),
      ];
    case 'butterfly':
      final rightUp = Path()
        ..moveTo(0.5, 0.45)
        ..cubicTo(0.6, 0.08, 0.97, 0.02, 0.94, 0.3)
        ..cubicTo(0.92, 0.46, 0.7, 0.5, 0.5, 0.5)
        ..close();
      final rightDown = Path()
        ..moveTo(0.5, 0.5)
        ..cubicTo(0.76, 0.52, 0.88, 0.82, 0.72, 0.88)
        ..cubicTo(0.6, 0.92, 0.52, 0.72, 0.5, 0.56)
        ..close();
      final mirror = Float64List.fromList([-1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1, 0, 0, 1]);
      final wings = Path()
        ..addPath(rightUp, Offset.zero)
        ..addPath(rightDown, Offset.zero)
        ..addPath(rightUp.transform(mirror), Offset.zero)
        ..addPath(rightDown.transform(mirror), Offset.zero);
      final body = Path()..addOval(const Rect.fromLTWH(0.478, 0.24, 0.044, 0.56));
      final antenna = Path()
        ..moveTo(0.49, 0.26)
        ..quadraticBezierTo(0.45, 0.12, 0.38, 0.09)
        ..moveTo(0.51, 0.26)
        ..quadraticBezierTo(0.55, 0.12, 0.62, 0.09);
      final spots = Path()
        ..addOval(Rect.fromCircle(center: const Offset(0.78, 0.27), radius: 0.05))
        ..addOval(Rect.fromCircle(center: const Offset(0.22, 0.27), radius: 0.05))
        ..addOval(Rect.fromCircle(center: const Offset(0.68, 0.74), radius: 0.035))
        ..addOval(Rect.fromCircle(center: const Offset(0.32, 0.74), radius: 0.035));
      return [
        ShapePart(wings, 'fill', const Color(0xFF7B5CFF)),
        ShapePart(spots, 'accent', const Color(0xFFFFD36F)),
        ShapePart(body, 'detail', const Color(0xFF2A1A40)),
        ShapePart(antenna, 'detail', const Color(0xFF2A1A40), stroke: true, strokeW: 0.012),
      ];
    case 'cake':
      final cake = Path()
        ..addRRect(RRect.fromLTRBR(0.12, 0.6, 0.88, 0.9, const Radius.circular(0.03)))
        ..addRRect(RRect.fromLTRBR(0.24, 0.4, 0.76, 0.61, const Radius.circular(0.03)));
      final frosting = Path();
      void drip(double l, double r, double y) {
        frosting.moveTo(l, y - 0.02);
        frosting.lineTo(r, y - 0.02);
        frosting.lineTo(r, y + 0.03);
        final n = 6;
        for (var i = n; i >= 0; i--) {
          final x = l + (r - l) * i / n;
          frosting.quadraticBezierTo(x + (r - l) / n / 2, y + (i.isEven ? 0.08 : 0.03), x, y + 0.03);
        }
        frosting.close();
      }

      drip(0.12, 0.88, 0.62);
      drip(0.24, 0.76, 0.42);
      frosting.addRRect(RRect.fromLTRBR(0.05, 0.89, 0.95, 0.93, const Radius.circular(0.02)));
      final candles = Path();
      final flames = Path();
      for (final x in [0.36, 0.5, 0.64]) {
        candles.addRect(Rect.fromLTWH(x - 0.015, 0.25, 0.03, 0.15));
        flames.addPath(_leafShape(Offset(x, 0.245), Offset(x, 0.15), 0.035), Offset.zero);
      }
      return [
        ShapePart(cake, 'fill', const Color(0xFFF58AB0)),
        ShapePart(frosting, 'accent', const Color(0xFFFFF4E6)),
        ShapePart(candles, 'accent', const Color(0xFF7FD3FF)),
        ShapePart(flames, 'detail', const Color(0xFFFFB13B)),
      ];
    case 'crown':
      final p = Path()
        ..moveTo(0.08, 0.78)
        ..lineTo(0.04, 0.28)
        ..lineTo(0.3, 0.52)
        ..lineTo(0.5, 0.14)
        ..lineTo(0.7, 0.52)
        ..lineTo(0.96, 0.28)
        ..lineTo(0.92, 0.78)
        ..close()
        ..addRRect(RRect.fromLTRBR(0.08, 0.8, 0.92, 0.9, const Radius.circular(0.02)));
      final gems = Path()
        ..addOval(Rect.fromCircle(center: const Offset(0.5, 0.64), radius: 0.05))
        ..addOval(Rect.fromCircle(center: const Offset(0.27, 0.68), radius: 0.035))
        ..addOval(Rect.fromCircle(center: const Offset(0.73, 0.68), radius: 0.035));
      return [ShapePart(p, 'fill', const Color(0xFFFFC93C)), ShapePart(gems, 'accent', const Color(0xFFE0234E))];
    case 'balloon':
      final b = Path()..addOval(const Rect.fromLTWH(0.2, 0.02, 0.6, 0.72));
      final knot = _poly([const Offset(0.5, 0.73), const Offset(0.45, 0.79), const Offset(0.55, 0.79)]);
      final string = Path()
        ..moveTo(0.5, 0.79)
        ..cubicTo(0.42, 0.86, 0.58, 0.92, 0.5, 0.99);
      final shine = _ellipseRotated(const Offset(0.36, 0.22), 0.06, 0.1, 0.5);
      return [
        ShapePart(b, 'fill', const Color(0xFFFF4F8B)),
        ShapePart(knot, 'fill', const Color(0xFFFF4F8B)),
        ShapePart(shine, 'accent', const Color(0x66FFFFFF)),
        ShapePart(string, 'detail', const Color(0xFFDDDDDD), stroke: true, strokeW: 0.01),
      ];
    case 'moon':
      final p = Path.combine(
        PathOperation.difference,
        Path()..addOval(const Rect.fromLTWH(0.05, 0.05, 0.9, 0.9)),
        Path()..addOval(Rect.fromLTWH(0.05 + 0.9 * inner.clamp(0.1, 0.9), -0.05, 0.9, 0.9)),
      );
      return [ShapePart(p, 'fill', const Color(0xFFFFE9A8))];
    case 'sparkle':
      final p = Path()
        ..moveTo(0.5, 0)
        ..quadraticBezierTo(0.56, 0.44, 1, 0.5)
        ..quadraticBezierTo(0.56, 0.56, 0.5, 1)
        ..quadraticBezierTo(0.44, 0.56, 0, 0.5)
        ..quadraticBezierTo(0.44, 0.44, 0.5, 0)
        ..close();
      return [ShapePart(p, 'fill', const Color(0xFFFFF3B0))];
    case 'cloud':
      final p = Path()
        ..addOval(const Rect.fromLTWH(0.05, 0.42, 0.36, 0.36))
        ..addOval(const Rect.fromLTWH(0.24, 0.22, 0.44, 0.44))
        ..addOval(const Rect.fromLTWH(0.52, 0.34, 0.4, 0.4))
        ..addRRect(RRect.fromLTRBR(0.2, 0.5, 0.78, 0.78, const Radius.circular(0.14)));
      return [ShapePart(p, 'fill', const Color(0xFFF2F6FF))];
    case 'gift':
      final box = Path()
        ..addRect(const Rect.fromLTWH(0.12, 0.45, 0.76, 0.5))
        ..addRect(const Rect.fromLTWH(0.06, 0.32, 0.88, 0.15));
      final ribbon = Path()
        ..addRect(const Rect.fromLTWH(0.45, 0.32, 0.1, 0.63))
        ..addPath(_ellipseRotated(const Offset(0.38, 0.24), 0.12, 0.06, 0.5), Offset.zero)
        ..addPath(_ellipseRotated(const Offset(0.62, 0.24), 0.12, 0.06, -0.5), Offset.zero);
      return [ShapePart(box, 'fill', const Color(0xFF7B5CFF)), ShapePart(ribbon, 'accent', const Color(0xFFFFC93C))];
    case 'petal':
      final p = Path()
        ..moveTo(0.5, 0.97)
        ..cubicTo(0.05, 0.7, 0.12, 0.12, 0.5, 0.03)
        ..cubicTo(0.88, 0.12, 0.95, 0.7, 0.5, 0.97)
        ..close();
      return [ShapePart(p, 'fill', const Color(0xFFFF8FC0))];
    case 'leaf':
      final p = _leafShape(const Offset(0.5, 0.97), const Offset(0.5, 0.03), 0.42);
      final rib = Path()
        ..moveTo(0.5, 0.95)
        ..lineTo(0.5, 0.1);
      return [
        ShapePart(p, 'fill', const Color(0xFF3FAE5A)),
        ShapePart(rib, 'detail', const Color(0xFF1F6B35), stroke: true, strokeW: 0.015),
      ];
    case 'music':
      final p = Path()
        ..addPath(_ellipseRotated(const Offset(0.32, 0.8), 0.17, 0.12, -0.4), Offset.zero)
        ..addRect(const Rect.fromLTWH(0.44, 0.1, 0.06, 0.7))
        ..moveTo(0.5, 0.1)
        ..cubicTo(0.6, 0.22, 0.85, 0.25, 0.8, 0.5)
        ..cubicTo(0.75, 0.35, 0.6, 0.32, 0.5, 0.3)
        ..close();
      return [ShapePart(p, 'fill', const Color(0xFF3FD0FF))];
  }
  return [ShapePart(Path()..addRect(const Rect.fromLTWH(0, 0, 1, 1)), 'fill', pink)];
}

/// Scales [p] to fit inside [r], preserving aspect ratio.
Path fitPathContain(Path p, Rect r) {
  final b = p.getBounds();
  if (b.width <= 0 || b.height <= 0) return p;
  final s = math.min(r.width / b.width, r.height / b.height);
  final tx = r.left + (r.width - b.width * s) / 2 - b.left * s;
  final ty = r.top + (r.height - b.height * s) / 2 - b.top * s;
  return p.transform(Float64List.fromList([s, 0, 0, 0, 0, s, 0, 0, 0, 0, 1, 0, tx, ty, 0, 1]));
}

// ---------------------------------------------------------------------------
// SVG parsing: path data + basic primitives from full markup.
// ---------------------------------------------------------------------------

final Map<String, Path?> _svgCache = {};

Path? parseSvg(String src) {
  final s = src.trim();
  if (s.isEmpty) return null;
  if (_svgCache.containsKey(s)) return _svgCache[s];
  Path? result;
  try {
    final p = Path();
    if (s.contains('<')) {
      for (final m in RegExp(r'''\sd\s*=\s*["']([^"']+)["']''').allMatches(s)) {
        addSvgPathData(p, m.group(1)!);
      }
      for (final m in RegExp(r'<(circle|ellipse|rect|polygon|polyline|line)\b[^>]*>').allMatches(s)) {
        final tag = m.group(0)!;
        double a(String n, [double d = 0]) {
          final mm = RegExp('\\s$n\\s*=\\s*["\']\\s*([-0-9.eE]+)').firstMatch(tag);
          return mm == null ? d : (double.tryParse(mm.group(1)!) ?? d);
        }

        switch (m.group(1)) {
          case 'circle':
            p.addOval(Rect.fromCircle(center: Offset(a('cx'), a('cy')), radius: a('r')));
          case 'ellipse':
            p.addOval(Rect.fromCenter(center: Offset(a('cx'), a('cy')), width: a('rx') * 2, height: a('ry') * 2));
          case 'rect':
            final rx = a('rx', a('ry'));
            p.addRRect(RRect.fromRectAndRadius(
                Rect.fromLTWH(a('x'), a('y'), a('width'), a('height')), Radius.circular(rx)));
          case 'polygon':
          case 'polyline':
            final pm = RegExp(r'''points\s*=\s*["']([^"']+)["']''').firstMatch(tag);
            if (pm != null) {
              final nums = RegExp(r'-?\d*\.?\d+(?:[eE][-+]?\d+)?')
                  .allMatches(pm.group(1)!)
                  .map((e) => double.parse(e.group(0)!))
                  .toList();
              final pts = <Offset>[
                for (var i = 0; i + 1 < nums.length; i += 2) Offset(nums[i], nums[i + 1])
              ];
              if (pts.length > 1) p.addPolygon(pts, m.group(1) == 'polygon');
            }
          case 'line':
            p.moveTo(a('x1'), a('y1'));
            p.lineTo(a('x2'), a('y2'));
        }
      }
    } else {
      addSvgPathData(p, s);
    }
    final b = p.getBounds();
    result = (b.width <= 0 && b.height <= 0) ? null : p;
  } catch (_) {
    result = null;
  }
  _svgCache[s] = result;
  return result;
}

class _Scan {
  final String s;
  int i = 0;
  _Scan(this.s);
  bool get done => i >= s.length;

  void skipSep() {
    while (i < s.length) {
      final c = s.codeUnitAt(i);
      if (c == 32 || c == 9 || c == 10 || c == 13 || c == 44) {
        i++;
      } else {
        break;
      }
    }
  }

  bool get atNumber {
    skipSep();
    if (done) return false;
    final c = s[i];
    return '0123456789.-+'.contains(c);
  }

  double? number() {
    skipSep();
    final start = i;
    if (i < s.length && (s[i] == '-' || s[i] == '+')) i++;
    var digits = false, dot = false;
    while (i < s.length) {
      final c = s[i];
      if (c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57) {
        digits = true;
        i++;
      } else if (c == '.' && !dot) {
        dot = true;
        i++;
      } else {
        break;
      }
    }
    if (!digits) {
      i = start;
      return null;
    }
    if (i < s.length && (s[i] == 'e' || s[i] == 'E')) {
      final save = i;
      i++;
      if (i < s.length && (s[i] == '-' || s[i] == '+')) i++;
      var exp = false;
      while (i < s.length && s.codeUnitAt(i) >= 48 && s.codeUnitAt(i) <= 57) {
        i++;
        exp = true;
      }
      if (!exp) i = save;
    }
    return double.tryParse(s.substring(start, i));
  }

  bool? flag() {
    skipSep();
    if (done) return null;
    final c = s[i];
    if (c == '0' || c == '1') {
      i++;
      return c == '1';
    }
    return null;
  }
}

void addSvgPathData(Path p, String d) {
  final sc = _Scan(d);
  var cmd = '';
  double cx = 0, cy = 0, sx = 0, sy = 0;
  double lcx = 0, lcy = 0; // last cubic control
  double lqx = 0, lqy = 0; // last quad control
  var prev = '';
  const cmds = 'MmLlHhVvCcSsQqTtAaZz';
  var guard = 0;
  while (!sc.done && guard++ < 200000) {
    sc.skipSep();
    if (sc.done) break;
    final ch = sc.s[sc.i];
    if (cmds.contains(ch)) {
      cmd = ch;
      sc.i++;
    } else if (!sc.atNumber || cmd.isEmpty) {
      sc.i++;
      continue;
    }
    final rel = cmd == cmd.toLowerCase();
    final up = cmd.toUpperCase();
    if (up == 'Z') {
      p.close();
      cx = sx;
      cy = sy;
      prev = 'Z';
      continue;
    }
    var first = true;
    do {
      switch (up) {
        case 'M':
          final x = sc.number(), y = sc.number();
          if (x == null || y == null) break;
          final nx = rel ? cx + x : x, ny = rel ? cy + y : y;
          if (first) {
            p.moveTo(nx, ny);
            sx = nx;
            sy = ny;
          } else {
            p.lineTo(nx, ny);
          }
          cx = nx;
          cy = ny;
        case 'L':
          final x = sc.number(), y = sc.number();
          if (x == null || y == null) break;
          cx = rel ? cx + x : x;
          cy = rel ? cy + y : y;
          p.lineTo(cx, cy);
        case 'H':
          final x = sc.number();
          if (x == null) break;
          cx = rel ? cx + x : x;
          p.lineTo(cx, cy);
        case 'V':
          final y = sc.number();
          if (y == null) break;
          cy = rel ? cy + y : y;
          p.lineTo(cx, cy);
        case 'C':
          final v = [for (var k = 0; k < 6; k++) sc.number()];
          if (v.contains(null)) break;
          final o = rel ? Offset(cx, cy) : Offset.zero;
          final x1 = v[0]! + o.dx, y1 = v[1]! + o.dy, x2 = v[2]! + o.dx, y2 = v[3]! + o.dy;
          cx = v[4]! + o.dx;
          cy = v[5]! + o.dy;
          p.cubicTo(x1, y1, x2, y2, cx, cy);
          lcx = x2;
          lcy = y2;
        case 'S':
          final v = [for (var k = 0; k < 4; k++) sc.number()];
          if (v.contains(null)) break;
          final o = rel ? Offset(cx, cy) : Offset.zero;
          final smooth = prev == 'C' || prev == 'S';
          final x1 = smooth ? 2 * cx - lcx : cx, y1 = smooth ? 2 * cy - lcy : cy;
          final x2 = v[0]! + o.dx, y2 = v[1]! + o.dy;
          cx = v[2]! + o.dx;
          cy = v[3]! + o.dy;
          p.cubicTo(x1, y1, x2, y2, cx, cy);
          lcx = x2;
          lcy = y2;
        case 'Q':
          final v = [for (var k = 0; k < 4; k++) sc.number()];
          if (v.contains(null)) break;
          final o = rel ? Offset(cx, cy) : Offset.zero;
          lqx = v[0]! + o.dx;
          lqy = v[1]! + o.dy;
          cx = v[2]! + o.dx;
          cy = v[3]! + o.dy;
          p.quadraticBezierTo(lqx, lqy, cx, cy);
        case 'T':
          final x = sc.number(), y = sc.number();
          if (x == null || y == null) break;
          final smooth = prev == 'Q' || prev == 'T';
          lqx = smooth ? 2 * cx - lqx : cx;
          lqy = smooth ? 2 * cy - lqy : cy;
          cx = rel ? cx + x : x;
          cy = rel ? cy + y : y;
          p.quadraticBezierTo(lqx, lqy, cx, cy);
        case 'A':
          final rx = sc.number(), ry = sc.number(), rot = sc.number();
          final large = sc.flag(), sweep = sc.flag();
          final x = sc.number(), y = sc.number();
          if (rx == null || ry == null || rot == null || large == null || sweep == null || x == null || y == null) {
            break;
          }
          cx = rel ? cx + x : x;
          cy = rel ? cy + y : y;
          p.arcToPoint(Offset(cx, cy),
              radius: Radius.elliptical(rx.abs(), ry.abs()), rotation: rot, largeArc: large, clockwise: sweep);
      }
      prev = up;
      first = false;
    } while (sc.atNumber);
  }
}
