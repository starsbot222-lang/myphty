import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show Canvas, Color, Offset, Paint, Rect;

import 'land_data.dart';

typedef _Rgb = (double, double, double);

/// What there is to fly to.
enum World {
  hole('Qora tuynuk', 'Чёрная дыра'),
  sun('Quyosh', 'Солнце'),
  mercury('Merkuriy', 'Меркурий'),
  venus('Venera', 'Венера'),
  earth('Yer', 'Земля'),
  mars('Mars', 'Марс'),
  jupiter('Yupiter', 'Юпитер'),
  saturn('Saturn', 'Сатурн'),
  uranus('Uran', 'Уран'),
  neptune('Neptun', 'Нептун');

  const World(this.uz, this.ru);
  final String uz, ru;
}

double _unit(double v) => v < 0 ? 0 : v > 1 ? 1 : v;
double _soft(double from, double to, double v) {
  final k = _unit((v - from) / (to - from));
  return k * k * (3 - 2 * k);
}

int _byte(double v) => v <= 0 ? 0 : v >= 1 ? 255 : (v * 255 + .5).toInt();
int _argb(double a, double r, double g, double b) => _byte(a) << 24 | _byte(r) << 16 | _byte(g) << 8 | _byte(b);

_Rgb _rgb(int c) => ((c >> 16 & 255) / 255, (c >> 8 & 255) / 255, (c & 255) / 255);
_Rgb _mix(_Rgb a, _Rgb b, double k) => (a.$1 + (b.$1 - a.$1) * k, a.$2 + (b.$2 - a.$2) * k, a.$3 + (b.$3 - a.$3) * k);

/// Smooth noise in space, 0..1.
double _noise(double x, double y, double z) {
  double at(int i, int j, int k) {
    var h = i * 374761393 + j * 668265263 + k * 1274126177 & 0x7FFFFFFF;
    h = (h ^ h >> 13) & 0xFFFF;
    return (h * 24593 + 12345 & 0xFFFF) / 65535;
  }

  final i = x.floor(), j = y.floor(), k = z.floor();
  double ease(double v) => v * v * (3 - 2 * v);
  final u = ease(x - i), v = ease(y - j), w = ease(z - k);
  double line(int j, int k) => at(i, j, k) + (at(i + 1, j, k) - at(i, j, k)) * u;
  double face(int k) => line(j, k) + (line(j + 1, k) - line(j, k)) * v;
  return face(k) + (face(k + 1) - face(k)) * w;
}

double _clouds(double x, double y, double z) =>
    (_noise(x, y, z) + _noise(x * 2 + 9, y * 2, z * 2) * .5 + _noise(x * 4, y * 4 + 7, z * 4) * .25 + _noise(x * 8, y * 8, z * 8 + 3) * .125) / 1.875;

