import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'greeting.dart';
import 'typesetter.dart';

/// From pressing the seal until the camera is inside the burning heart. The
/// song is cut to this, so change both or neither.
const revealTime = Duration(milliseconds: 10450);

typedef _V = (double, double, double);

double _ease(double t, double from, double to, [Curve curve = Curves.easeInOutCubic]) =>
    curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0));

double _mix(double a, double b, double k) => a + (b - a) * k;

/// Where the book is and how it is seen: turned by three angles about a pivot,
/// which is then put at a place on the screen.
class _Pose {
  const _Pose(this.yaw, this.pitch, this.roll, this.unit, this.pivot, this.at);
  final double yaw, pitch, roll;

  /// Pixels per page width.
  final double unit;
  final _V pivot;
  final Offset at;

  _Pose to(_Pose b, double k) => _Pose(
      _mix(yaw, b.yaw, k), _mix(pitch, b.pitch, k), _mix(roll, b.roll, k), unit * pow(b.unit / unit, k),
      (_mix(pivot.$1, b.pivot.$1, k), _mix(pivot.$2, b.pivot.$2, k), _mix(pivot.$3, b.pivot.$3, k)), Offset.lerp(at, b.at, k)!);
}

/// A book printed all over with words. It rises out of the envelope, opens and
/// comes closer, and a small heart burns above its pages.
///
/// Its own space has the spine along y at the origin, pages one unit wide
/// towards +x, and +z out of the front cover. All times are in seconds since
/// the seal was pressed.
class Book {
  Book(Typesetter type, void Function(Canvas canvas, List<Slot> words, Color color) print, LovePalette palette) {
    const cover = Rect.fromLTWH(0, 0, _texW, _texH);
    final leather = Color.lerp(palette.dark, palette.mid, .4)!;
    final ink = Color.lerp(palette.word, palette.mid, .22)!;
    const gold = Color(0xFFFFCB52);
    final words = type.fill(cover, 30, (x, y) => true);
    final fine = type.fill(cover, 17, (x, y) => true);

    ui.Image draw(double w, double h, void Function(Canvas) paint) {
      final rec = ui.PictureRecorder();
      paint(Canvas(rec, Rect.fromLTWH(0, 0, w, h)));
      final pic = rec.endRecording();
      final image = pic.toImageSync(w.toInt(), h.toInt());
      pic.dispose();
      return image;
    }

    /// Prints golden words wherever [shape] draws.
    void gild(Canvas canvas, void Function(Canvas) shape) {
      canvas.saveLayer(cover, Paint());
      canvas.drawRect(cover, Paint()..color = gold.withValues(alpha: .3));
      print(canvas, fine, gold);
      print(canvas, fine, gold);
      canvas.saveLayer(cover, Paint()..blendMode = BlendMode.dstIn);
      shape(canvas);
      canvas.restore();
      canvas.restore();
    }

    void bind(Canvas canvas) {
      canvas.drawRect(cover, Paint()..color = leather);
      print(canvas, words, ink);
      print(canvas, words, ink);
    }

    _images = [
      draw(_texW, _texH, (canvas) {
        bind(canvas);
        gild(canvas, _ornament);
      }),
      draw(_texW, _texH, bind),
      draw(_texW, _texH, (canvas) {
        bind(canvas);
        gild(canvas, (canvas) {
          for (var i = 0; i < 5; i++) {
            canvas.drawRect(Rect.fromLTWH(0, _texH * (.1 + .2 * i) - 17, _texW, 34), Paint());
          }
        });
      }),
      draw(_texW, _texH, (canvas) {
        canvas.drawRect(cover, Paint()..color = Color.lerp(palette.dark, palette.pale, .09)!);
        final page = type.fill(const Rect.fromLTRB(32, 60, _texW - 32, _texH - 60), 36, (x, y) {
          final line = ((y - 60) / (36 * .66)).floor();
          return line % 11 != 10 && (line % 11 != 9 || x < 520); // paragraphs
        });
        final color = Color.lerp(palette.pale, const Color(0xFFFFF1D6), .6)!;
        print(canvas, page, color);
        print(canvas, page, color);
      }),
    ];
    _shaders = [
      for (final i in _images)
        ui.ImageShader(i, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage, filterQuality: FilterQuality.medium),
    ];
    _flakes = draw(128, 64, _drawFlakes);
  }

