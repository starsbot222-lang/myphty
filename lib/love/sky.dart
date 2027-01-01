import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'star_data.dart';
import 'typesetter.dart';

const _deg = pi / 180;

/// Tashkent. From the rest of the country the sky looks all but the same.
const _latitude = 41.3 * _deg, _longitude = 69.25;

/// Where the sun is along the ecliptic, and the moon along and above it, in
/// degrees, some [days] after noon of 1 January 2000 in Greenwich. Good to about
/// a third of a degree.
(double sun, double moon, double above) sunAndMoon(double days) {
  final c = days / 36525;
  double wave(double high, double from, double speed) => high * sin((from + speed * c) * _deg);
  final g = (357.528 + .9856003 * days) * _deg;
  final sun = 280.460 + .9856474 * days + 1.915 * sin(g) + .020 * sin(2 * g);
  final moon = 218.32 + 481267.881 * c + wave(6.29, 135, 477198.87) - wave(1.27, 259.3, -413335.36) + wave(.66, 235.7, 890534.22) + //
      wave(.21, 269.9, 954397.74) - wave(.19, 357.5, 35999.05) - wave(.11, 186.5, 966404.03);
  final above = wave(5.13, 93.3, 483202.02) + wave(.28, 228.2, 960400.89) - wave(.28, 318.3, 6003.15) - wave(.17, 217.6, -407332.21);
  // The stars are given as they stood in 2000, and the ecliptic is counted from a
  // point that moves among them.
  final moved = 3.8246e-5 * days;
  return ((sun - moved) % 360, (moon - moved) % 360, above);
}

/// Which way something is, 1 long, among the stars.
typedef _Ray = (double, double, double);

_Ray _ecliptic(double along, double above) {
  const tilt = 23.4393 * _deg;
  final a = along * _deg, b = above * _deg, y = cos(b) * sin(a), z = sin(b);
  return (cos(b) * cos(a), y * cos(tilt) - z * sin(tilt), y * sin(tilt) + z * cos(tilt));
}

/// A word of a constellation or of the Milky Way, in pixels from the middle.
class SkyWord extends Slot {
  /// On the line between two corners, [_along] of the way.
  SkyWord._line(super.phrase, super.x, super.y, super.size, super.part, this._from, this._to, this._along, this._at, this._long) : _ray = null;

  /// In the Milky Way.
  SkyWord._milk(super.phrase, super.x, super.y, super.size, super.part, this._ray, this._at, {super.turn, super.tone})
      : _from = -1, _to = -1, _along = 0, _long = 1;

  final int _from, _to;
  final double _along, _long; // the line's length as it was laid
  final _Ray? _ray;

  /// When it starts to appear, in seconds.
  final double _at;

  /// Whether it is part of a constellation.
  bool get drawn => _ray == null;

  /// Where it is now, set by [Sky.move].
  double nowX = 0, nowY = 0, nowTurn = 0, nowSize = 0, seen = 0;
}

/// The sky over Uzbekistan in the night after some day: the stars where they
/// were, the moon as full as it was, and constellations of words.
class Sky {
  /// Seen on a screen of [size] with its middle at [centre], measured from the
  /// top left. Leaves [_text] at the bottom for what is written there.
  Sky(DateTime day, this.size, this.centre) {
    _read();
    final deg = min(max(size.width / 50, size.height / 105), size.height / 88);
    _k = deg / _deg;
    moonSize = deg * 4.6;
    _night(day);
    _choose();
  }

  final Size size;
  final Offset centre;

  static const _text = 225.0;

  /// Pixels to a radian in the middle.
  late final double _k;
  late final double moonSize;

  /// When the brightest star takes the name.
  static const named = 4.4;

  // The stars and the corners of the constellations, as rays.
  static Float64List? _stars, _corners;
  static late final Float32List _mags;
  static late final Int32List _inks;

  /// Lines by their first corner, the second being the next one; and how well
  /// known a constellation each is of.
  static final _lines = <(int, int)>[];