/// Rows of words that every world is wrapped in, white, to be coloured as they
/// are drawn.
class Cloth {
  /// Each phrase is found in [atlas] at its place in [rects], written [font]
  /// high; those in [slim] are set.
  Cloth(this.atlas, this.rects, this.font, List<int> slim) : _slim = slim {
    final rec = ui.PictureRecorder(), canvas = Canvas(rec);
    for (var i = 0; i < _rows; i++) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, i * _rowHigh * 1.0, _wide * 1.0, _rowHigh * 1.0));
      _row(canvas, _wide * 1.0, (i + .5) * _rowHigh, _rowHigh * .98, .1);
      canvas.restore();
    }
    _band = _picture(rec, _rows * _rowHigh);
    _bandShader = _shader(_band);
  }

  final ui.Image atlas;
  final List<Rect> rects;
  final double font;
  final List<int> _slim;
  var _rnd = Random(11);
  late final ui.Image _band;
  late final ui.ImageShader _bandShader;

  /// The skin of the planets in strips, from north to south. Each takes a phone
  /// a moment, and all at once would be a pause that one sees.
  final _skins = <ui.Image>[], _skinShaders = <ui.ImageShader>[];

  static const _wide = 2048, _high = 1008, _strips = 6, _stripHigh = _high ~/ _strips, _over = 8;

  // For the rings of Saturn and Uranus, and the disc round a black hole.
  static const _rows = 12, _rowHigh = 36;

  void dispose() {
    for (final skin in [..._skins, _band]) {
      skin.dispose();
    }
  }

  /// A row of words all round, [long] in all, that closes without a seam.
  void _row(Canvas canvas, double long, double y, double high, double loose) {
    final line = <(int, double, double)>[];
    var total = 0.0;
    while (total < long) {
      final p = _slim[_rnd.nextInt(_slim.length)], size = high * (.82 + .42 * _rnd.nextDouble()), wide = (rects[p].width / font - .12) * size;
      if (line.isNotEmpty && total + wide > long * 1.02) break;
      line.add((p, size, wide));
      total += wide;
    }
    final fit = long / total;
    final tr = <ui.RSTransform>[], rc = <Rect>[], cl = <Color>[];
    var x = _rnd.nextDouble() * long;
    for (final (p, size, wide) in line) {
      final w = wide * fit, r = rects[p], tone = .66 + .34 * _rnd.nextDouble(), lift = (_rnd.nextDouble() - .5) * high * loose, lean = (_rnd.nextDouble() - .5) * .16 * loose;
      for (final at in [x + w / 2, x + w / 2 - long]) {
        if (at + w < 0 || at - w > long) continue;
        tr.add(ui.RSTransform.fromComponents(
            rotation: lean, scale: size / font, translateX: at, translateY: y + lift, anchorX: r.width / 2, anchorY: r.height / 2));
        rc.add(r);
        cl.add(Color.fromRGBO(255, 255, 255, tone));
      }
      x += w;
      if (x > long) x -= long;
    }
    canvas.drawAtlas(atlas, tr, rc, cl, ui.BlendMode.modulate, null, Paint()..filterQuality = ui.FilterQuality.medium);
  }

  static ui.Image _picture(ui.PictureRecorder rec, int high) {
    final pic = rec.endRecording(), image = pic.toImageSync(_wide, high);
    pic.dispose();
    return image;
  }

  static ui.ImageShader _shader(ui.Image image, [double top = 0]) => ui.ImageShader(image, ui.TileMode.repeated, ui.TileMode.clamp,
      Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, top, 0, 1]), filterQuality: ui.FilterQuality.medium);

  bool get woven => _skins.length == _strips;

  /// Makes the skin of the planets, step by step, as it takes a while.
  Iterable<void> weave() sync* {
    // Large words, and small ones in between, so that one can make out the land.
    const pitch = 8.6, most = 30.0;
    for (var strip = _skins.length; strip < _strips; strip++) {
      // A little of the next ones too, or there would be seams.
      final top = strip * _stripHigh - _over * 1.0, rec = ui.PictureRecorder(), canvas = Canvas(rec)..translate(0, -top);
      for (var j = max(1, ((top - most) / pitch).ceil()); j * pitch < min(top + _stripHigh + 2 * _over + most, _high - .2 * pitch); j++) {
        final y = j * pitch, high = const [25.0, 13.0, 19.0, 13.0][j % 4];
        // Words near the poles are written wider, as they are drawn in there.
        final narrow = max(.06, sin(pi * y / _high));
        canvas.save();
        canvas.scale(1 / narrow, 1);
        _rnd = Random(j); // the same row again where two strips meet
        _row(canvas, _wide * narrow, y, high, 1);
        canvas.restore();
        yield null;
      }
      final skin = _picture(rec, _stripHigh + 2 * _over);
      _skins.add(skin);
      _skinShaders.add(_shader(skin, top));
      yield null;
    }
  }
}

/// A planet or a star of its kind whose skin is made of words, or a black hole
/// with words falling in.
class Globe {
  Globe(this.world, this.radius);
  final World world;

  /// In pixels; of a black hole, that of its shadow.
  final double radius;

  // How finely the ball is cut, round and from pole to pole.
  static const _m = 144, _n = 72;
  static const _wide = Cloth._wide, _high = Cloth._high, _rows = Cloth._rows, _rowHigh = Cloth._rowHigh;

  /// The colour of each of its points.
  Float32List? _tint;
  bool get coloured => world == World.hole || _tint != null;

  /// How it stands: leaning to the side, turned towards the viewer, and the
  /// length that faces the viewer at first, in degrees.
  (double, double, double) get _stance => switch (world) {
        World.jupiter => (-.10, .10, 18),
        World.saturn => (-.34, .36, 0),
        World.earth => (-.30, .52, 62),
        World.mars => (-.36, .12, -70),
        World.uranus => (1.25, .34, 0),
        World.neptune => (-.40, .16, -20),
        World.venus => (.05, .05, 0),
        World.sun => (-.1, .1, 0),
        _ => (-.05, .1, 0),
      };

  double get _speed => switch (world) { World.jupiter || World.saturn => .16, World.venus || World.mercury => .06, World.sun => .07, _ => .11 };

  /// Works out its colours, step by step, as they take a while.
  Iterable<void> colour() sync* {
    if (coloured) return;
    final tint = Float32List((_m + 1) * (_n + 1) * 3), land = world == World.earth ? base64Decode(landData) : null;
    var c = 0;
    for (var j = 0; j <= _n; j++) {
      final lat = pi * (.5 - j / _n), cl = cos(lat), sl = sin(lat);
      for (var i = 0; i <= _m; i++) {
        final lon = 2 * pi * (i % _m / _m - .5);
        final (r, g, b) = _surface(lat * 180 / pi, lon * 180 / pi, cl * sin(lon), sl, cl * cos(lon), land);
        tint[c++] = r;
        tint[c++] = g;
        tint[c++] = b;
      }
      yield null;
    }
    _tint = tint;
  }

