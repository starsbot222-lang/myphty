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

/// A planet or a star of its kind whose skin is made of words, or a black hole
/// with words falling in.
class Globe {
  Globe(this.world, this.radius);
  final World world;

  /// In pixels; of a black hole, that of its shadow.
  final double radius;

  static const _wide = 2048, _high = 1024;
  ui.Image? _skin, _band;
  late ui.ImageShader _skinShader, _bandShader;

  void dispose() {
    _skin?.dispose();
    _band?.dispose();
  }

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

  /// Makes the skin. Each phrase is found in [atlas] at its place in [rects],
  /// written [font] high; those in [slim] are set.
  void dress(ui.Image atlas, List<Rect> rects, double font, List<int> slim) {
    dispose();
    final rnd = Random(11 + world.index), words = Paint()..filterQuality = ui.FilterQuality.medium;

    /// A row of words all round, [long] in all, that closes without a seam.
    void row(Canvas canvas, double long, double y, double high, double loose) {
      final line = <(int, double, double)>[];
      var total = 0.0;
      while (total < long) {
        final p = slim[rnd.nextInt(slim.length)], size = high * (.82 + .42 * rnd.nextDouble()), wide = (rects[p].width / font - .12) * size;
        if (line.isNotEmpty && total + wide > long * 1.02) break;
        line.add((p, size, wide));
        total += wide;
      }
      final fit = long / total, from = rnd.nextDouble() * long;
      final tr = <ui.RSTransform>[], rc = <Rect>[], cl = <Color>[];
      var x = from;
      for (final (p, size, wide) in line) {
        final w = wide * fit, r = rects[p], tone = .66 + .34 * rnd.nextDouble(), lift = (rnd.nextDouble() - .5) * high * loose, lean = (rnd.nextDouble() - .5) * .16 * loose;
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
      canvas.drawAtlas(atlas, tr, rc, cl, ui.BlendMode.modulate, null, words);
    }

    ui.Image picture(int w, int h, void Function(Canvas) draw) {
      final rec = ui.PictureRecorder();
      draw(Canvas(rec));
      final pic = rec.endRecording(), image = pic.toImageSync(w, h);
      pic.dispose();
      return image;
    }

    ui.ImageShader shader(ui.Image image) => ui.ImageShader(image, ui.TileMode.repeated, ui.TileMode.clamp, Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]), filterQuality: ui.FilterQuality.medium);