  static void _read() {
    if (_stars != null) return;
    _Ray ray(ByteData from, int i) {
      final a = from.getUint16(i) / 65536 * 2 * pi, d = (from.getUint16(i + 2) / 65535 - .5) * pi;
      return (cos(d) * cos(a), cos(d) * sin(a), sin(d));
    }

    final sky = ByteData.sublistView(base64Decode(starData)), n = sky.lengthInBytes ~/ 6;
    final stars = Float64List(n * 3);
    _mags = Float32List(n);
    _inks = Int32List(n);
    for (var i = 0; i < n; i++) {
      final (x, y, z) = ray(sky, i * 6);
      stars.setAll(i * 3, [x, y, z]);
      _mags[i] = sky.getUint8(i * 6 + 4) / 30 - 2;
      _inks[i] = _glow(sky.getUint8(i * 6 + 5) / 100 - .5).toARGB32() & 0xFFFFFF;
    }
    final text = ByteData.sublistView(base64Decode(lineData)), corners = <double>[];
    for (var i = 0; i < text.lengthInBytes;) {
      final head = text.getUint8(i++), many = head & 63;
      for (var j = 0; j < many; j++, i += 4) {
        if (j > 0) _lines.add((corners.length ~/ 3 - 1, head >> 6));
        final (x, y, z) = ray(text, i);
        corners.addAll([x, y, z]);
      }
    }
    _corners = Float64List.fromList(corners);
    _stars = stars;
  }

  /// Hot stars are bluish, cool ones reddish.
  static Color _glow(double hue) => hue < .4
      ? Color.lerp(const Color(0xFFA9C4FF), const Color(0xFFFFFFFF), ((hue + .2) / .6).clamp(0, 1))!
      : Color.lerp(const Color(0xFFFFFFFF), const Color(0xFFFFB27A), ((hue - .4) / 1.3).clamp(0, 1))!;

  /// How far the earth has turned, as an angle among the stars.
  double _turned = 0;

  /// Where the moon is, and where the sun from there; how much of it is lit, 0..1.
  _Ray? _moon;
  _Ray _sun = (1, 0, 0);
  double lit = 0;
  double _apart = 0;

  /// Picks an hour at which the moon is up, if there is one.
  void _night(DateTime day) {
    final noon = DateTime.utc(day.year, day.month, day.day).difference(DateTime.utc(2000)).inDays - .5;
    for (final hour in const [22, 23, 24, 21, 25, 26, 27, 28, 22]) {
      // By the sun, whatever the clocks said in that year.
      final days = noon + (hour - _longitude / 15) / 24;
      final (sun, along, above) = sunAndMoon(days);
      _turned = (280.46062 + 360.98561227 * days + _longitude) % 360 * _deg;
      _moon = _ecliptic(along, above);
      _sun = _ecliptic(sun, 0);
      _apart = acos((_moon!.$1 * _sun.$1 + _moon!.$2 * _sun.$2 + _moon!.$3 * _sun.$3).clamp(-1, 1));
      lit = (1 - cos(_apart)) / 2;
      _look(0, 0);
      _see(_moon!.$1, _moon!.$2, _moon!.$3);
      if (lit > .03 && _high > .27 && _high < .96) return;
    }
    _moon = null;
  }

  // Looking up: rows for what is right, above and ahead, and for the zenith.
  final _m = Float64List(12);

  /// Where the last ray seen is, and the sine of its height over the horizon.
  double _x = 0, _y = 0, _high = 0;

  /// Turns the camera [az] from north by east, and [alt] up. [late] is how much
  /// further the earth has turned.
  void _look(double az, double alt, [double late = 0]) {
    final ct = cos(_turned + late), st = sin(_turned + late), sp = sin(_latitude), cp = cos(_latitude);
    final ca = cos(az), sa = sin(az), ch = cos(alt), sh = sin(alt);
    for (var i = 0; i < 3; i++) {
      final east = i == 0 ? -st : i == 1 ? ct : 0.0;
      final north = i == 0 ? -sp * ct : i == 1 ? -sp * st : cp;
      final up = i == 0 ? cp * ct : i == 1 ? cp * st : sp;
      _m[i] = ca * east - sa * north;
      _m[3 + i] = -sa * sh * east - ca * sh * north + ch * up;
      _m[6 + i] = sa * ch * east + ca * ch * north + sh * up;
      _m[9 + i] = up;
    }
  }