  /// Where a place on it is seen after [t] seconds, in radii from its middle.
  Offset spot(double lat, double lon, double t) {
    final (roll, tilt, facing) = _stance;
    final a = lat * pi / 180, b = (lon - facing) * pi / 180 + t * _speed;
    final y1 = -sin(a) * cos(tilt) + cos(a) * cos(b) * sin(tilt), x0 = cos(a) * sin(b);
    return Offset(x0 * cos(roll) - y1 * sin(roll), x0 * sin(roll) + y1 * cos(roll));
  }

  static _Rgb _bands(List<(double, int)> bands, double lat) {
    for (var i = 1; i < bands.length; i++) {
      if (lat > bands[i].$1) return _mix(_rgb(bands[i].$2), _rgb(bands[i - 1].$2), _soft(0, 1, (lat - bands[i].$1) / (bands[i - 1].$1 - bands[i].$1)));
    }
    return _rgb(bands.last.$2);
  }

  /// The colour at a place, given in degrees and as a point on the ball.
  _Rgb _surface(double lat, double lon, double x, double y, double z, Uint8List? land) {
    switch (world) {
      case World.jupiter:
        final wave = _clouds(x * 3 + 5, y * 16, z * 3), curl = _clouds(x * 9, y * 22 + 4, z * 9);
        var c = _bands(const [
          (90, 0xFF8D8379), (60, 0xFFA8957F), (47, 0xFFDCC9A8), (41, 0xFFB98F66), (35, 0xFFF0E0C2), (27, 0xFFE9D2AC), (21, 0xFFB5683C), (11, 0xFF9C4F2C), (7, 0xFFF3E4C8), (0, 0xFFFFF4DF),
          (-7, 0xFFF0DCBB), (-10, 0xFFA3552F), (-19, 0xFFBC7044), (-24, 0xFFF1DDBB), (-32, 0xFFE6CDA2), (-38, 0xFFB58A63), (-44, 0xFFE0C9A4), (-56, 0xFFA59079), (-90, 0xFF857B73),
        ], lat + (wave - .5) * 9);
        c = _mix(c, _rgb(0xFFFFF8EA), _unit((curl - .56) * 3));
        c = _mix(c, _rgb(0xFF7E3B20), _unit((.42 - curl) * 2.2));
        // The great red spot, with a light collar.
        final dx = lon / 18, dy = (lat + 22) / 11, d = sqrt(dx * dx + dy * dy);
        c = _mix(c, _rgb(0xFFFFF0DA), .9 * _soft(1.5, 1.15, d));
        return _mix(c, _mix(_rgb(0xFFFF7A4C), _rgb(0xFFC23A20), .5 + .5 * sin(d * 9 + atan2(dy, dx))), _soft(1.08, .92, d));
      case World.saturn:
        final wave = _clouds(x * 2, y * 14, z * 2);
        return _bands(const [
          (90, 0xFFB79A62), (72, 0xFFC9AC72), (55, 0xFFE8CF98), (42, 0xFFD3B076), (30, 0xFFF4E1B4), (16, 0xFFDDBB80), (6, 0xFFFFF0CC), (-6, 0xFFF7E2B2), (-18, 0xFFD2AA6C), (-34, 0xFFF0D9A6), (-50, 0xFFCDA96E), (-90, 0xFFA98C58),
        ], lat + (wave - .5) * 8);
      case World.earth:
        final i = ((lon + 180) / 360 * 256).floor().clamp(0, 255), j = ((90 - lat) / 180 * 128).floor().clamp(0, 127);
        final dry = land![j * 32 + (i >> 3)] >> (7 - (i & 7)) & 1 == 1, rough = _clouds(x * 5, y * 5, z * 5);
        final _Rgb c;
        if (dry) {
          final desert = _soft(12, 20, lat) * _soft(46, 32, lat) * _soft(-20, -5, lon) * _soft(118, 92, lon) + .75 * _soft(-16, -21, lat) * _soft(-34, -28, lat) * _soft(112, 120, lon);
          final ice = max(_soft(66, 74, lat + rough * 6), max(_soft(-60, -66, lat), _soft(-58, -50, lon) * _soft(-18, -26, lon) * _soft(59, 63, lat)));
          c = _mix(_mix(_mix(_rgb(0xFF4FBF5B), _rgb(0xFF2E8F4C), rough), _rgb(0xFFEFC57A), _unit(desert * 1.1)), _rgb(0xFFFFFFFF), ice);
        } else {
          c = _mix(_mix(_rgb(0xFF2F86F0), _rgb(0xFF1B58C8), rough), _rgb(0xFFF2FBFF), max(_soft(78, 84, lat), _soft(-68, -74, lat)));
        }
        final cloud = _clouds(x * 3.2 + 4, y * 6.5, z * 3.2 + 8);
        return _mix(c, _rgb(0xFFFFFFFF), .85 * _soft(.56, .7, cloud));
      case World.mars:
        final a = _clouds(x * 2.4 + 2, y * 2.8, z * 2.4), b = _clouds(x * 8, y * 8 + 5, z * 8);
        var c = _mix(_rgb(0xFFFFB070), _rgb(0xFFEE6A34), _soft(.3, .7, b));
        c = _mix(c, _rgb(0xFF8A3A2A), .9 * _soft(.5, .6, a) * _soft(55, 30, lat.abs()));
        // The great canyon.
        final rift = (lat + 9 + 3 * sin(lon / 9)).abs();
        c = _mix(c, _rgb(0xFF6A2A1E), .9 * _soft(3.6, 1.2, rift) * _soft(-98, -88, lon) * _soft(-34, -46, lon));
        return _mix(c, _rgb(0xFFFFFFFF), max(_soft(72, 79, lat + b * 5), _soft(-76, -82, lat - b * 5)));
      case World.venus:
        final v = _clouds(x * 2, (lat.abs() / 90 + .22 * cos(lon * pi / 180)) * 7, z * 2 + 3), w = _clouds(x * 5, y * 9, z * 5);
        return _mix(_mix(_rgb(0xFFFFF0C4), _rgb(0xFFD99A4E), _soft(.36, .66, v)), _rgb(0xFFFFFBEA), .5 * _soft(.55, .7, w));
      case World.mercury:
        final a = _clouds(x * 3, y * 3, z * 3), b = _clouds(x * 10, y * 10, z * 10);
        var c = _mix(_rgb(0xFFD8CBBE), _rgb(0xFF85786F), _unit(a * 1.5 - .25 + (b - .5)));
        for (var i = 0; i < 26; i++) {
          // Craters: dark inside, light rim, and rays from a few.
          final u = 1 - 2 * (i + .5) / 26, t = i * 2.39996, r = sqrt(1 - u * u), far = acos((x * r * sin(t) + y * u + z * r * cos(t)).clamp(-1, 1)), wide = .07 + .1 * _noise(i * 3.7, 1, 1);
          c = _mix(c, _rgb(0xFF5A504A), .75 * _soft(wide, wide * .6, far));
          c = _mix(c, _rgb(0xFFFFF6EA), .85 * _soft(wide * .3, 0, (far - wide).abs()));
        }
        return c;
      case World.uranus:
        final w = _clouds(x * 2, y * 9, z * 2);
        return _mix(_mix(_rgb(0xFF8FE3EA), _rgb(0xFF59BFD2), _soft(.35, .65, w)), _rgb(0xFFE9FFFF), .7 * _soft(30, 80, lat));
      case World.neptune:
        final w = _clouds(x * 2.5, y * 12, z * 2.5), s = _clouds(x * 4 + 3, y * 26, z * 4);
        var c = _mix(_rgb(0xFF5B8CFF), _rgb(0xFF2746C4), _soft(.35, .68, w));
        final dx = (lon + 2) / 19, dy = (lat + 20) / 9, d = sqrt(dx * dx + dy * dy);
        c = _mix(c, _rgb(0xFF16246E), .9 * _soft(1.1, .75, d));
        return _mix(c, _rgb(0xFFFFFFFF), max(.9 * _soft(.66, .74, s), .9 * _soft(.34, .1, (d - 1.22).abs()) * _soft(0, .6, -dy)));
      case World.sun:
        final a = _clouds(x * 5, y * 5, z * 5), b = _clouds(x * 11, y * 11 + 2, z * 11);
        final c = _mix(_mix(_rgb(0xFFFFF3B8), _rgb(0xFFFFC23A), _soft(.3, .55, a)), _rgb(0xFFFF7A1C), _soft(.48, .68, b));
        return _mix(c, _rgb(0xFF9C2E08), .7 * _soft(.66, .74, a));
      case World.hole:
        return (1, 1, 1);
    }
  }

