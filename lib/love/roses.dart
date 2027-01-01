import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'flowers.dart';
import 'typesetter.dart';

/// How many roses there are in the great bouquet.
const rosesCount = 101;

/// The colour of the roses as a letter, an index into [tones], and maybe that of
/// the heart they make among them. Nothing if the text is neither.
String readRoses(String text) => RegExp(r'^[a-h]{1,2}$').hasMatch(text) ? text : '';

/// A word of the paper or the bow, in pixels from the middle of the screen.
class RoseWord extends Slot {
  RoseWord._(super.phrase, super.x, super.y, super.size, super.part, this._dx, this._dy, this.depth, this._at, Color ink, {super.turn, super.tone})
      : r = ink.r * 255, g = ink.g * 255, b = ink.b * 255;

  /// Where it is from what it unfolds from.
  final double _dx, _dy;
  final double depth, r, g, b;

  /// When it starts to appear, in seconds.
  final double _at;

  /// Where it is now, set by [Roses.move].
  double nowX = 0, nowY = 0, nowTurn = 0, nowSize = 0, seen = 0;
}

/// A rose 1 in radius, seen from above: words that wind out of its middle,
/// petal after petal. They are cut into slices, each turned a little further, so
/// that they follow the curve.
class _Coil {
  _Coil(Typesetter t, Random rnd) {
    var a = rnd.nextDouble() * 6, s = 0.0, petal = 0, upTo = 0.0, from = 0.0;
    final first = a;
    // How far out it is after so many turns.
    double radius(double a) => .1 + .9 * pow((a - first) / (2 * pi * _turns), .86);
    void leaf() {
      petal++;
      from = upTo;
      upTo = from + (1.25 + .75 * min(1, petal / 4)) * (.9 + .2 * rnd.nextDouble());
    }

    upTo = a;
    leaf();
    while (true) {
      final high = .15 + .12 * min(1, radius(a)), phrase = t.any(6.5), em = t.widths[phrase]! - .3, n = max(1, (em / .55).ceil()), wide = em / n;
      if (a - first + em * high / max(.2, radius(a)) > 2 * pi * _turns) {
        if (radius(a) > .93 || s > 12) break;
        s++;
        continue;
      }
      for (var j = 0; j < n; j++) {
        final k = ((a - from) / (upTo - from)).clamp(0.0, 1.0), base = radius(a);
        // Each petal bulges, and comes out from under the one before.
        final r = base * (.93 + .13 * sin(pi * k)), slope = base * .13 * pi * cos(pi * k) / (upTo - from) + base * .09;
        x.add(cos(a) * r);
        y.add(sin(a) * r);
        turn.add(a + pi / 2 - atan2(slope, r));
        size.add(high);
        word.add(phrase);
        left.add(.15 + j * wide);
        span.add(wide);
        out.add(min(1, r));
        fold.add(.6 + .55 * sin(pi * min(1, k * 1.15)));
        a += wide * high * .96 / max(.14, r);
        if (a > upTo) leaf();
      }
      a += high * .3 / max(.14, radius(a));
    }
  }

  static const _turns = 3.7;
  final x = <double>[], y = <double>[], turn = <double>[], size = <double>[], left = <double>[], span = <double>[];

  /// How far out it is, and how much light falls on it.
  final out = <double>[], fold = <double>[];
  final word = <int>[];
  int get length => word.length;
}

/// A hundred and one roses in paper. One comes first, close up; then there are
/// ever more, while the camera draws back.
class Roses {
  Roses(this.colours, this.k);

  /// Leaves room for the text below.
  Roses.on(String colours, Size screen, double scale) : this(colours, min(min(screen.width * .485, 330), screen.height * .295 * scale) / 100);

  final String colours;

  /// Pixels to a hundredth of its half width.
  final double k;

  /// When the last rose has opened, and when all of it stands still.
  static const _more = 1.5, _length = 4.3, full = _more + _length + .9, done = full + 1;
  static double _opens(int i) => i == 0 ? .25 : _more + _length * sqrt(i / (rosesCount - 1));

  /// How many roses have opened [t] seconds after the words began to gather.
  static int countAt(double t) {
    final k = (t - _more - .2) / _length;
    return k <= 0 ? 1 : min(rosesCount, 1 + (k * k * (rosesCount - 1)).floor());
  }