  void _see(double x, double y, double z) {
    final ahead = _m[6] * x + _m[7] * y + _m[8] * z, k = 2 * _k / max(.15, 1 + ahead);
    _x = (_m[0] * x + _m[1] * y + _m[2] * z) * k;
    _y = -(_m[3] * x + _m[4] * y + _m[5] * z) * k;
    _high = _m[9] * x + _m[10] * y + _m[11] * z;
  }

  /// What is not covered by text, measured from the middle.
  Rect get _clear => Rect.fromLTRB(-centre.dx, -centre.dy, size.width - centre.dx, size.height - centre.dy - _text);

  /// Where the moon is seen, if it is up.
  Offset? _moonSeen() {
    final moon = _moon;
    if (moon == null) return null;
    _see(moon.$1, moon.$2, moon.$3);
    return Offset(_x, _y);
  }

  /// Whether the ray last seen is hidden by the [moon].
  bool _behind(Offset? moon) => moon != null && (Offset(_x, _y) - moon).distanceSquared < moonSize * moonSize * 1.3;

  double _az = 0, _alt = 0;

  /// The star that takes the name: the brightest in sight.
  int star = 0;

  /// The stars that are not behind the text or below the horizon, as they stand
  /// once the camera rests: where, and how bright (the less the brighter).
  @visibleForTesting
  List<(int, Offset, double)> get inSight {
    _look(_az, _alt);
    final out = <(int, Offset, double)>[], moon = _moonSeen();
    for (var i = 0; i < _mags.length; i++) {
      _see(_stars![i * 3], _stars![i * 3 + 1], _stars![i * 3 + 2]);
      if (_high > .05 && _clear.contains(Offset(_x, _y)) && !_behind(moon)) out.add((i, Offset(_x, _y), _mags[i]));
    }
    return out;
  }

  /// Where the moon and the name are, if they are, after [pose].
  @visibleForTesting
  (Offset?, Rect) get places => (_moon == null ? null : _moonAt, _room);

  /// Looks where the moon and the most beautiful constellations are.
  void _choose() {
    final clear = _clear, calm = Rect.fromLTRB(clear.left + 46, clear.top + 92, clear.right - 46, clear.bottom - 44);
    final xs = Float64List(_corners!.length ~/ 3), ys = Float64List(xs.length);
    var best = double.negativeInfinity;
    for (var az = 0; az < 360; az += 15) {
      for (final alt in const [42, 52, 62]) {
        _look(az * _deg, alt * _deg);
        var score = 0.0;
        for (var i = 0; i < xs.length; i++) {
          _see(_corners![i * 3], _corners![i * 3 + 1], _corners![i * 3 + 2]);
          xs[i] = _high > .1 ? _x : double.infinity;
          ys[i] = _y;
        }
        for (final (i, rank) in _lines) {
          if (clear.contains(Offset(xs[i], ys[i])) && clear.contains(Offset(xs[i + 1], ys[i + 1]))) score += rank == 1 ? 1 : .4;
        }
        final moon = _moonSeen();
        if (moon != null && calm.deflate(moonSize * .5).contains(moon)) score += 60;
        var first = true;
        for (var i = 0; _mags[i] < 2.2; i++) {
          _see(_stars![i * 3], _stars![i * 3 + 1], _stars![i * 3 + 2]);
          if (_high < .05 || !clear.inflate(12).contains(Offset(_x, _y)) || _behind(moon)) continue;
          final well = _high > .12 && calm.contains(Offset(_x, _y));
          if (well) score += (2.8 - _mags[i]) * 1.5;
          // The name goes to the brightest, which must not stand at the edge.
          if (first && !well) score -= 90;
          first = false;
        }
        if (score <= best) continue;
        best = score;
        _az = az * _deg;
        _alt = alt * _deg;
      }
    }
    _look(_az, _alt);
    final moon = _moonSeen();
    for (star = 0; star < _mags.length - 1; star++) {
      _see(_stars![star * 3], _stars![star * 3 + 1], _stars![star * 3 + 2]);
      if (_high > .12 && calm.contains(Offset(_x, _y)) && !_behind(moon)) break;
    }
  }