  // Where the light comes from: the upper left, before it.
  static const _lx = -.47, _ly = -.38, _lz = .797;

  // What is being drawn, one thing at a time.
  static const _most = (_m + 1) * (_n + 1);
  static final _xy = Float32List(_most * 2), _st = Float32List(_most * 2), _cl = Int32List(_most), _ix = Uint16List(_most * 6);
  static int _points = 0, _corners = 0;

  static void _point(double x, double y, double u, double v, double alpha, _Rgb c) {
    _xy[_points * 2] = x;
    _xy[_points * 2 + 1] = y;
    _st[_points * 2] = u;
    _st[_points * 2 + 1] = v;
    _cl[_points++] = _argb(alpha, c.$1, c.$2, c.$3);
  }

  static void _quad(int a, int b, int c, int d) {
    _ix[_corners++] = a;
    _ix[_corners++] = b;
    _ix[_corners++] = c;
    _ix[_corners++] = b;
    _ix[_corners++] = d;
    _ix[_corners++] = c;
  }

  /// Draws the corners there are between some of the points.
  static void _draw(Canvas canvas, ui.ImageShader? shader, int times, ui.BlendMode mode, int from, int to) {
    if (_corners > 0) {
      final v = ui.Vertices.raw(ui.VertexMode.triangles, Float32List.sublistView(_xy, from * 2, to * 2),
          textureCoordinates: Float32List.sublistView(_st, from * 2, to * 2), colors: Int32List.sublistView(_cl, from, to), indices: Uint16List.sublistView(_ix, 0, _corners));
      final paint = Paint()
        ..color = const Color(0xFFFFFFFF)
        ..shader = shader
        ..blendMode = mode;
      for (var i = 0; i < times; i++) {
        canvas.drawVertices(v, ui.BlendMode.modulate, paint);
      }
      v.dispose();
    }
    _corners = 0;
  }