  static const _wide = 86.0, _mid = Offset(0, -32), _tie = Offset(0, 90);

  /// The middle of a rose, seen on a dome; and how much it faces the viewer.
  static (Offset, double) _place(int i) {
    const far = .5; // how much the outermost do
    final z = 1 - (1 - far) * i / (rosesCount - 1), r = sqrt(1 - z * z) / sqrt(1 - far * far) * _wide, a = i * 2.39996 - .6;
    return (Offset(cos(a) * r, sin(a) * r * .95) + _mid, z);
  }

  static bool _inHeart(Offset p) => inFlatHeart((p.dx - _mid.dx) / .6, (p.dy - _mid.dy - 1) / .6);

  Color get light => Color(tones[colours.codeUnitAt(0) - 97][1]);
  Offset get middle => _mid * k;
  double get reach => _wide * k;

  /// The paper and the bow.
  List<RoseWord>? words;
  var _coils = const <_Coil>[];
  final _inks = <Int32List>[];

  /// Lays the words, [widths] being as for a [Typesetter].
  void lay(Map<int, double> widths) {
    final t = Typesetter(widths, Random(5)), out = <RoseWord>[], base = tones[colours.codeUnitAt(0) - 97], other = tones[colours.codeUnitAt(colours.length - 1) - 97];
    // Words need not be as wide as the blank margin they carry.
    double long(int p) => widths[p]! - .3;
    Color shaded(Color c, double l) => l > 1 ? Color.lerp(c, const Color(0xFFFFFFFF), min(.6, (l - 1) * 1.1))! : Color.lerp(const Color(0xFF12000A), c, l)!;

    final rnd = Random(3);
    _coils = List.generate(7, (_) => _Coil(t, rnd));
    for (var i = 0; i < rosesCount; i++) {
      final (at, z) = _place(i);
      final tone = _inHeart(at) ? other : base, coil = _coils[i % _coils.length], spin = i * 2.1;
      final to = at - _mid, far = to.distance, nx = far == 0 ? 0.0 : to.dx / far, ny = far == 0 ? 0.0 : to.dy / far, side = sqrt(1 - z * z);
      // The dome is lit from the upper left.
      final dome = .84 + .36 * (-.45 * nx * side - .55 * ny * side + .72 * z);
      final deep = Color(tone[0]), full = Color(tone[1]), light = Color(tone[2]);
      final inks = Int32List(coil.length);
      for (var j = 0; j < coil.length; j++) {
        final a = atan2(coil.y[j], coil.x[j]) + spin, o = coil.out[j];
        final ink = o < .45 ? Color.lerp(deep, full, .35 + o * 1.45)! : Color.lerp(full, light, (o - .45) * .85 * coil.fold[j])!;
        inks[j] = shaded(ink, dome * coil.fold[j] * (1.06 + .16 * o * (-cos(a) * .6 - sin(a) * .8))).toARGB32() & 0xFFFFFF;
      }
      _inks.add(inks);
    }

    // The paper: pleats that fan out from the bow, and behind the roses all around.
    final paper = Color.lerp(pale(base), const Color(0xFFFFF3E2), .55)!, high = max(4.6, k * 2.7);
    void line(Offset from, double a, double near, double far, double tone, double at) {
      final dir = Offset(cos(a), sin(a));
      var r = near * k;
      while (true) {
        final p = t.any(6), l = long(p) * high * .97;
        if (r + l > far * k) break;
        final c = from * k + dir * (r + l / 2);
        r += l + high * .1;
        if ((c / k - _mid).distance < _wide - 1) continue; // behind the roses
        var turn = atan2(dir.dy, dir.dx);
        if (turn > pi / 2) turn -= pi;
        if (turn <= -pi / 2) turn += pi;
        out.add(RoseWord._(p, c.dx, c.dy, high, Part.plate, c.dx - _tie.dx * k, c.dy - _tie.dy * k, 0, at, shaded(paper, tone), turn: turn));
      }
    }

    for (var i = -17; i <= 17; i++) {
      // The outermost just touch the dome.
      final a = -pi / 2 + i * .0468, side = (i / 17).abs();
      line(_tie, a, 5 + 7 * (i % 3) / 2, 128 - 22 * side, .66 + .34 * (i.isEven ? 1 : 0) - .1 * side, 5.2 + .5 * side);
    }
    for (var i = -4; i <= 4; i++) {
      line(_tie, pi / 2 + i * .145, 9, 41 - 5.0 * i.abs(), .58 + .3 * (i.isEven ? 1 : 0), 5.4);
    }
    // Loosely strewn, with a scalloped rim and every other pleat in the shade.
    final rim = Rect.fromCircle(center: _mid * k, radius: (_wide + 20) * k);
    for (final s in t.strew(rim, high * .95, (x, y) {
      final dx = x / k - _mid.dx, dy = (y / k - _mid.dy) / .97, far = sqrt(dx * dx + dy * dy);
      if (far < _wide + 1 || far > _wide + 19) return false;
      final a = atan2(dx, -dy);
      return a.abs() < 2.35 && far < _wide + 11 + 5.5 * (sin(a * 11) * sin(a * 11)) - 5 * max(0, a.abs() - 1.7);
    }, within: .66, crowd: .05)) {
      final dx = s.x / k - _mid.dx, dy = s.y / k - _mid.dy, a = atan2(dx, -dy), fold = .5 + .5 * sin(a * 44);
      out.add(RoseWord._(s.phrase, s.x, s.y, s.size, Part.plate, dx * k * .22, dy * k * .22, 0, 5.4 + .5 * a.abs() / 2.4, shaded(paper, .6 + .42 * fold), tone: .5 + .5 * s.tone));
    }

    // The bow is golden, or in the colour of the heart.
    final satin = colours.length == 1 ? const [Color(0xFFFFB63A), Color(0xFFFFF3C9)] : [Color(other[1]), pale(other)];
    void bow(Rect area, bool Function(double x, double y) inside, double mix, double depth) {
      for (final s in t.strew(Rect.fromLTRB(area.left * k, area.top * k, area.right * k, area.bottom * k), high * .92, (x, y) => inside(x / k, y / k), within: .7, crowd: .06, fine: true)) {
        out.add(RoseWord._(s.phrase, s.x, s.y, s.size, Part.sealHeart, s.x - _tie.dx * k, s.y - _tie.dy * k, depth + s.tone, 6.3, Color.lerp(satin[0], satin[1], mix)!, tone: s.tone));
      }
    }

    for (final side in const [-1.0, 1.0]) {
      const cx = 21.0, cy = -6.0, lean = -.42;
      bow(Rect.fromLTRB(side < 0 ? -44 : 2, 68, side < 0 ? -2 : 44, 104), (x, y) {
        final u = x * side - cx, v = y - _tie.dy - cy, a = (u * cos(lean) + v * sin(lean)) / 20, b = (v * cos(lean) - u * sin(lean)) / 11, d = a * a + b * b;
        return d < 1 && (a - .1) * (a - .1) / .36 + b * b / .22 > 1;
      }, side < 0 ? .5 : .3, 20);
      bow(Rect.fromLTRB(side < 0 ? -26 : 0, 92, side < 0 ? 0 : 26, 128), (x, y) {
        final u = x * side, v = y - _tie.dy, middle = v * .42 + 1.5 * sin(v * .16);
        return v > 3 && v < 35 - (u - middle).abs() * 1.4 && (u - middle).abs() < 4 + v * .05;
      }, side < 0 ? .15 : .35, 19);
    }
    bow(const Rect.fromLTRB(-8, 82, 8, 98), (x, y) => x * x + (y - _tie.dy) * (y - _tie.dy) < 49, .8, 23);
    words = out;
  }