  List<SkyWord>? words;
  var _moonWords = const <Slot>[];
  TextPainter? _name;

  /// Lays the words, [widths] being as for a [Typesetter], and the [name] of the
  /// brightest star.
  void lay(Typesetter t, String name, TextStyle style) {
    _look(_az, _alt);
    final out = <SkyWord>[], rnd = Random(4), near = Rect.fromLTRB(-centre.dx, -centre.dy, size.width - centre.dx, size.height - centre.dy).inflate(50);
    final high = (_k * _deg * 1.06).clamp(7.6, 11.0);
    (Offset, double) corner(int i) {
      _see(_corners![i * 3], _corners![i * 3 + 1], _corners![i * 3 + 2]);
      return (Offset(_x, _y), _high);
    }

    for (final (i, _) in _lines) {
      var from = i, to = i + 1;
      var (a, up) = corner(from);
      var (b, up2) = corner(to);
      if (min(up, up2) < .04 || !near.contains(a) || !near.contains(b)) continue;
      // Written from left to right, and the nearer to the middle the earlier.
      if (b.dx < a.dx) (from, to, a, b) = (to, from, b, a);
      final long = (b - a).distance, gap = high * .7, at = 1.1 + 2.3 * min(1, ((a + b) / 2).distance / (size.longestSide * .5));
      if (long - 2 * gap < high) continue;
      for (final s in t.fill(Rect.fromLTWH(0, -.3 * high, long - 2 * gap, high * .6), high, (x, y) => true)) {
        final k = (gap + s.x) / long, p = Offset.lerp(a, b, k)!;
        out.add(SkyWord._line(s.phrase, p.dx, p.dy, s.size, Part.text, from, to, k, at + .7 * k, long));
      }
    }

    // The Milky Way, denser towards its middle.
    final milk = high * .78;
    for (var i = 0; i < 1700 && out.length < 900; i++) {
      final along = rnd.nextDouble() * 2 * pi, wide = (rnd.nextDouble() + rnd.nextDouble() + rnd.nextDouble() - 1.5) * 15 * _deg;
      if (rnd.nextDouble() > .62 + .38 * cos(along)) continue;
      final ray = _galactic(along, wide);
      _see(ray.$1, ray.$2, ray.$3);
      if (_high < .06 || !near.contains(Offset(_x, _y))) continue;
      final here = Offset(_x, _y), next = _galactic(along + .02, wide);
      _see(next.$1, next.$2, next.$3);
      var turn = atan2(_y - here.dy, _x - here.dx);
      if (turn > pi / 2) turn -= pi;
      if (turn <= -pi / 2) turn += pi;
      final k = rnd.nextDouble();
      out.add(SkyWord._milk(t.any(6), here.dx, here.dy, milk * (.7 + .5 * k), Part.text, ray, .2 + 2 * rnd.nextDouble(),
          turn: turn + (rnd.nextDouble() - .5) * .5, tone: k * (1 - (wide / (22 * _deg)).abs())));
    }
    words = out;

    if (_moon != null) {
      final r = moonSize;
      // Short words only, or it would not be round.
      final short = Map.of(t.widths)..removeWhere((_, wide) => wide > 4);
      final set = Typesetter(short.isEmpty ? t.widths : short, rnd, lead: t.lead);
      _moonWords = set.strew(Rect.fromCircle(center: Offset.zero, radius: r), high * .68, (x, y) => x * x + y * y < r * r, within: .86, crowd: .1, fine: true);
    }
    _name = TextPainter(text: TextSpan(text: name, style: style), textDirection: TextDirection.ltr, maxLines: 1)..layout();
    _see(_stars![star * 3], _stars![star * 3 + 1], _stars![star * 3 + 2]);
    final at = Offset(_x, _y);
    if (_moonSeen() case final moon?) {
      // Under the star, or wherever the moon is not.
      final away = at.dx < moon.dx ? -1.0 : 1.0;
      for (final way in [(1.0, 0.0), (-1.0, 0.0), (1.0, away), (-1.0, away), (1 + moonSize / 20, 0.0), (-1 - moonSize / 20, 0.0), (1 + moonSize / 10, 0.0)]) {
        _hung = way;
        if (!_hang(at).inflate(moonSize + 5).contains(moon)) break;
      }
    }
  }