  static void _flush(Canvas canvas, ui.ImageShader? shader, int times, [ui.BlendMode mode = ui.BlendMode.srcOver]) {
    _draw(canvas, shader, times, mode, 0, _points);
    _points = 0;
  }

  static void _glow(Canvas canvas, Offset at, double r, Color color, List<(double, double)> steps, [ui.BlendMode mode = ui.BlendMode.plus]) => canvas.drawCircle(
      at, r, Paint()
        ..blendMode = mode
        ..shader = ui.Gradient.radial(at, r, [for (final (_, a) in steps) color.withValues(alpha: _unit(a))], [for (final (k, _) in steps) k]));

  /// Draws it in its [cloth] with its middle [at] some place, [t] seconds on.
  /// [zoom] makes it larger, [shown] is how much of it there is.
  void paint(Canvas canvas, Offset at, Cloth cloth, double t, {double zoom = 1, double shown = 1}) {
    if (shown <= 0) return;
    final r = radius * zoom, tint = _tint;
    if (world == World.hole) return _paintHole(canvas, at, r, cloth, t, shown);
    if (tint == null || !cloth.woven) return;
    final air = switch (world) {
      World.earth => const Color(0xFF6FB6FF),
      World.venus => const Color(0xFFFFDFA0),
      World.neptune => const Color(0xFF5F8BFF),
      World.uranus => const Color(0xFF9FF2F5),
      World.mars => const Color(0xFFFF9A62),
      World.sun => const Color(0xFFFFA62E),
      World.mercury => const Color(0xFFD8CCC0),
      _ => const Color(0xFFFFDDA6),
    };
    final bright = world == World.sun;
    if (bright) {
      _glow(canvas, at, r * 2.3, air, [(0, .75 * shown), (.43, .6 * shown), (.6, .2 * shown), (1, 0)]);
      _flames(canvas, at, r, cloth, t, shown);
    } else {
      // The air glows where the light falls.
      final sun = at + Offset(_lx, _ly) * r * .12;
      _glow(canvas, sun, r * 1.5, air, [(0, 0), (.58, 0), (.66, .34 * shown), (.78, .09 * shown), (1, 0)]);
    }
    final ringed = world == World.saturn || world == World.uranus;
    if (ringed) _paintRing(canvas, at, r, cloth, t, shown, front: false);
    // Hides what is behind it.
    canvas.drawCircle(at, r * .985, Paint()..color = (bright ? const Color(0xFF5A1C02) : const Color(0xFF07030C)).withValues(alpha: .82 * shown));

    final (roll, tilt, facing) = _stance;
    final spin = -facing * pi / 180 + t * _speed, ct = cos(tilt), st = sin(tilt), cr = cos(roll), sr = sin(roll), saturn = world == World.saturn;
    // More coarsely while it is far off.
    final step = r < 60 ? 3 : 1, across = _m ~/ step + 1;
    for (var i = 0; i <= _m; i += step) {
      final lon = 2 * pi * (i / _m - .5) + spin;
      _sin[i] = sin(lon);
      _cos[i] = cos(lon);
    }
    final light0 = _own(_lx, _ly, _lz, ct, st, cr, sr), ar = air.r, ag = air.g, ab = air.b;
    for (var j = 0; j <= _n; j += step) {
      final lat = pi * (.5 - j / _n), cl = cos(lat), sl = sin(lat);
      for (var i = 0; i <= _m; i += step) {
        final x0 = cl * _sin[i], z0 = cl * _cos[i], z = z0 * ct + sl * st;
        // Turned towards the viewer, then to the side.
        final y1 = -sl * ct + z0 * st, x = x0 * cr - y1 * sr, y = x0 * sr + y1 * cr;
        final n = _points++;
        _xy[n * 2] = at.dx + x * r;
        _xy[n * 2 + 1] = at.dy + y * r;
        _st[n * 2] = i / _m * _wide;
        _st[n * 2 + 1] = j / _n * _high;
        if (z < -.01) {
          _cl[n] = 0;
          continue;
        }
        final d = x * _lx + y * _ly + z * _lz;
        final light = bright ? .72 + .28 * z : .06 + 1.12 * _soft(-.22, .74, d), k = saturn ? light * _ringShade(x, y, z, light0, ct, st, cr, sr) : light;
        final dim = .2 + light * 2.4, alpha = shown * _soft(-.01, .2, z) * (dim < 1 ? dim : 1), e = 1 - z;
        // Where it turns away the air shines through.
        final rim = bright ? 0.0 : .5 * e * e * e * _unit(d + .25), c = (j * (_m + 1) + i) * 3;
        _cl[n] = _argb(alpha, k * tint[c] + rim * ar, k * tint[c + 1] + rim * ag, k * tint[c + 2] + rim * ab);
      }
    }
    const rows = _n ~/ Cloth._strips;
    for (var strip = 0; strip < Cloth._strips; strip++) {
      final from = strip * rows ~/ step * across, to = (strip + 1) * rows ~/ step * across;
      for (var a = from; a < to; a++) {
        if ((a + 1) % across == 0 || _cl[a] == 0 && _cl[a + 1] == 0 && _cl[a + across] == 0 && _cl[a + across + 1] == 0) continue;
        _quad(a - from, a + 1 - from, a + across - from, a + across + 1 - from);
      }
      _draw(canvas, cloth._skinShaders[strip], 2, ui.BlendMode.srcOver, from, to + across);
    }
    _points = 0;
    if (ringed) _paintRing(canvas, at, r, cloth, t, shown, front: true);
  }