  static Color pale(List<int> tone) => Color(tone[2]);

  static double _ease(double v) => v <= 0 ? 0 : v >= 1 ? 1 : v * v * (3 - 2 * v);

  /// A little too far, and back.
  static double _spring(double v) => v <= 0 ? 0 : v >= 1 ? 1 : 1 + 2.3 * pow(v - 1, 3) + 1.3 * pow(v - 1, 2);

  double _zoom = 1, _gust = 0;

  /// To be called before [move], [t] seconds after the words began to gather.
  void pose(double t) {
    _zoom = 1 / (.25 + .75 * _ease((t - _more + .3) / (_length + 1.1)));
    _gust = sin(t * .8) + .4 * sin(t * 1.7);
  }

  double get zoom => _zoom;

  /// Moves a word to where it is now.
  void move(RoseWord w, double t) {
    final age = t - w._at;
    final open = _spring(age / .9), back = 1 - open;
    final x = w.x - w._dx * back, y = w.y - w._dy * back;
    w.seen = age <= 0 ? 0 : min(1, age * 2.6);
    // All of it sways, the more the higher.
    final wind = (110 * k - y) * .006 * _gust;
    w
      ..nowX = (x - _mid.dx * k) * _zoom + _mid.dx * k + wind
      ..nowY = (y - _mid.dy * k) * _zoom + _mid.dy * k
      ..nowSize = w.size * _zoom
      ..nowTurn = w.turn;
  }