  /// Where the name is from its star: under it (1 or more) or over it, and on its
  /// left (-1) or right, if not in the middle.
  (double, double) _hung = (1, 0);

  /// Where the name is if its star is [at] some place.
  Rect _hang(Offset at) {
    final name = _name!, wide = name.width / 2 + 14, x = at.dx + _hung.$2 * (wide + 4);
    return Rect.fromCenter(
        center: Offset(wide * 2 > size.width ? 0 : x.clamp(wide - centre.dx, size.width - centre.dx - wide), at.dy + _hung.$1 * 20 + _hung.$1.sign * name.height / 2),
        width: name.width, height: name.height);
  }

  void dispose() => _name?.dispose();

  /// A place counted along the Milky Way from its middle, and above it.
  static _Ray _galactic(double along, double above) {
    final x = cos(above) * cos(along), y = cos(above) * sin(along), z = sin(above);
    return (
      -.0548756 * x + .4941094 * y - .8676661 * z,
      -.8734371 * x - .4448296 * y - .1980764 * z,
      -.4838350 * x + .7469822 * y + .4559838 * z,
    );
  }

  static double _unit(double v) => v < 0 ? 0 : v > 1 ? 1 : v;
  static double _ease(double v) => v <= 0 ? 0 : v >= 1 ? 1 : v * v * (3 - 2 * v);

  late final _cx = Float64List(_corners!.length ~/ 3), _cy = Float64List(_corners!.length ~/ 3), _ch = Float64List(_corners!.length ~/ 3);
  Offset _starAt = Offset.zero, _moonAt = Offset.zero;
  double _calling = 0;

  /// Around the name, where other words make way.
  Rect _room = Rect.zero;

  /// To be called before [move] and [paint], [t] seconds after the words began to gather.
  void pose(double t) {
    // The camera looks up, and the earth goes on turning.
    _look(_az, _alt - 13 * _deg * (1 - _ease((t + 1) / 6)), (t - 5) * .45 * _deg);
    for (var i = 0; i < _cx.length; i++) {
      _see(_corners![i * 3], _corners![i * 3 + 1], _corners![i * 3 + 2]);
      _cx[i] = _x;
      _cy[i] = _y;
      _ch[i] = _high;
    }
    _see(_stars![star * 3], _stars![star * 3 + 1], _stars![star * 3 + 2]);
    _starAt = Offset(_x, _y);
    if (_moonSeen() case final moon?) _moonAt = moon;
    _calling = _ease((t - named) / .9);
    if (_name != null) _room = _hang(_starAt);
  }

  /// How well something can be seen: not through the mist over the horizon, nor
  /// where there is text.
  double _sight(double y, double high, double least) =>
      _unit((high - .03) / .13) * (least + (1 - least) * _unit((size.height - centre.dy - _text + 20 - y) / 70));

  /// Moves a word to where it is now.
  void move(SkyWord w, double t) {
    final double x, y, high;
    if (w._ray case (final a, final b, final c)?) {
      _see(a, b, c);
      (x, y, high) = (_x, _y, _high);
      w
        ..nowSize = w.size
        ..nowTurn = w.turn;
    } else {
      final ax = _cx[w._from], ay = _cy[w._from], dx = _cx[w._to] - ax, dy = _cy[w._to] - ay;
      x = ax + dx * w._along;
      y = ay + dy * w._along;
      high = min(_ch[w._from], _ch[w._to]);
      w
        ..nowSize = w.size * sqrt(dx * dx + dy * dy) / w._long
        ..nowTurn = atan2(dy, dx);
    }
    var seen = _unit((t - w._at) * 2) * _sight(y, high, .0);
    if (_moon != null) {
      final dx = x - _moonAt.dx, dy = y - _moonAt.dy;
      seen *= _unit((sqrt(dx * dx + dy * dy) - moonSize * 1.1) / 14);
    }
    if (_calling > 0 && (x - _room.center.dx).abs() < _room.width / 2 + 16 && (y - _room.center.dy).abs() < _room.height / 2 + 2) seen *= 1 - .92 * _calling;
    w
      ..nowX = x
      ..nowY = y
      ..seen = seen;
  }