  static final _sin = Float64List(_m + 1), _cos = Float64List(_m + 1);

  /// A direction as the planet itself has it, whose rings lie flat.
  static (double, double, double) _own(double x, double y, double z, double ct, double st, double cr, double sr) {
    final a = x * cr + y * sr, b = y * cr - x * sr;
    return (a, b * ct - z * st, b * st + z * ct);
  }

  /// The shadow the rings cast on the planet.
  static double _ringShade(double x, double y, double z, (double, double, double) light, double ct, double st, double cr, double sr) {
    final px = x * cr + y * sr, b = y * cr - x * sr, py = b * ct - z * st, pz = b * st + z * ct; // as [_own] has it
    final (lx, ly, lz) = light;
    final k = -py / ly;
    if (k <= 0) return 1;
    final u = px + lx * k, v = pz + lz * k, far = sqrt(u * u + v * v);
    return 1 - .6 * _soft(1.22, 1.34, far) * _soft(2.3, 2.2, far) * (1 - _soft(1.92, 1.95, far) * _soft(2.05, 2.02, far));
  }

  void _paintRing(Canvas canvas, Offset at, double r, Cloth cloth, double t, double shown, {required bool front}) {
    final (roll, tilt, _) = _stance;
    final ct = cos(tilt), st = sin(tilt), cr = cos(roll), sr = sin(roll), saturn = world == World.saturn;
    final rows = saturn ? _rows : 2, from = saturn ? 1.24 : 1.72, to = saturn ? 2.3 : 1.86;
    const m = 120;
    for (var j = 0; j < rows; j++) {
      final near = from + (to - from) * j / rows, far = from + (to - from) * (j + 1) / rows, mid = (near + far) / 2;
      // The gap between the two great rings.
      final strength = !saturn ? .75 : mid > 1.93 && mid < 2.03 ? .05 : mid < 1.5 ? .5 + .5 * (mid - 1.24) / .26 : 1.0;
      final ink = saturn ? _mix(_rgb(0xFFB99B6B), _rgb(0xFFFFF0CF), _soft(1.3, 1.75, mid) * (1 - .35 * _soft(2.03, 2.3, mid))) : _rgb(0xFFD8FBFF);
      final round = max(1, (2 * pi * mid / (far - near) * _rowHigh / _wide).round()), flow = t * .22 * pow(mid, -1.5) / (2 * pi) * round % round;
      final start = _points;
      for (var i = 0; i <= m; i++) {
        final sa = _round[i * 2], ca = _round[i * 2 + 1];
        if (front ? ca < -.06 : ca > .06) {
          _points += 2; // the other half
          continue;
        }
        for (var e = 0; e < 2; e++) {
          final wide = e == 0 ? near : far, x0 = wide * sa, z0 = wide * ca, y1 = z0 * st, z = z0 * ct, x = x0 * cr - y1 * sr, y = x0 * sr + y1 * cr;
          // In the shadow of the planet.
          final along = x * _lx + y * _ly + z * _lz;
          final dark = along < 0 ? .12 + .88 * _soft(.94, 1.04, sqrt(max(0, wide * wide - along * along))) : 1.0;
          _point(at.dx + x * r, at.dy + y * r, (i / m * round - flow) * _wide, e == 0 ? j * _rowHigh + .5 : (j + 1) * _rowHigh - .5, shown * strength, (ink.$1 * dark, ink.$2 * dark, ink.$3 * dark));
        }
      }
      for (var i = 0; i < m; i++) {
        if ((_round[i * 2 + 1] + _round[i * 2 + 3] > 0) != front) continue;
        final b = start + i * 2;
        _quad(b, b + 1, b + 2, b + 3);
      }
    }
    _flush(canvas, cloth._bandShader, 2);
  }