  static const _texW = 900.0, _texH = 1226.0;
  static const _front = 0, _plain = 1, _back = 2, _page = 3; // textures
  late final List<ui.Image> _images;
  late final List<ui.ImageShader> _shaders;
  late final ui.Image _flakes;

  void dispose() {
    for (final s in _shaders) {
      s.dispose();
    }
    for (final i in [..._images, _flakes]) {
      i.dispose();
    }
  }

  // ---- The cover's ornament, and snowflakes ----

  /// A point on the outline of a heart of radius 1, [a] going round from its notch.
  static Offset outline(double a) =>
      Offset(pow(sin(a), 3).toDouble(), -(13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)) / 16);

  static Path _heartPath(Offset c, double r) {
    final path = Path();
    for (var i = 0; i <= 80; i++) {
      final p = c + outline(2 * pi * i / 80) * r;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  static void _ornament(Canvas canvas) {
    Paint line(double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w;
    const frame = Rect.fromLTWH(0, 0, _texW, _texH);
    canvas.drawRect(frame.deflate(34), line(13));
    canvas.drawRect(frame.deflate(62), line(6));
    final c = frame.center;
    canvas.drawCircle(c, 296, line(14));
    canvas.drawCircle(c, 236, line(12));
    final zigzag = Path();
    for (var i = 0; i <= 72; i++) {
      final a = 2 * pi * i / 72, r = i.isEven ? 288.0 : 244.0;
      final p = c + Offset(cos(a), sin(a)) * r;
      i == 0 ? zigzag.moveTo(p.dx, p.dy) : zigzag.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(zigzag, line(6));
    canvas.drawPath(_heartPath(c + const Offset(0, 4), 165), line(17));
    canvas.drawPath(_heartPath(c + const Offset(0, 2), 118), line(9));
    canvas.drawPath(_heartPath(c, 78), Paint());
    for (final (sx, sy) in const [(1.0, 1.0), (-1.0, 1.0), (1.0, -1.0), (-1.0, -1.0)]) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(sx, sy);
      canvas.translate(-c.dx, -c.dy);
      final curl = Path();
      for (var i = 0; i <= 90; i++) {
        final a = i / 90 * 4.1 * pi, r = 8 + 7.6 * a;
        final p = const Offset(208, 214) + Offset(cos(a + .6), sin(a + .6)) * r;
        i == 0 ? curl.moveTo(p.dx, p.dy) : curl.lineTo(p.dx, p.dy);
        if (i > 34 && i % 5 == 0) {
          final out = const Offset(208, 214) + Offset(cos(a + .75), sin(a + .75)) * (r + 21);
          canvas.drawLine(p, out, line(7));
        }
      }
      canvas.drawPath(curl, line(10));
      canvas.drawCircle(const Offset(208, 214), 13, Paint());
      canvas.restore();
    }
  }

  static void _drawFlakes(Canvas canvas) {
    const dot = Offset(32, 32), star = Offset(96, 32);
    canvas.drawCircle(
        dot, 30, Paint()..shader = ui.Gradient.radial(dot, 30, const [Colors.white, Color(0xB0FFFFFF), Color(0x00FFFFFF)], const [0, .35, 1]));
    final line = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 6; i++) {
      Offset at(double r, [double turn = 0]) => star + Offset(cos(i * pi / 3 + turn), sin(i * pi / 3 + turn)) * r;
      canvas.drawLine(star, at(28), line);
      canvas.drawLine(at(15), at(24, .38), line);
      canvas.drawLine(at(15), at(24, -.38), line);
    }
  }

  // ---- Timeline ----

  static double get _end => revealTime.inMilliseconds / 1000;

  /// How brightly the heart burns.
  static double burn(double t) => _ease(t, 5.9, 7.3, Curves.easeOutCubic);

  /// How far the camera has flown into it.
  static double fly(double t) => _ease(t, _end - 1.75, _end, Curves.easeIn);

  /// The light one ends up in.
  static double flash(double t) => _ease(t, _end - .75, _end - .05, Curves.easeIn);

  /// While the envelope falls away.
  static double falling(double t) => _ease(t, 2.0, 3.2, Curves.easeIn);

  static double snow(double t) => _ease(t, 1.2, 4, Curves.linear);

  static _V _heartAt(double t) => (0, .02, _mix(.06, .5, burn(t)));
  static const heartRadius = .33;

  static _Pose _pose(double t, Size screen, Envelope envelope, double sink) {
    final reach = min(screen.width * .95, screen.height * .74), w = envelope.width;
    const closed = (.5, 0.0, _thick / 2);
    final inside = _Pose(0, .06, 0, w * .36, closed, Offset(0, sink + w * .31));
    final risen = _Pose(.12, .14, -.03, w * .36, closed, Offset(0, sink - w * .43));
    final shown = _Pose(.62, .36, -.1, reach * .58, closed, Offset(0, screen.height * .03));
    final open = _Pose(-.2, .95, .05, reach * .44, (0, 0, .1), Offset(0, screen.height * .06));
    final near = _Pose(.06, .74, 0, reach * .62, _heartAt(t), Offset(0, -screen.height * .01));
    var pose = inside
        .to(risen, _ease(t, .85, 2.15))
        .to(shown, _ease(t, 2.0, 3.6))
        .to(open, _ease(t, 3.55, 5.7, Curves.easeInOutSine))
        .to(near, _ease(t, 6.0, 8.9, Curves.easeInOutSine));
    final idle = _ease(t, 2.5, 4);
    return _Pose(pose.yaw + .05 * idle * sin(t * 1.3), pose.pitch + .025 * idle * sin(t * 1.7), pose.roll,
        pose.unit * exp(3.3 * fly(t)), pose.pivot, pose.at);
  }

  // ---- Geometry ----

  static const _leaves = 14, _thick = .24, _height = 1.35, _board = .034;
  static const _sheet = _thick / _leaves, _far = 4.2;

  late List<double> _m; // rotation
  late _Pose _p;
  late Offset _c;
  double _t = 0, _burning = 0;
  _V _lamp = (0, 0, 0);

  _V _turn(_V p) {
    final x = p.$1 - _p.pivot.$1, y = p.$2 - _p.pivot.$2, z = p.$3 - _p.pivot.$3;
    return (_m[0] * x + _m[1] * y + _m[2] * z, _m[3] * x + _m[4] * y + _m[5] * z, _m[6] * x + _m[7] * y + _m[8] * z);
  }

  void _set(double t, Offset c, Size screen, Envelope envelope, double sink) {
    _t = t;
    _c = c;
    _p = _pose(t, screen, envelope, sink);
    final cy = cos(_p.yaw), sy = sin(_p.yaw), cp = cos(_p.pitch), sp = sin(_p.pitch), cr = cos(_p.roll), sr = sin(_p.roll);
    // Yaw about y, then pitch about x, then roll about z.
    final a = [cy, 0.0, sy], b = [sp * sy, cp, -sp * cy], d = [-cp * sy, sp, cp * cy];
    _m = [for (var i = 0; i < 3; i++) cr * a[i] - sr * b[i], for (var i = 0; i < 3; i++) sr * a[i] + cr * b[i], ...d];
    _burning = burn(t);
    _lamp = _turn(_heartAt(t));
  }

  /// Where the burning heart is on the screen and its radius.
  (Offset, double) heart(double t, Offset c, Size screen, Envelope envelope, double sink) {
    _set(t, c, screen, envelope, sink);
    final k = _p.unit * _far / (_far - _lamp.$3);
    return (_c + _p.at + Offset(_lamp.$1, _lamp.$2) * k, heartRadius * k * _burning);
  }

  /// Draws the grid of points [at], 0..1 each way, with the part of a texture
  /// given by its corners. Only where it faces the viewer.
  void _face(Canvas canvas, _V Function(double a, double b) at, int na, int nb, int texture, Offset Function(double a, double b) uv,
      {required bool flip, double Function(double a)? shade}) {
    final n = (na + 1) * (nb + 1);
    final eye = Float64List(n * 3), xy = Float32List(n * 2), st = Float32List(n * 2);
    final cl = Int32List(n);
    var i = 0;
    for (var b = 0; b <= nb; b++) {
      for (var a = 0; a <= na; a++, i++) {
        final (x, y, z) = _turn(at(a / na, b / nb));
        final k = _p.unit * _far / (_far - z), t = uv(a / na, b / nb);
        eye[i * 3] = x;
        eye[i * 3 + 1] = y;
        eye[i * 3 + 2] = z;
        xy[i * 2] = _c.dx + _p.at.dx + x * k;
        xy[i * 2 + 1] = _c.dy + _p.at.dy + y * k;
        st[i * 2] = t.dx;
        st[i * 2 + 1] = t.dy;
      }
    }
    final idx = <int>[];
    void triangle(int p, int q, int r) {
      final area = (xy[q * 2] - xy[p * 2]) * (xy[r * 2 + 1] - xy[p * 2 + 1]) - (xy[q * 2 + 1] - xy[p * 2 + 1]) * (xy[r * 2] - xy[p * 2]);
      if (flip ? area < 0 : area > 0) idx.addAll([p, q, r]);
    }

    for (var b = 0; b < nb; b++) {
      for (var a = 0; a < na; a++) {
        final p = b * (na + 1) + a;
        triangle(p, p + 1, p + na + 2);
        triangle(p, p + na + 2, p + na + 1);
      }
    }
    if (idx.isEmpty) return;
    i = 0;
    for (var b = 0; b <= nb; b++) {
      for (var a = 0; a <= na; a++, i++) {
        // Lit from the upper left, and by the fire.
        final e = a < na ? i : i - 1, f = b < nb ? i : i - na - 1;
        final ux = eye[e * 3 + 3] - eye[e * 3], uy = eye[e * 3 + 4] - eye[e * 3 + 1], uz = eye[e * 3 + 5] - eye[e * 3 + 2];
        final g = f + na + 1;
        final vx = eye[g * 3] - eye[f * 3], vy = eye[g * 3 + 1] - eye[f * 3 + 1], vz = eye[g * 3 + 2] - eye[f * 3 + 2];
        var nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
        final l = sqrt(nx * nx + ny * ny + nz * nz) * (flip ? -1 : 1);
        if (l != 0) (nx, ny, nz) = (nx / l, ny / l, nz / l);
        final dx = _lamp.$1 - eye[i * 3], dy = _lamp.$2 - eye[i * 3 + 1], dz = _lamp.$3 - eye[i * 3 + 2];
        final d2 = dx * dx + dy * dy + dz * dz;
        final fire = _burning * (.9 + .1 * sin(_t * 11) * sin(_t * 7.3)) * (.35 + .65 * max(0, (nx * dx + ny * dy + nz * dz) / sqrt(d2 + 1e-6))) / (1 + d2 * 3);
        final day = (.52 + .6 * max(0, -.38 * nx - .55 * ny + .74 * nz)) * (1 - .35 * _burning), s = shade?.call(a / na) ?? 1;
        int c(double tint) => (255 * min(1, (day + fire * tint) * s)).round();
        cl[i] = 0xFF000000 | c(1.25) << 16 | c(.92) << 8 | c(.6);
      }
    }
    final v = ui.Vertices.raw(ui.VertexMode.triangles, xy, textureCoordinates: st, colors: cl, indices: Uint16List.fromList(idx));
    canvas.drawVertices(v, BlendMode.modulate, Paint()..shader = _shaders[texture]);
    v.dispose();
  }

  void paint(Canvas canvas, double t, Offset c, Size screen, Envelope envelope, double sink) {
    _set(t, c, screen, envelope, sink);
    final open = _ease(t, 3.6, 6.3);
    final first = _ease(t, 3.5, 5.5);
    final turned = [
      for (var i = 0; i < _leaves; i++) i < _leaves ~/ 2 ? _ease(t, 3.75 + .17 * i, 5.75 + .17 * i) : 0.0,
    ];

    /// A point of something lying [off] above the back cover and turned over by
    /// [k]. Pages bend and arch; the covers are stiff.
    _V place(double u, double v, double off, double k, {bool stiff = false, double shift = 0}) {
      final h = off - _thick * k;
      final flex = sin(pi * k), a = pi * k - (stiff ? 0 : flex * (.62 * u * u + .1 * v * u));
      final root = stiff ? 1.0 : 1 - open * exp(-9 * u);
      final arch = stiff ? 0.0 : open * (1 - 2 * k) * .12 * sin(pi * (.1 + .8 * u)) * (1 - exp(-9 * u));
      final z = h * root + arch;
      return (u * cos(a) - z * sin(a) + shift, (v - .5) * (stiff ? _height + .08 : _height), u * sin(a) + z * cos(a));
    }

    // The camera, as seen from the book: of two leaves, the one turned further
    // away from it is behind.
    final cx = _m[6] * _far + _p.pivot.$1, cz = _m[8] * _far + _p.pivot.$3;
    final view = atan2(cz, cx);
    double away(_V p) {
      var a = atan2(p.$3, p.$1);
      if (a < -pi / 2) a += 2 * pi;
      return (a - view).abs();
    }

    const wide = 1.045;
    final backShift = .3 * _thick * open, frontShift = -.3 * _thick * open;
    _V board(double u, double v, double off, double k) =>
        place(u * wide, v, off, k, stiff: true, shift: k > 0 || off > _thick / 2 ? frontShift : backShift);

    // The spine: an arc from hinge to hinge.
    final h0 = board(0, .5, -_board, 0), h1 = board(0, .5, _thick + _board, first);
    final bulge = (_mix(-.5 * _thick, 0, open), _mix(_thick / 2, -.4 * _thick, open));
    _face(canvas, (a, b) {
      final p = (1 - b) * (1 - b), q = 2 * b * (1 - b), r = b * b;
      return (p * h1.$1 + q * 1.6 * bulge.$1 + r * h0.$1, (a - .5) * (_height + .08), p * h1.$3 + q * bulge.$2 + r * h0.$3);
    }, 8, 6, _back, (a, b) => Offset(200 + 230 * b, a * _texH), flip: false);

    /// All sides of a slab between two heights.
    void slab(double low, double high, double k, bool stiff, {int? top, int? bottom, required int edge, required double row}) {
      _V at(double u, double v, double off) => stiff ? board(u, v, off, k) : place(u, v, off, k);
      double gutter(double u) => stiff ? 1 : 1 - open * .4 * exp(-9 * u);
      Offset strip(double a, double b) => Offset(60 + (_texW - 120) * a, row + b * 19);
      final bend = stiff ? 2 : 10;
      _face(canvas, (a, b) => at(a, 0, high + (low - high) * b), bend, 1, edge, strip, flip: true, shade: gutter);
      _face(canvas, (a, b) => at(a, 1, high + (low - high) * b), bend, 1, edge, strip, flip: false, shade: gutter);
      _face(canvas, (a, b) => at(1, a, high + (low - high) * b), 6, 1, edge, strip, flip: true);
      if (top != null) {
        _face(canvas, (a, b) => at(a, b, high), stiff ? 6 : 12, 7, top, (a, b) => Offset(a * _texW, b * _texH), flip: false, shade: gutter);
      }
      if (bottom != null) {
        _face(canvas, (a, b) => at(a, b, low), stiff ? 6 : 12, 7, bottom, (a, b) => Offset((1 - a) * _texW, b * _texH), flip: true, shade: gutter);
      }
    }

    final parts = <(double, void Function())>[
      (away(board(.6, .5, -_board / 2, 0)), () => slab(-_board, 0, 0, true, top: _plain, bottom: _plain, edge: _plain, row: 40)),
      (
        away(board(.6, .5, _thick + _board / 2, first)),
        () => slab(_thick, _thick + _board, first, true, top: _front, bottom: _plain, edge: _plain, row: 100)
      ),
      for (var i = 0; i < _leaves; i++)
        (
          away(place(.6, .5, (_leaves - i - .5) * _sheet, turned[i])),
          () => slab((_leaves - i - 1) * _sheet, (_leaves - i) * _sheet, turned[i], false,
              // A page can only be seen once its neighbour has parted from it.
              top: (i == 0 ? first : turned[i - 1]) - turned[i] > .002 ? _page : null,
              bottom: turned[i] - (i == _leaves - 1 ? 0 : turned[i + 1]) > .002 ? _page : null,
              edge: _page,
              row: 60 + 23.76 * (2 + i * 3 % 40))
        ),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    for (final (_, draw) in parts) {
      draw();
    }
  }

  // ---- Fire and snow ----

  /// The glow around the burning heart.
  static void paintGlow(Canvas canvas, double t, Offset c, double r) {
    final k = burn(t) * (.86 + .14 * sin(t * 9) * sin(t * 5.3)), wide = r * 3.1;
    canvas.drawCircle(
        c, wide, Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(c, wide, [
            const Color(0xFFFF7A2A).withValues(alpha: .55 * k),
            const Color(0xFFE0331A).withValues(alpha: .2 * k),
            const Color(0x00E0331A),
          ], const [0, .42, 1]));
  }

  /// The colour of fire, from its core at 0 to its last sparks at 1.
  static Color fire(double k) {
    const ramp = [Color(0xFFFFF6C8), Color(0xFFFFD257), Color(0xFFFF8A26), Color(0xFFF0401C), Color(0xFF9E1420)];
    final at = k.clamp(0.0, .9999) * (ramp.length - 1), i = at.floor();
    return Color.lerp(ramp[i], ramp[i + 1], at - i)!;
  }

  static final _rnd = Random(11);
  static final _seeds = List.generate(150, (_) => [for (var k = 0; k < 6; k++) _rnd.nextDouble()]);

  /// Snowflakes, either [front] or behind the book. While flying in they rush past.
  void paintSnow(Canvas canvas, Size size, double t, Offset focus, double amount, {required bool front}) {
    final tr = Float32List(_seeds.length * 4), rc = Float32List(_seeds.length * 4);
    final cl = Int32List(_seeds.length);
    final rush = 1 + 5 * fly(t);
    var k = 0;
    for (var i = 0; i < _seeds.length; i++) {
      final s = _seeds[i], depth = s[2];
      if (front != depth > .5) continue;
      final star = depth > .72 && i % 3 == 0, r = (star ? 4 + 5 * s[4] : 1 + 3.4 * depth * depth) * (1 + (rush - 1) * .5);
      final y = (s[1] + t * (.035 + .1 * depth)) % 1.1 - .05;
      final x = (s[0] + .02 * sin(t * (.5 + s[3]) + s[4] * 6) + t * .012 * depth) % 1.0;
      final at = focus + (Offset(x * size.width, y * size.height) - focus) * _mix(1, rush, depth);
      final turn = star ? t * (s[5] - .5) * 1.6 : 0.0, scale = r / 30;
      final co = cos(turn) * scale, si = sin(turn) * scale;
      tr[k * 4] = co;
      tr[k * 4 + 1] = si;
      tr[k * 4 + 2] = at.dx - co * 32 + si * 32;
      tr[k * 4 + 3] = at.dy - si * 32 - co * 32;
      rc[k * 4] = star ? 64 : 0;
      rc[k * 4 + 2] = star ? 128 : 64;
      rc[k * 4 + 3] = 64;
      cl[k] = Colors.white.withValues(alpha: amount * (star ? .85 : .3 + .6 * depth)).toARGB32();
      k++;
    }
    canvas.drawRawAtlas(_flakes, Float32List.sublistView(tr, 0, k * 4), Float32List.sublistView(rc, 0, k * 4),
        Int32List.sublistView(cl, 0, k), BlendMode.modulate, null, Paint()..filterQuality = FilterQuality.low);
  }
}