  static const _most = 2200;
  final _tr = Float32List(_most * 4), _rc = Float32List(_most * 4), _cl = Int32List(_most);
  int _n = 0;

  void _put(Rect r, double scale, double angle, double x, double y, double alpha, int ink) {
    if (_n >= _most || alpha <= .004) return;
    final co = cos(angle) * scale, si = sin(angle) * scale, hw = r.width / 2, hh = r.height / 2, i = _n * 4;
    _tr[i] = co;
    _tr[i + 1] = si;
    _tr[i + 2] = x - co * hw + si * hh;
    _tr[i + 3] = y - si * hw - co * hh;
    _rc[i] = r.left;
    _rc[i + 1] = r.top;
    _rc[i + 2] = r.right;
    _rc[i + 3] = r.bottom;
    _cl[_n++] = (_unit(alpha) * 255).round() << 24 | ink;
  }

  static void _shine(Canvas canvas, Offset at, double r, Color color, double alpha) {
    if (alpha < .004) return;
    canvas.drawCircle(at, r, Paint()
      ..blendMode = BlendMode.plus
      ..shader = ui.Gradient.radial(at, r, [color.withValues(alpha: alpha), color.withValues(alpha: alpha * .28), color.withValues(alpha: 0)], const [0, .35, 1]));
  }