    if (world != World.hole) {
      _skin = picture(_wide, _high, (canvas) {
        // Large words, and small ones in between, so that one can make out the land.
        const pitch = 8.6;
        for (var j = 1; (j + .2) * pitch < _high; j++) {
          final y = j * pitch, high = const [25.0, 13.0, 19.0, 13.0][j % 4];
          // Words near the poles are written wider, as they are drawn in there.
          final narrow = max(.06, sin(pi * y / _high));
          canvas.save();
          canvas.scale(1 / narrow, 1);
          row(canvas, _wide * narrow, y, high, 1);
          canvas.restore();
        }
        _colour(canvas);
      });
      _skinShader = shader(_skin!);
    }
    if (world == World.saturn || world == World.uranus || world == World.hole) {
      _band = picture(_wide, _rows * _rowHigh, (canvas) {
        for (var i = 0; i < _rows; i++) {
          canvas.save();
          canvas.clipRect(Rect.fromLTWH(0, i * _rowHigh * 1.0, _wide * 1.0, _rowHigh * 1.0));
          row(canvas, _wide * 1.0, (i + .5) * _rowHigh, _rowHigh * .98, .1);
          canvas.restore();
        }
      });
      _bandShader = shader(_band!);
    }
  }

  /// Lays the colours of the surface over the white words.
  void _colour(Canvas canvas) {
    const m = 224, n = 112;
    final xy = Float32List((m + 1) * (n + 1) * 2), cl = Int32List((m + 1) * (n + 1)), ix = Uint16List(m * n * 6);
    final land = world == World.earth ? base64Decode(landData) : null;
    var v = 0, c = 0;
    for (var j = 0; j <= n; j++) {
      final lat = pi * (.5 - j / n), cl0 = cos(lat), sl = sin(lat);
      for (var i = 0; i <= m; i++, v++) {
        final lon = 2 * pi * (i % m / m - .5);
        xy[v * 2] = i / m * _wide;
        xy[v * 2 + 1] = j / n * _high;
        final (r, g, b) = _surface(lat * 180 / pi, lon * 180 / pi, cl0 * sin(lon), sl, cl0 * cos(lon), land);
        cl[v] = 0xFF000000 | (_unit(r) * 255).round() << 16 | (_unit(g) * 255).round() << 8 | (_unit(b) * 255).round();
        if (i == m || j == n) continue;
        ix.setAll(c, [v, v + 1, v + m + 1, v + 1, v + m + 2, v + m + 1]);
        c += 6;
      }
    }
    canvas.drawVertices(ui.Vertices.raw(ui.VertexMode.triangles, xy, colors: cl, indices: ix), ui.BlendMode.modulate, Paint()
      ..color = const Color(0xFFFFFFFF)
      ..blendMode = ui.BlendMode.srcIn);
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
        final dx = lon / 15, dy = (lat + 22) / 8.5, d = sqrt(dx * dx + dy * dy);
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

  static const _most = 5200;
  final _xy = Float32List(_most * 2), _st = Float32List(_most * 2), _cl = Int32List(_most), _ix = Uint16List(_most * 6);
  int _points = 0, _corners = 0;

  void _point(double x, double y, double u, double v, double alpha, _Rgb c) {
    _xy[_points * 2] = x;
    _xy[_points * 2 + 1] = y;
    _st[_points * 2] = u;
    _st[_points * 2 + 1] = v;
    _cl[_points++] = (_unit(alpha) * 255).round() << 24 | (_unit(c.$1) * 255).round() << 16 | (_unit(c.$2) * 255).round() << 8 | (_unit(c.$3) * 255).round();
  }

  void _quad(int a, int b, int c, int d) {
    _ix[_corners++] = a;
    _ix[_corners++] = b;
    _ix[_corners++] = c;
    _ix[_corners++] = b;
    _ix[_corners++] = d;
    _ix[_corners++] = c;
  }

  void _flush(Canvas canvas, ui.ImageShader? shader, int times, [ui.BlendMode mode = ui.BlendMode.srcOver]) {
    if (_corners > 0) {
      final v = ui.Vertices.raw(ui.VertexMode.triangles, Float32List.sublistView(_xy, 0, _points * 2),
          textureCoordinates: Float32List.sublistView(_st, 0, _points * 2), colors: Int32List.sublistView(_cl, 0, _points), indices: Uint16List.sublistView(_ix, 0, _corners));
      final paint = Paint()
        ..color = const Color(0xFFFFFFFF)
        ..shader = shader
        ..blendMode = mode;
      for (var i = 0; i < times; i++) {
        canvas.drawVertices(v, ui.BlendMode.modulate, paint);
      }
      v.dispose();
    }
    _points = _corners = 0;
  }

  static void _glow(Canvas canvas, Offset at, double r, Color color, List<(double, double)> steps, [ui.BlendMode mode = ui.BlendMode.plus]) => canvas.drawCircle(
      at, r, Paint()
        ..blendMode = mode
        ..shader = ui.Gradient.radial(at, r, [for (final (_, a) in steps) color.withValues(alpha: _unit(a))], [for (final (k, _) in steps) k]));

  /// Draws it with its middle [at] some place, [t] seconds on. [zoom] makes it
  /// larger, [shown] is how much of it there is.
  void paint(Canvas canvas, Offset at, ui.Image atlas, List<Rect> rects, double font, double t, {double zoom = 1, double shown = 1}) {
    if (shown <= 0) return;
    final r = radius * zoom;
    if (world == World.hole) return _paintHole(canvas, at, r, t, shown);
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
      _flames(canvas, at, r, atlas, rects, font, t, shown);
    } else {
      // The air glows where the light falls.
      final sun = at + Offset(_lx, _ly) * r * .12;
      _glow(canvas, sun, r * 1.5, air, [(0, 0), (.58, 0), (.66, .34 * shown), (.78, .09 * shown), (1, 0)]);
    }
    if (_band != null) _paintRing(canvas, at, r, t, shown, front: false);
    // Hides what is behind it.
    canvas.drawCircle(at, r * .985, Paint()..color = (bright ? const Color(0xFF5A1C02) : const Color(0xFF07030C)).withValues(alpha: .82 * shown));

    final (roll, tilt, facing) = _stance;
    final spin = -facing * pi / 180 + t * _speed, ct = cos(tilt), st = sin(tilt), cr = cos(roll), sr = sin(roll);
    const m = 72, n = 36;
    for (var j = 0; j <= n; j++) {
      final lat = pi * (.5 - j / n), cl = cos(lat), sl = sin(lat);
      for (var i = 0; i <= m; i++) {
        final lon = 2 * pi * (i / m - .5) + spin, x0 = cl * sin(lon), z0 = cl * cos(lon);
        // Turned towards the viewer, then to the side.
        final y1 = -sl * ct + z0 * st, z = z0 * ct + sl * st, x = x0 * cr - y1 * sr, y = x0 * sr + y1 * cr;
        final d = x * _lx + y * _ly + z * _lz;
        final double light = bright ? .72 + .28 * z : .06 + 1.12 * _soft(-.22, .74, d);
        final shade = world == World.saturn ? _ringShade(x, y, z, ct, st, cr, sr) : 1.0, k = light * shade;
        final alpha = shown * _soft(-.01, .2, z) * min(1, .2 + light * 2.4);
        // Where it turns away the air shines through.
        final rim = bright ? 0.0 : .5 * pow(1 - max(0, z), 3) * _unit(d + .25);
        _point(at.dx + x * r, at.dy + y * r, i / m * _wide, j / n * _high, alpha, (k + rim * air.r, k + rim * air.g, k + rim * air.b));
      }
    }
    for (var j = 0; j < n; j++) {
      for (var i = 0; i < m; i++) {
        final a = j * (m + 1) + i;
        if (_cl[a] >>> 24 == 0 && _cl[a + 1] >>> 24 == 0 && _cl[a + m + 1] >>> 24 == 0 && _cl[a + m + 2] >>> 24 == 0) continue;
        _quad(a, a + 1, a + m + 1, a + m + 2);
      }
    }
    _flush(canvas, _skinShader, 2);
    if (_band != null) _paintRing(canvas, at, r, t, shown, front: true);
  }

  // The rings of Saturn and Uranus, and the disc round a black hole.
  static const _rows = 12, _rowHigh = 36;

  /// The shadow the rings cast on the planet.
  double _ringShade(double x, double y, double z, double ct, double st, double cr, double sr) {
    // In the planet's own directions, where the rings lie flat.
    (double, double, double) own(double x, double y, double z) {
      final a = x * cr + y * sr, b = y * cr - x * sr;
      return (a, b * ct - z * st, b * st + z * ct);
    }

    final (px, py, pz) = own(x, y, z);
    final (lx, ly, lz) = own(_lx, _ly, _lz);
    final k = -py / ly;
    if (k <= 0) return 1;
    final far = sqrt(pow(px + lx * k, 2) + pow(pz + lz * k, 2));
    return 1 - .6 * _soft(1.22, 1.34, far) * _soft(2.3, 2.2, far) * (1 - _soft(1.92, 1.95, far) * _soft(2.05, 2.02, far));
  }

  void _paintRing(Canvas canvas, Offset at, double r, double t, double shown, {required bool front}) {
    final (roll, tilt, _) = _stance;
    final ct = cos(tilt), st = sin(tilt), cr = cos(roll), sr = sin(roll), saturn = world == World.saturn;
    final rows = saturn ? _rows : 2, from = saturn ? 1.24 : 1.72, to = saturn ? 2.3 : 1.86;
    const m = 90;
    for (var j = 0; j < rows; j++) {
      final near = from + (to - from) * j / rows, far = from + (to - from) * (j + 1) / rows, mid = (near + far) / 2;
      // The gap between the two great rings.
      final strength = !saturn ? .75 : mid > 1.93 && mid < 2.03 ? .05 : mid < 1.5 ? .5 + .5 * (mid - 1.24) / .26 : 1.0;
      final ink = saturn ? _mix(_rgb(0xFFB99B6B), _rgb(0xFFFFF0CF), _soft(1.3, 1.75, mid) * (1 - .35 * _soft(2.03, 2.3, mid))) : _rgb(0xFFD8FBFF);
      final round = max(1, (2 * pi * mid / (far - near) * _rowHigh / _wide).round()), flow = t * .22 * pow(mid, -1.5) / (2 * pi) * round;
      for (var i = 0; i <= m; i++) {
        final a = 2 * pi * i / m;
        for (final (e, v) in [(near, j * _rowHigh + .5), (far, (j + 1) * _rowHigh - .5)]) {
          final x0 = e * sin(a), z0 = e * cos(a), y1 = z0 * st, z = z0 * ct, x = x0 * cr - y1 * sr, y = x0 * sr + y1 * cr;
          // In the shadow of the planet.
          final along = x * _lx + y * _ly + z * _lz, side = sqrt(max(0, x * x + y * y + z * z - along * along));
          final dark = along < 0 ? .12 + .88 * _soft(.94, 1.04, side) : 1.0;
          _point(at.dx + x * r, at.dy + y * r, (i / m * round - flow % round) * _wide, v, shown * strength, (ink.$1 * dark, ink.$2 * dark, ink.$3 * dark));
        }
      }
      for (var i = 0; i < m; i++) {
        final z = cos(2 * pi * (i + .5) / m);
        if ((z > 0) != front) continue;
        final b = j * (m + 1) * 2 + i * 2;
        _quad(b, b + 1, b + 2, b + 3);
      }
    }
    _flush(canvas, _bandShader, 2);
  }

  /// Words that shoot up all round the sun.
  void _flames(Canvas canvas, Offset at, double r, ui.Image atlas, List<Rect> rects, double font, double t, double shown) {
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

  /// A disc of words round a hole whose pull bends the light: what is behind it is
  /// seen over and under it.
  void _paintHole(Canvas canvas, Offset at, double r, double t, double shown) {
    final k = r / _shadow, lift = (15 + 2.5 * sin(t * .23)) * pi / 180, roll = -.2 + .03 * sin(t * .17), cr = cos(roll), sr = sin(roll), up = sin(lift), ahead = cos(lift);
    const m = 120;
    _glow(canvas, at, r * 4.1, const Color(0xFFFF8A3C), [(0, .42 * shown), (.25, .34 * shown), (.5, .11 * shown), (1, 0)]);

    void disc({required bool front, bool haze = false}) {
      for (var j = 0; j < _rows; j++) {
        double edge(int j) => _inner + (_outer - _inner) * pow(j / _rows, 1.35);
        final near = edge(j), far = edge(j + 1), mid = (near + far) / 2, out = (mid - _inner) / (_outer - _inner);
        final ink = out < .3 ? _mix(_rgb(0xFFFFF8E6), _rgb(0xFFFFC766), out / .3) : _mix(_rgb(0xFFFFC766), _rgb(0xFFD8431A), (out - .3) / .7);
        final round = max(1, (2 * pi * mid / (far - near) * _rowHigh / _wide).round());
        // The nearer, the faster.
        final flow = t * 1.9 * pow(mid, -1.5) / (2 * pi) * round * 3, wind = .46 * sqrt(_inner / mid);
        for (var i = 0; i <= m; i++) {
          final a = 2 * pi * i / m, sa = sin(a), ca = cos(a);
          // How its light is bent on the way to the viewer (Beloborodov 2002).
          final towards = ca * ahead;
          // Written so that it stands upright where it arches over the hole.
          for (final (e, v) in [(near, (j + 1) * _rowHigh - .5), (far, j * _rowHigh + .5)]) {
            final leaves = 1 - (1 - towards) * (1 - 1 / e), b = e * sqrt(max(0, 1 - leaves * leaves)) / sqrt(1 - 1 / e);
            // Across the line of sight.
            final x0 = sa, y0 = ca * up, long = max(1e-6, sqrt(x0 * x0 + y0 * y0)), x1 = x0 / long * b, y1 = y0 / long * b;
            // The side that comes towards us is brighter.
            final boost = pow(1 / (1 + wind * sa * ahead), 2.6).toDouble(), glow = min(1.7, .8 * boost);
            _point(at.dx + (x1 * cr - y1 * sr) * k, at.dy + (x1 * sr + y1 * cr) * k, (flow % round - i / m * round) * _wide, v,
                shown * min(1, glow * 1.25) * _soft(1.02, .6, out) * (haze ? .34 : 1), haze ? (ink.$1, ink.$2 * .55, ink.$3 * .24) : _mix((ink.$1 * min(1, glow * 1.3), ink.$2 * min(1, glow * 1.2), ink.$3 * min(1, glow * 1.1)), (1, 1, 1), _unit(glow - 1) * .8));
          }
        }
        for (var i = 0; i < m; i++) {
          if ((cos(2 * pi * (i + .5) / m) > 0) != front) continue;
          final b = j * (m + 1) * 2 + i * 2;
          _quad(b, b + 1, b + 2, b + 3);
        }
      }
      _flush(canvas, haze ? null : _bandShader, haze ? 1 : 2, haze ? ui.BlendMode.plus : ui.BlendMode.srcOver);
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
    _flush(canvas, _bandShader, 2);
    disc(front: true, haze: true);
    disc(front: true);
  }
}