  /// Words that shoot up all round the sun.
  void _flames(Canvas canvas, Offset at, double r, Cloth cloth, double t, double shown) {
    final Cloth(:atlas, :rects, :font) = cloth;
    final tr = <ui.RSTransform>[], rc = <Rect>[], cl = <Color>[];
    for (var i = 0; i < 230; i++) {
      final a = i * 2.39996, some = _noise(i * 1.7, 3, 5), age = (t * (.16 + .16 * some) + some * 9 + i / 230) % 1;
      final tongue = _clouds(cos(a) * 2.2 + 4, sin(a) * 2.2, t * .18), far = r * (.96 + age * (.10 + 1.0 * _soft(.38, .72, tongue)));
      final p = rects[(i * 7) % rects.length], swing = a + .16 * sin(t * .7 + a * 3) * age;
      final x = at.dx + cos(swing) * far, y = at.dy + sin(swing) * far;
      var turn = swing;
      if (cos(turn) < 0) turn += pi;
      tr.add(ui.RSTransform.fromComponents(rotation: turn, scale: r * .085 * (1 - .4 * age) / font, translateX: x, translateY: y, anchorX: p.width / 2, anchorY: p.height / 2));
      rc.add(p);
      cl.add(Color.lerp(const Color(0xFFFFE08A), const Color(0xFFFF5A12), age)!.withValues(alpha: shown * .9 * (1 - age) * _unit(age * 8)));
    }
    canvas.drawAtlas(atlas, tr, rc, cl, ui.BlendMode.modulate, null, Paint()
      ..filterQuality = ui.FilterQuality.medium
      ..blendMode = ui.BlendMode.plus);
  }

  /// How far out the disc reaches, in radii of the hole proper; its shadow is 2.6.
  static const _inner = 3.0, _outer = 10.5, _shadow = 2.6;
  static final _edges = [for (var j = 0; j <= _rows; j++) _inner + (_outer - _inner) * pow(j / _rows, 1.35)];
  /// Sine and cosine all round, for these and the rings of planets.
  static final _round = Float64List.fromList([for (var i = 0; i <= 120; i++) ...[sin(2 * pi * i / 120), cos(2 * pi * i / 120)]]);
  static final _seen = Float64List(121 * (_rows + 1) * 2);