  /// Draws all but the constellations, [t] seconds after the words began to
  /// gather. Each phrase is found in [atlas] at its place in [rects], written
  /// [font] high, and a [dot]. [gone], 0..1, is how far it is gone again.
  void paint(Canvas canvas, Offset c, ui.Image atlas, List<Rect> rects, Rect dot, double font, double t, double gone) {
    _n = 0;
    final here = 1 - gone, away = 1 + .45 * gone * gone, wide = size.width, tall = size.height;
    final moon = c + _moonAt * away;
    for (var i = 0; i < _mags.length; i++) {
      // The brightest come out first.
      final shown = _unit((t - .1 - 1.7 * i / _mags.length) / .5) * here;
      if (shown <= 0) break;
      _see(_stars![i * 3], _stars![i * 3 + 1], _stars![i * 3 + 2]);
      if (_high < .03) continue;
      final x = c.dx + _x * away, y = c.dy + _y * away;
      if (x < -20 || y < -20 || x > wide + 20 || y > tall + 20) continue;
      final mag = _mags[i], dx = x - moon.dx, dy = y - moon.dy;
      if (_moon != null && dx * dx + dy * dy < moonSize * moonSize * 1.3) continue;
      final twinkle = .8 + .2 * sin(t * (1.6 + i % 5 * .5) + i * 1.7), alpha = shown * twinkle * _sight(_y, _high, .4);
      final r = (.62 + .5 * (4.9 - mag)).clamp(.62, 3.3) * (size.shortestSide < 600 ? 1 : 1.2);
      _put(dot, r / 11, 0, x, y, alpha * (.45 + .2 * (4.9 - mag)), _inks[i]);
      if (mag < 1.9) _shine(canvas, Offset(x, y), 7 + (2.6 - mag) * 5.5, Color(0xFF000000 | _inks[i]), alpha * .5);
    }

    if (_moon != null) {
      final shown = _ease((t - .5) / 1.6) * here;
      _shine(canvas, moon, moonSize * 3.6, const Color(0xFFFFEBC2), .4 * lit * shown);
      // Lit from where the sun is.
      final (mx, my, mz) = _moon!;
      final k = cos(_apart);
      final x = _sun.$1 - mx * k, y = _sun.$2 - my * k, z = _sun.$3 - mz * k, long = max(1e-6, sqrt(x * x + y * y + z * z)) * 20;
      _see(mx + x / long, my + y / long, mz + z / long);
      final to = Offset(_x, _y) - _moonAt, a = atan2(to.dy, to.dx), ca = cos(a), sa = sin(a);
      for (final s in _moonWords) {
        final u = s.x * ca + s.y * sa, v = s.y * ca - s.x * sa;
        final day = _unit((u - sqrt(max(0, moonSize * moonSize - v * v)) * k) / (moonSize * .16) + .5);
        // Its seas are a little darker.
        final sea = .5 + .5 * sin(s.x / moonSize * 4.1 + 1) * cos(s.y / moonSize * 3.7 - .6);
        final ink = Color.lerp(const Color(0xFFFFF8E4), const Color(0xFFE9CD94), sea)!.toARGB32() & 0xFFFFFF;
        for (var twice = 0; twice < 2; twice++) {
          _put(rects[s.phrase], s.size * away / font, 0, moon.dx + s.x * away, moon.dy + s.y * away, shown * (.1 + .9 * day) * (.55 + .45 * s.tone), ink);
        }
      }
    }

    // Now and then a star falls.
    const every = 3.3;
    final fall = t - 2.1, round = (fall / every).floor(), age = fall - round * every;
    if (fall > 0 && age < 1.15) {
      double some(int n) => (sin((round * 7.13 + n + _az) * 12.9898) * 43758.5453) % 1;
      final side = some(1) < .5 ? -1.0 : 1.0, way = Offset(-side * .86, .5), from = Offset(wide * (.5 + side * (.18 + .3 * some(2))), tall * (.1 + .16 * some(3)));
      final head = from + way * (min(wide, 560.0) * .95 * age), lean = atan2(way.dy * -side, .86);
      // One word after another, ever smaller and fainter.
      var back = 7.0;
      for (var j = 0; j < 5; j++) {
        final rect = rects[(j * 5 + round * 3 + 9) % rects.length], scale = (10.5 - j * 1.5) / font, half = (rect.width - .3 * font) * scale / 2;
        final p = head - way * (back += half);
        back += half + 2;
        _put(rect, scale, lean, p.dx, p.dy, here * _unit(age * 6) * _unit((1.15 - age) * 2.4) * (1 - j / 5) * .95, 0xFFF6DE);
      }
      _shine(canvas, head, 15, const Color(0xFFFFF6DE), .9 * here * _unit(age * 6) * _unit((1.15 - age) * 2.4));
    }

    canvas.drawRawAtlas(atlas, Float32List.sublistView(_tr, 0, _n * 4), Float32List.sublistView(_rc, 0, _n * 4), Int32List.sublistView(_cl, 0, _n), BlendMode.modulate, null,
        Paint()..filterQuality = FilterQuality.medium);
    if (_calling > 0) {
      _call(canvas, c, t - named, _calling * here, here, away);
    } else if (t > .2 && t < .5) {
      _call(canvas, c, 1, .006, .006, away); // unseen, as its first time takes long enough to stumble
    }
  }

  /// The brightest star flares up, with the name under it. [k] is how far it has.
  void _call(Canvas canvas, Offset c, double t, double k, double here, double away) {
    const gold = Color(0xFFFFE9B0);
    final at = c + _starAt * away, beat = 1 + .1 * sin(t * 2.6), long = 30 * k * beat;
    _shine(canvas, at, 58 * k * beat + 1, gold, .75 * k);
    if (t < 1.5) {
      canvas.drawCircle(at, 6 + 74 * _ease(t / 1.5), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = gold.withValues(alpha: .55 * (1 - _ease(t / 1.5)) * here));
    }
    for (final (x, y) in const [(1.0, 0.0), (0.0, 1.0)]) {
      final tip = Offset(x, y) * long, side = Offset(y, x) * 1.9;
      canvas.drawPath(Path()..addPolygon([at - tip, at - side, at + tip, at + side], true), Paint()..color = const Color(0xFFFFF7E2).withValues(alpha: .95 * k));
    }
    canvas.drawCircle(at, 3.4 * k * beat, Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: k));
    final name = _name;
    if (name == null) return;
    final box = _room.shift(c + _starAt * (away - 1));
    if (k < 1) canvas.saveLayer(box.inflate(8), Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: k));
    name.paint(canvas, box.topLeft);
    if (k < 1) canvas.restore();
  }
}