  static const _most = 101 * 110;
  final _tr = Float32List(_most * 4), _rc = Float32List(_most * 4), _cl = Int32List(_most);

  /// Draws the roses [t] seconds after the words began to gather. Each phrase is
  /// found in [atlas] at its place in [rects], written [font] high. [gone], 0..1,
  /// is how far they are gone again.
  void paint(Canvas canvas, Offset c, Image atlas, List<Rect> rects, double font, double t, double gone) {
    var n = 0;
    for (var i = 0; i < _inks.length; i++) {
      final age = t - _opens(i);
      if (age <= 0) continue;
      final (at, z) = _place(i);
      // Each unwinds as it opens, and winds up again at the end.
      final open = _spring(age / 1.05) * (1 - gone * gone * .6), spin = i * 2.1 + (1 - open) * -2.4 + .05 * sin(t * .9 + i), cs = cos(spin), sn = sin(spin);
      final coil = _coils[i % _coils.length], inks = _inks[i], r = 10.6 * k * open * _zoom;
      final to = at - _mid, far = to.distance, nx = far == 0 ? 0.0 : to.dx / far, ny = far == 0 ? 0.0 : to.dy / far;
      final wind = (110 - at.dy) * k * .006 * _gust, x0 = c.dx + to.dx * k * _zoom + _mid.dx * k + wind, y0 = c.dy + to.dy * k * _zoom + _mid.dy * k;
      // Now and then a gleam runs over them.
      final d = (at.dx + at.dy * .6) / _wide - ((t - full) % 4.5) * 1.6 + 2.2, shine = t < full ? 0.0 : exp(-d * d * 5);
      final alpha = (min(1, age * 4) * (1 - gone) * 255 * (1 - .25 * shine)).toInt() << 24;
      for (var j = 0; j < coil.length && n < _most; j++) {
        var x = (coil.x[j] * cs - coil.y[j] * sn) * r, y = (coil.x[j] * sn + coil.y[j] * cs) * r;
        // Seen at an angle towards the rim of the dome.
        final flat = (x * nx + y * ny) * (z - 1);
        x += nx * flat;
        y += ny * flat;
        final a = coil.turn[j] + spin, sc = coil.size[j] * r / font, co = cos(a) * sc, si = sin(a) * sc, rect = rects[coil.word[j]];
        final wide = coil.span[j] * font, hw = wide / 2, hh = rect.height / 2, m = n * 4;
        _tr[m] = co;
        _tr[m + 1] = si;
        _tr[m + 2] = x0 + x - co * hw + si * hh;
        _tr[m + 3] = y0 + y - si * hw - co * hh;
        final left = rect.left + coil.left[j] * font;
        _rc[m] = left;
        _rc[m + 1] = rect.top;
        _rc[m + 2] = left + wide;
        _rc[m + 3] = rect.bottom;
        _cl[n++] = alpha | inks[j];
      }
    }
    if (n == 0) return;
    final tr = Float32List.sublistView(_tr, 0, n * 4), rc = Float32List.sublistView(_rc, 0, n * 4), cl = Int32List.sublistView(_cl, 0, n), paint = Paint()..filterQuality = FilterQuality.medium;
    // Twice, as tiny letters have hairlines that nearly vanish.
    canvas
      ..drawRawAtlas(atlas, tr, rc, cl, BlendMode.modulate, null, paint)
      ..drawRawAtlas(atlas, tr, rc, cl, BlendMode.modulate, null, paint);
  }
}