  /// A disc of words round a hole whose pull bends the light: what is behind it is
  /// seen over and under it.
  void _paintHole(Canvas canvas, Offset at, double r, Cloth cloth, double t, double shown) {
    final k = r / _shadow, lift = (15 + 2.5 * sin(t * .23)) * pi / 180, roll = -.2 + .03 * sin(t * .17), cr = cos(roll), sr = sin(roll), up = sin(lift), ahead = cos(lift);
    const m = 120, n = (m + 1) * 2;
    _glow(canvas, at, r * 4.1, const Color(0xFFFF8A3C), [(0, .42 * shown), (.25, .34 * shown), (.5, .11 * shown), (1, 0)]);

    // Where the edges of the rows are seen.
    for (var j = 0; j <= _rows; j++) {
      final e = _edges[j], fall = 1 - 1 / e, wide = e / sqrt(fall);
      for (var i = 0; i <= m; i++) {
        final sa = _round[i * 2], ca = _round[i * 2 + 1];
        // How its light is bent on the way to the viewer (Beloborodov 2002).
        final leaves = 1 - (1 - ca * ahead) * fall, b = wide * sqrt(max(0, 1 - leaves * leaves));
        // Across the line of sight.
        final y0 = ca * up, long = b / max(1e-6, sqrt(sa * sa + y0 * y0)) * k, x1 = sa * long, y1 = y0 * long, p = (j * (m + 1) + i) * 2;
        _seen[p] = at.dx + x1 * cr - y1 * sr;
        _seen[p + 1] = at.dy + x1 * sr + y1 * cr;
      }
    }

    void disc({required bool front, bool haze = false}) {
      for (var j = 0; j < _rows; j++) {
        final near = _edges[j], far = _edges[j + 1], mid = (near + far) / 2, out = (mid - _inner) / (_outer - _inner);
        final ink = out < .3 ? _mix(_rgb(0xFFFFF8E6), _rgb(0xFFFFC766), out / .3) : _mix(_rgb(0xFFFFC766), _rgb(0xFFD8431A), (out - .3) / .7);
        final round = max(1, (2 * pi * mid / (far - near) * _rowHigh / _wide).round());
        // The nearer, the faster.
        final flow = t * 1.9 * pow(mid, -1.5) / (2 * pi) * round * 3 % round, wind = .46 * sqrt(_inner / mid) * ahead;
        final there = shown * _soft(1.02, .6, out) * (haze ? .34 : 1), from = _points;
        for (var i = 0; i <= m; i++) {
          final c = _round[i * 2 + 1];
          // Only the half that is wanted, and what joins on to it.
          if (front ? c < -.06 : c > .06) {
            _points += 2;
            continue;
          }
          // The side that comes towards us is brighter: to the power of 2.6.
          final d = 1 / (1 + wind * _round[i * 2]), boost = d * d * sqrt(d) * (.9 + .1 * d), glow = min(1.7, .8 * boost);
          final int color;
          if (haze) {
            color = _argb(there * min(1, glow * 1.25), ink.$1, ink.$2 * .55, ink.$3 * .24);
          } else {
            final white = _unit(glow - 1) * .8, red = ink.$1 * min(1, glow * 1.3), green = ink.$2 * min(1, glow * 1.2), blue = ink.$3 * min(1, glow * 1.1);
            color = _argb(there * min(1, glow * 1.25), red + (1 - red) * white, green + (1 - green) * white, blue + (1 - blue) * white);
          }
          // Written so that it stands upright where it arches over the hole.
          for (var e = 0; e < 2; e++) {
            final p = ((j + e) * (m + 1) + i) * 2, q = _points * 2;
            _xy[q] = _seen[p];
            _xy[q + 1] = _seen[p + 1];
            _st[q] = (flow - i / m * round) * _wide;
            _st[q + 1] = e == 0 ? (j + 1) * _rowHigh - .5 : j * _rowHigh + .5;
            _cl[_points++] = color;
          }
        }
        for (var i = 0; i < m; i++) {
          if ((_round[i * 2 + 1] + _round[i * 2 + 3] > 0) != front) continue;
          final b = from + i * 2;
          _quad(b, b + 1, b + 2, b + 3);
        }
        assert(_points == from + n);
      }
      _flush(canvas, haze ? null : cloth._bandShader, haze ? 1 : 2, haze ? ui.BlendMode.plus : ui.BlendMode.srcOver);
    }

    disc(front: false, haze: true);
    disc(front: false);
    canvas.drawCircle(at, r * 1.04, Paint()..color = const Color(0xFF000000).withValues(alpha: shown));
    // Light that has gone once round the hole.
    for (final (e, wide, alpha) in [(1.05, .012, .95), (1.07, .05, .35), (1.1, .12, .12)]) {
      canvas.drawCircle(at, r * e, Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = r * wide
        ..blendMode = ui.BlendMode.plus
        ..color = const Color(0xFFFFD08A).withValues(alpha: alpha * shown));
    }
    for (var i = 0; i <= m; i++) {
      // What is under the disc, seen below the shadow.
      final a = 2 * pi * i / m, low = .25 + .75 * _unit(.5 - .9 * cos(a)), boost = 1 + .5 * -sin(a);
      for (final (e, v) in [(1.08, 1 * _rowHigh + .5), (1.24, 2.0 * _rowHigh - .5)]) {
        final x = sin(a) * e * r, y = -cos(a) * e * r;
        _point(at.dx + x * cr - y * sr, at.dy + x * sr + y * cr, (i / m * 2 + t * .05 % 1) * _wide, v, shown * low * boost * .9, _rgb(0xFFFFD28C));
      }
    }
    for (var i = 0; i < m; i++) {
      _quad(i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 3);
    }
    _flush(canvas, cloth._bandShader, 2);
    disc(front: true, haze: true);
    disc(front: true);
  }
}
