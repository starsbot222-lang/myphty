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
  Book(Typesetter type, void Function(Canvas canvas, List<Slot> words, Color color) print, this.palette) {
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
        final color = Color.lerp(palette.pale, Colors.white, .3)!;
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

  final LovePalette palette;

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

  // Points are handed over in these rather than in records: the book has some
  // two thousand in every frame.
  double _x = 0, _y = 0, _z = 0;

  // What is to be drawn with one texture.
  static const _most = 6000;
  final _eye = Float64List(_most * 3), _xy = Float32List(_most * 2), _st = Float32List(_most * 2);
  final _cl = Int32List(_most), _idx = Uint16List(_most * 6);
  int _points = 0, _corners = 0, _texture = 0;

  void _flush(Canvas canvas) {
    if (_corners > 0) {
      final v = ui.Vertices.raw(ui.VertexMode.triangles, Float32List.sublistView(_xy, 0, _points * 2),
          textureCoordinates: Float32List.sublistView(_st, 0, _points * 2), colors: Int32List.sublistView(_cl, 0, _points),
          indices: Uint16List.sublistView(_idx, 0, _corners));
      canvas.drawVertices(v, BlendMode.modulate, Paint()..shader = _shaders[_texture]);
      v.dispose();
    }
    _points = _corners = 0;
  }

  /// A speck of one texture, too faint to be seen.
  void speck(Canvas canvas, int texture) {
    for (var i = 0; i < 3; i++) {
      _xy[i * 2] = _st[i * 2] = i == 1 ? 9 : 0;
      _xy[i * 2 + 1] = _st[i * 2 + 1] = i == 2 ? 9 : 0;
      _cl[i] = 0x01FFFFFF;
      _idx[i] = i;
    }
    _points = _corners = 3;
    _texture = texture;
    _flush(canvas);
  }

  void _triangle(int p, int q, int r, bool flip) {
    final xy = _xy, px = xy[p * 2], py = xy[p * 2 + 1];
    final area = (xy[q * 2] - px) * (xy[r * 2 + 1] - py) - (xy[q * 2 + 1] - py) * (xy[r * 2] - px);
    if (flip ? area >= 0 : area <= 0) return;
    _idx[_corners++] = p;
    _idx[_corners++] = q;
    _idx[_corners++] = r;
  }

  /// Draws the grid of points that [at] puts in [_x], [_y] and [_z], given 0..1
  /// each way. The texture starts at [u], [v] and advances by [ua], [va] along
  /// the first way and by [ub], [vb] along the second. Only where it faces the
  /// viewer.
  void _face(Canvas canvas, void Function(double a, double b) at, int na, int nb, int texture,
      {required double u, required double v, double ua = 0, double va = 0, double ub = 0, double vb = 0,
      required bool flip, double Function(double a)? shade}) {
    if (texture != _texture || _points + (na + 1) * (nb + 1) > _most) _flush(canvas);
    _texture = texture;
    final eye = _eye, xy = _xy, st = _st, m = _m, from = _points, corners = _corners;
    final m0 = m[0], m1 = m[1], m2 = m[2], m3 = m[3], m4 = m[4], m5 = m[5], m6 = m[6], m7 = m[7], m8 = m[8];
    final (vx0, vy0, vz0) = _p.pivot;
    final (fr, fg, fb) = _shed;
    final ox = _c.dx + _p.at.dx, oy = _c.dy + _p.at.dy, unit = _p.unit * _far;
    var i = from;
    for (var bi = 0; bi <= nb; bi++) {
      final b = bi / nb;
      for (var ai = 0; ai <= na; ai++, i++) {
        final a = ai / na;
        at(a, b);
        final px = _x - vx0, py = _y - vy0, pz = _z - vz0;
        final x = m0 * px + m1 * py + m2 * pz, y = m3 * px + m4 * py + m5 * pz, z = m6 * px + m7 * py + m8 * pz;
        final k = unit / (_far - z);
        eye[i * 3] = x;
        eye[i * 3 + 1] = y;
        eye[i * 3 + 2] = z;
        xy[i * 2] = ox + x * k;
        xy[i * 2 + 1] = oy + y * k;
        st[i * 2] = u + ua * a + ub * b;
        st[i * 2 + 1] = v + va * a + vb * b;
      }
    }
    for (var b = 0; b < nb; b++) {
      for (var a = 0; a < na; a++) {
        final p = from + b * (na + 1) + a;
        _triangle(p, p + 1, p + na + 2, flip);
        _triangle(p, p + na + 2, p + na + 1, flip);
      }
    }
    if (_corners == corners) return; // turned away
    _points = i;
    final (lx, ly, lz) = _lamp;
    final flicker = _burning * (.9 + .1 * sin(_t * 11) * sin(_t * 7.3)), dim = 1 - .35 * _burning;
    i = from;
    for (var b = 0; b <= nb; b++) {
      for (var a = 0; a <= na; a++, i++) {
        // Lit from the upper left, and by the fire.
        final e = (a < na ? i : i - 1) * 3, f = (b < nb ? i : i - na - 1) * 3, g = f + na * 3 + 3;
        final ux = eye[e + 3] - eye[e], uy = eye[e + 4] - eye[e + 1], uz = eye[e + 5] - eye[e + 2];
        final vx = eye[g] - eye[f], vy = eye[g + 1] - eye[f + 1], vz = eye[g + 2] - eye[f + 2];
        var nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
        final l = sqrt(nx * nx + ny * ny + nz * nz) * (flip ? -1 : 1);
        if (l != 0) {
          nx /= l;
          ny /= l;
          nz /= l;
        }
        var day = -.38 * nx - .55 * ny + .74 * nz;
        day = (.52 + .6 * (day < 0 ? 0 : day)) * dim;
        var fire = 0.0;
        if (flicker > 0) {
          final dx = lx - eye[i * 3], dy = ly - eye[i * 3 + 1], dz = lz - eye[i * 3 + 2], d2 = dx * dx + dy * dy + dz * dz;
          final facing = (nx * dx + ny * dy + nz * dz) / sqrt(d2 + 1e-6);
          fire = flicker * (.35 + .65 * (facing < 0 ? 0 : facing)) / (1 + d2 * 3);
        }
        final s = shade == null ? 255.0 : 255 * shade(a / na);
        _cl[i] = 0xFF000000 | _channel((day + fire * fr) * s) << 16 | _channel((day + fire * fg) * s) << 8 | _channel((day + fire * fb) * s);
      }
    }
  }

  static int _channel(double v) => v > 255 ? 255 : (v + .5).toInt();

  void paint(Canvas canvas, double t, Offset c, Size screen, Envelope envelope, double sink) {
    _set(t, c, screen, envelope, sink);
    final open = _ease(t, 3.6, 6.3);
    final first = _ease(t, 3.5, 5.5);
    final turned = [
      for (var i = 0; i < _leaves; i++) i < _leaves ~/ 2 ? _ease(t, 3.75 + .17 * i, 5.75 + .17 * i) : 0.0,
    ];

    /// A point of something lying [off] above the back cover and turned over by
    /// [k]. Pages bend and arch; the covers are stiff.
    void place(double u, double v, double off, double k, [bool stiff = false, double shift = 0]) {
      final h = off - _thick * k;
      final flex = sin(pi * k), a = pi * k - (stiff ? 0 : flex * (.62 * u * u + .1 * v * u));
      final root = stiff ? 1.0 : 1 - open * exp(-9 * u);
      final arch = stiff ? 0.0 : open * (1 - 2 * k) * .12 * sin(pi * (.1 + .8 * u)) * (1 - exp(-9 * u));
      final z = h * root + arch;
      final co = cos(a), si = sin(a);
      _x = u * co - z * si + shift;
      _y = (v - .5) * (stiff ? _height + .08 : _height);
      _z = u * si + z * co;
    }

    // The camera, as seen from the book: of two leaves, the one turned further
    // away from it is behind.
    final cx = _m[6] * _far + _p.pivot.$1, cz = _m[8] * _far + _p.pivot.$3;
    final view = atan2(cz, cx);
    double away() {
      var a = atan2(_z, _x);
      if (a < -pi / 2) a += 2 * pi;
      return (a - view).abs();
    }

    const wide = 1.045;
    final backShift = .3 * _thick * open, frontShift = -.3 * _thick * open;
    void board(double u, double v, double off, double k) =>
        place(u * wide, v, off, k, true, k > 0 || off > _thick / 2 ? frontShift : backShift);

    // The spine: an arc from hinge to hinge.
    board(0, .5, -_board, 0);
    final x0 = _x, z0 = _z;
    board(0, .5, _thick + _board, first);
    final x1 = _x, z1 = _z;
    final bulge = (_mix(-.5 * _thick, 0, open), _mix(_thick / 2, -.4 * _thick, open));
    _face(canvas, (a, b) {
      final p = (1 - b) * (1 - b), q = 2 * b * (1 - b), r = b * b;
      _x = p * x1 + q * 1.6 * bulge.$1 + r * x0;
      _y = (a - .5) * (_height + .08);
      _z = p * z1 + q * bulge.$2 + r * z0;
    }, 8, 6, _back, u: 200, v: 0, ub: 230, va: _texH, flip: false);

    /// All sides of a slab between two heights.
    void slab(double low, double high, double k, bool stiff, {int? top, int? bottom, required int edge, required double row, double rows = 19}) {
      void at(double u, double v, double off) => stiff ? board(u, v, off, k) : place(u, v, off, k);
      double gutter(double u) => stiff ? 1 : 1 - open * .4 * exp(-9 * u);
      final bend = stiff ? 2 : 10, fine = stiff ? 6 : 12;
      void strip(void Function(double a, double b) at, int n, {required bool flip, double Function(double)? shade}) =>
          _face(canvas, at, n, 1, edge, u: 60, ua: _texW - 120, v: row, vb: rows, flip: flip, shade: shade);
      strip((a, b) => at(a, 0, high + (low - high) * b), bend, flip: true, shade: gutter);
      strip((a, b) => at(a, 1, high + (low - high) * b), bend, flip: false, shade: gutter);
      strip((a, b) => at(1, a, high + (low - high) * b), 6, flip: true);
      if (top != null) _face(canvas, (a, b) => at(a, b, high), fine, 7, top, u: 0, ua: _texW, v: 0, vb: _texH, flip: false, shade: gutter);
      if (bottom != null) {
        _face(canvas, (a, b) => at(a, b, low), fine, 7, bottom, u: _texW, ua: -_texW, v: 0, vb: _texH, flip: true, shade: gutter);
      }
    }

    double boardAway(double off, double k) {
      board(.6, .5, off, k);
      return away();
    }

    double leafAway(double off, double k) {
      place(.6, .5, off, k);
      return away();
    }

    // Leaves that lie together are drawn as one. The right half never turns.
    const half = _leaves ~/ 2, line = 23.76;
    final still = turned[half - 1] >= 1 || turned[0] <= 0;
    final stacks = [
      if (still) (0, half) else for (var i = 0; i < half; i++) (i, i + 1),
      (half, _leaves),
    ];
    final parts = <(double, void Function())>[
      (boardAway(-_board / 2, 0), () => slab(-_board, 0, 0, true, top: _plain, bottom: _plain, edge: _plain, row: 40)),
      (
        boardAway(_thick + _board / 2, first),
        () => slab(_thick, _thick + _board, first, true, top: _front, bottom: _plain, edge: _plain, row: 100)
      ),
      for (final (i, end) in stacks)
        (
          leafAway((_leaves - (i + end) / 2) * _sheet, turned[i]),
          () => slab((_leaves - end) * _sheet, (_leaves - i) * _sheet, turned[i], false,
              // A page can only be seen once its neighbour has parted from it.
              top: (i == 0 ? first : turned[i - 1]) - turned[i] > .002 ? _page : null,
              bottom: turned[i] - (end == _leaves ? 0 : turned[end]) > .002 ? _page : null,
              edge: _page,
              // Each leaf shows a line of its own; the halves are a paragraph apart.
              row: 60 + line * (i < half ? i : i - half + 11),
              rows: line * (end - i))
        ),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    for (final (_, draw) in parts) {
      draw();
    }
    _flush(canvas);
  }

  // ---- Fire and snow ----

  /// How much of each colour the burning heart sheds on the book.
  late final (double, double, double) _shed = () {
    final c = palette.word, most = max(c.r, max(c.g, c.b));
    return (.55 + .7 * c.r / most, .55 + .7 * c.g / most, .55 + .7 * c.b / most);
  }();

  /// The glow around the burning heart. Behind it there is less, as its words have
  /// the same colour and could not be told from it.
  static void paintGlow(Canvas canvas, double t, Offset c, double r, LovePalette palette) {
    final k = burn(t) * (.86 + .14 * sin(t * 9) * sin(t * 5.3)), wide = r * 3.1;
    canvas.drawCircle(
        c, wide, Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(c, wide, [
            palette.word.withValues(alpha: .12 * k),
            palette.word.withValues(alpha: .16 * k),
            palette.word.withValues(alpha: .42 * k),
            palette.accent.withValues(alpha: .16 * k),
            palette.accent.withValues(alpha: 0),
          ], const [0, .2, .33, .55, 1]));
  }

  /// The colour of fire, from its core at 0 to its last sparks at 1. The heart
  /// burns in the colours of its [palette], as the one inside it has them too;
  /// without any it is the fire of a candle.
  static Color fire(double k, [LovePalette? palette]) {
    final ramp = palette == null
        ? const [Color(0xFFFFF6C8), Color(0xFFFFD257), Color(0xFFFF8A26), Color(0xFFF0401C), Color(0xFF9E1420)]
        : [
            Color.lerp(palette.pale, Colors.white, .5)!,
            Color.lerp(palette.pale, palette.word, .45)!,
            palette.word,
            palette.accent,
            Color.lerp(palette.accent, palette.dark, .35)!,
          ];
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
