import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'greeting.dart';

/// How finely a portrait is kept. One letter for each point says how light it is.
const portraitWide = 96, portraitHigh = 128;
const _points = portraitWide * portraitHigh;
const _digits = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';

/// The text if it makes a portrait, else nothing.
String readPortrait(String text) => text.length == _points && RegExp(r'^[\w-]+$').hasMatch(text) ? text : '';

/// A photo in memory, no larger than needed. It never leaves the phone.
class Photo {
  Photo(this.width, this.height, this._rgba);

  /// To be shown while it is being moved.
  Future<Image> get image {
    final done = Completer<Image>();
    decodeImageFromPixels(_rgba, width, height, PixelFormat.rgba8888, done.complete);
    return done.future;
  }

  final int width, height;
  final Uint8List _rgba;

  /// The widest piece with the shape of a portrait.
  double get widest => min(width.toDouble(), height * portraitWide / portraitHigh);

  /// Where a face most likely is.
  Crop get whole => Crop(width / 2, max(widest * .5 * portraitHigh / portraitWide, height * .42), widest).within(this);
}

/// The piece of a photo that becomes the portrait: its middle and width there.
class Crop {
  const Crop(this.x, this.y, this.wide);
  final double x, y, wide;
  double get high => wide * portraitHigh / portraitWide;

  /// Moved and scaled to lie in the photo.
  Crop within(Photo p) {
    final double w = wide.clamp(min<double>(60, p.widest), p.widest), h = w * portraitHigh / portraitWide;
    return Crop(x.clamp(w / 2, p.width - w / 2), y.clamp(h / 2, max<double>(h / 2, p.height - h / 2)), w);
  }
}

/// Turns a piece of a photo into light and shade that particles can show: lit
/// evenly, rich in contrast, and if [alone], without what is behind the person.
String developPortrait(Photo photo, Crop crop, {bool alone = true, double light = 0}) {
  const w = portraitWide;
  final red = Float32List(_points), green = Float32List(_points), blue = Float32List(_points), luma = Float32List(_points);
  final scale = crop.wide / w, n = max(1, min(4, scale.round())), left = crop.x - crop.wide / 2, top = crop.y - crop.high / 2;
  for (var i = 0; i < _points; i++) {
    var r = 0, g = 0, b = 0;
    for (var j = 0; j < n * n; j++) {
      final x = (left + (i % w + (j % n + .5) / n) * scale).floor().clamp(0, photo.width - 1);
      final y = (top + (i ~/ w + (j ~/ n + .5) / n) * scale).floor().clamp(0, photo.height - 1);
      final at = (y * photo.width + x) * 4;
      r += photo._rgba[at];
      g += photo._rgba[at + 1];
      b += photo._rgba[at + 2];
    }
    red[i] = r / (n * n * 255);
    green[i] = g / (n * n * 255);
    blue[i] = b / (n * n * 255);
    luma[i] = .3 * red[i] + .59 * green[i] + .11 * blue[i];
  }
  final near = alone ? _person(red, green, blue) : (Float32List(_points)..fillRange(0, _points, 1));

  // The darkest and the lightest there is, above all in the middle.
  final counts = Float64List(256);
  var all = 0.0;
  for (var i = 0; i < _points; i++) {
    final weight = near[i] * (1.05 - min(1, _off(i, .34, .4)));
    counts[(luma[i] * 255).round().clamp(0, 255)] += weight;
    all += weight;
  }
  double level(double part) {
    var sum = 0.0;
    for (var i = 0; i < 256; i++) {
      sum += counts[i];
      if (sum >= all * part) return i / 255;
    }
    return 1;
  }

  final low = level(.03), high = max(low + .12, level(.985));
  final y = Float32List(_points);
  for (var i = 0; i < _points; i++) {
    y[i] = ((luma[i] - low) / (high - low)).clamp(-.1, 1.15);
  }
  // Less of the difference between whole sides, more of that between features.
  final wide = _blurred(y, 11, near), fine = _blurred(y, 2, near);
  final out = StringBuffer(), strength = exp(-light * .8);
  for (var i = 0; i < _points; i++) {
    var v = .5 + (wide[i] - .5) * .74 + (y[i] - wide[i]) * 1.28 + (y[i] - fine[i]) * .9;
    v = pow(v.clamp(0, 1), 1.12 * strength).toDouble();
    // Dark hair is still a little lighter than nothing at all.
    v = (.1 + .9 * v) * near[i] * _edge(i);
    out.write(_digits[(v * 63).round().clamp(0, 63)]);
  }
  return out.toString();
}

/// How far a point is from the middle of the face, 1 being the rim of an oval
/// of this size.
double _off(int i, double rx, double ry) {
  final x = ((i % portraitWide + .5) / portraitWide - .5) / rx, y = ((i ~/ portraitWide + .5) / portraitHigh - .45) / ry;
  return sqrt(x * x + y * y);
}

/// Fades towards the frame, so that it is not seen.
double _edge(int i) {
  final x = ((i % portraitWide + .5) / portraitWide * 2 - 1).abs(), y = (i ~/ portraitWide + .5) / portraitHigh;
  final side = _smooth((1 - x) / .3), top = _smooth(y / .1), foot = _smooth((1 - y) / .22);
  return side * top * foot;
}

double _smooth(double v) => v <= 0 ? 0 : v >= 1 ? 1 : v * v * (3 - 2 * v);

/// Averages over squares, three times, which comes close to a soft blur. Points
/// count by their [weight].
Float32List _blurred(Float32List from, int r, [Float32List? weight]) {
  const w = portraitWide, h = portraitHigh;
  var v = Float32List(_points), k = Float32List(_points);
  for (var i = 0; i < _points; i++) {
    k[i] = weight == null ? 1 : weight[i] + .002;
    v[i] = from[i] * k[i];
  }
  Float32List pass(Float32List a, int n, int m, int step, int next) {
    final out = Float32List(_points);
    for (var line = 0; line < m; line++) {
      final at = line * next;
      var sum = 0.0;
      for (var i = -r; i < n + r; i++) {
        if (i + r < n) sum += a[at + (i + r) * step];
        if (i - r - 1 >= 0) sum -= a[at + (i - r - 1) * step];
        if (i >= 0 && i < n) out[at + i * step] = sum;
      }
    }
    return out;
  }

  for (var n = 0; n < 3; n++) {
    v = pass(pass(v, w, h, 1, w), h, w, w, 1);
    k = pass(pass(k, w, h, 1, w), h, w, w, 1);
    // Keeps the numbers small.
    final most = (2 * r + 1) * (2 * r + 1);
    for (var i = 0; i < _points; i++) {
      v[i] /= most;
      k[i] /= most;
    }
  }
  for (var i = 0; i < _points; i++) {
    v[i] = k[i] > 1e-9 ? v[i] / k[i] : 0;
  }
  return v;
}

/// How surely each point belongs to the person, 0..1: by comparing its colour
/// with those along the sides and above, and with those in the middle.
Float32List _person(Float32List red, Float32List green, Float32List blue) {
  const w = portraitWide, h = portraitHigh, half = w ~/ 2;
  // Half as fine is enough, and lightness counts for less than colour.
  const n = half * (h ~/ 2);
  final a = Float32List(n), b = Float32List(n), c = Float32List(n);
  final behind = <int>[], person = <int>[];
  for (var i = 0; i < n; i++) {
    final x = i % half, y = i ~/ half;
    var r = 0.0, g = 0.0, bl = 0.0;
    for (final at in [(y * 2) * w + x * 2, (y * 2) * w + x * 2 + 1, (y * 2 + 1) * w + x * 2, (y * 2 + 1) * w + x * 2 + 1]) {
      r += red[at] / 4;
      g += green[at] / 4;
      bl += blue[at] / 4;
    }
    a[i] = (.3 * r + .59 * g + .11 * bl) * .8;
    b[i] = (r - g) * 1.5;
    c[i] = (g - bl) * 1.1;
    final u = (x + .5) / half, v = (y + .5) / (h ~/ 2);
    if (v < .07 || (u < .09 || u > .91) && v < .62) behind.add(i);
    final dx = (u - .5) / .2, dy = (v - .45) / .24;
    if (dx * dx + dy * dy < 1 || v > .84 && (u - .5).abs() < .2) person.add(i);
  }

  const kinds = 5;
  // The few colours that a set of points is made of, and how much each varies.
  (Float64List, Float64List) learn(List<int> of) {
    final mid = Float64List(kinds * 3), vary = Float64List(kinds), count = Float64List(kinds), sum = Float64List(kinds * 3), far = Float64List(kinds);
    final sorted = [...of]..sort((p, q) => a[p].compareTo(a[q]));
    for (var j = 0; j < kinds; j++) {
      final at = sorted[((j + .5) / kinds * sorted.length).floor()];
      mid[j * 3] = a[at];
      mid[j * 3 + 1] = b[at];
      mid[j * 3 + 2] = c[at];
    }
    for (var round = 0; round < 8; round++) {
      count.fillRange(0, kinds, 0);
      sum.fillRange(0, kinds * 3, 0);
      far.fillRange(0, kinds, 0);
      for (final i in of) {
        var best = 0, least = 1e9;
        for (var j = 0; j < kinds; j++) {
          final x = a[i] - mid[j * 3], y = b[i] - mid[j * 3 + 1], z = c[i] - mid[j * 3 + 2], d = x * x + y * y + z * z;
          if (d < least) {
            least = d;
            best = j;
          }
        }
        count[best]++;
        far[best] += least;
        sum[best * 3] += a[i];
        sum[best * 3 + 1] += b[i];
        sum[best * 3 + 2] += c[i];
      }
      for (var j = 0; j < kinds; j++) {
        if (count[j] == 0) continue;
        vary[j] = far[j] / count[j] + .0012;
        for (var k = 0; k < 3; k++) {
          mid[j * 3 + k] = sum[j * 3 + k] / count[j];
        }
      }
    }
    for (var j = 0; j < kinds; j++) {
      if (count[j] < of.length * .02) vary[j] = 0; // too few to go by
    }
    return (mid, vary);
  }

  final (bgMid, bgVary) = learn(behind);
  final (fgMid, fgVary) = learn(person);
  double unlike(int i, Float64List mid, Float64List vary) {
    var least = 40.0;
    for (var j = 0; j < kinds; j++) {
      if (vary[j] == 0) continue;
      final x = a[i] - mid[j * 3], y = b[i] - mid[j * 3 + 1], z = c[i] - mid[j * 3 + 2];
      least = min(least, (x * x + y * y + z * z) / vary[j] + 1.5 * log(vary[j] / .0012));
    }
    return least;
  }

  final sure = Float32List(n), now = Float32List(n);
  for (var i = 0; i < n; i++) {
    final u = (i % half + .5) / half - .5, v = (i ~/ half + .5) / (h ~/ 2);
    // A head, and shoulders that get wider towards the foot.
    final dx = u / .27, dy = (v - .43) / .34, head = 1 - sqrt(dx * dx + dy * dy);
    final body = v < .66 ? -1.0 : 1 - u.abs() / (.2 + 1.1 * (v - .66));
    final likely = max(head, body).clamp(-1.0, .75) * 4.6;
    now[i] = sure[i] = ((unlike(i, bgMid, bgVary) - unlike(i, fgMid, fgVary)) * .42).clamp(-3.4, 3.4) + likely;
  }
  // Neighbours go together.
  final soft = Float32List(n);
  for (var round = 0; round < 6; round++) {
    for (var i = 0; i < n; i++) {
      soft[i] = 2 / (1 + exp(-now[i])) - 1;
    }
    for (var i = 0; i < n; i++) {
      final x = i % half, y = i ~/ half;
      var sum = 0.0, count = 0;
      for (var dy = -2; dy <= 2; dy++) {
        for (var dx = -2; dx <= 2; dx++) {
          if (x + dx < 0 || y + dy < 0 || x + dx >= half || y + dy >= h ~/ 2) continue;
          sum += soft[i + dy * half + dx];
          count++;
        }
      }
      now[i] = sure[i] * .55 + 4.2 * sum / count;
    }
  }
  final out = Float32List(_points);
  for (var i = 0; i < _points; i++) {
    // In between the coarse points.
    final x = ((i % w) / 2 - .25).clamp(0.0, half - 1.001), y = ((i ~/ w) / 2 - .25).clamp(0.0, h / 2 - 1.001);
    final x0 = x.floor(), y0 = y.floor(), fx = x - x0, fy = y - y0, at = y0 * half + x0;
    final v = (now[at] * (1 - fx) + now[at + 1] * fx) * (1 - fy) + (now[at + half] * (1 - fx) + now[at + half + 1] * fx) * fy;
    out[i] = 1 / (1 + exp(-v * 1.3));
  }
  return _blurred(out, 1);
}

/// A portrait made of thousands of tiny particles, which come flying from all
/// around. In pixels from its middle.
class Particles {
  Particles(String tones, LovePalette palette, this.size) {
    _scatter(tones, palette);
  }

  /// Wider than a phone, as it fades out towards its sides.
  Particles.on(String tones, LovePalette palette, Size screen, double scale) : this(tones, palette, fitted(screen, scale));
  static Size fitted(Size screen, double scale) {
    final high = min(screen.height * .8, min(screen.width * 1.2, 760) * portraitHigh / portraitWide) * scale;
    return Size(high * portraitWide / portraitHigh, high);
  }

  final Size size;
  static const _most = 15000;

  /// When all have arrived, in seconds.
  static const gathered = 3.0;

  int length = 0;
  final _x = Float32List(_most), _y = Float32List(_most), _z = Float32List(_most);

  /// From how far each comes, when, and how large and bright it is.
  final _ox = Float32List(_most), _oy = Float32List(_most), _from = Float32List(_most), _dot = Float32List(_most), _shine = Float32List(_most);
  final _ink = Int32List(_most);
  final _tr = Float32List(_most * 4), _rc = Float32List(_most * 4), _cl = Int32List(_most);

  void _scatter(String tones, LovePalette palette) {
    final light = Float32List(_points);
    for (var i = 0; i < _points; i++) {
      light[i] = _digits.indexOf(tones[i]) / 63;
    }
    final relief = _blurred(light, 4), rnd = Random(11);
    // How many of the places in an even grid have a particle: more where it is light.
    double crowd(double v) => v < .03 ? 0 : min(1, 1.06 * pow(v, .72).toDouble());
    var sum = 0.0;
    for (final v in light) {
      sum += crowd(v);
    }
    // As fine as it may be.
    final columns = min(size.width / 2.05, sqrt(_most * .97 / max(1, sum)) * portraitWide).floor(), rows = columns * portraitHigh ~/ portraitWide;
    final gap = size.width / columns;
    var owed = Float32List(columns + 2), next = Float32List(columns + 2);
    for (var row = 0; row < rows && length < _most; row++) {
      // Whatever is rounded off is passed on to the neighbours, so that they are
      // spread evenly; there and back, or one would see stripes.
      final back = row.isOdd, step = back ? -1 : 1;
      for (var n = 0; n < columns && length < _most; n++) {
        final column = back ? columns - 1 - n : n;
        final u = (column + .5) / columns * portraitWide - .5, t = (row + .5) / rows * portraitHigh - .5;
        final v = _between(light, u, t), want = crowd(v) + owed[column + 1], there = want > .5 + .36 * (rnd.nextDouble() - .5);
        final left = want - (there ? 1 : 0);
        owed[column + 1 + step] += left * 7 / 16;
        next[column + 1 - step] += left * 3 / 16;
        next[column + 1] += left * 5 / 16;
        next[column + 1 + step] += left / 16;
        if (!there || v < .02) continue;
        final i = length++;
        final x = _x[i] = (column + .5 + .7 * (rnd.nextDouble() - .5)) * gap - size.width / 2;
        final y = _y[i] = (row + .5 + .7 * (rnd.nextDouble() - .5)) * gap - size.height / 2;
        // A face is round, and what is light lies nearer.
        final dx = x / (size.width * .36), dy = (y / size.height + .05) / .42;
        _z[i] = size.width * (.2 * sqrt(max(0, 1 - dx * dx - dy * dy)) + .1 * _between(relief, u, t));
        final a = rnd.nextDouble() * 2 * pi, far = size.width * (.35 + .9 * rnd.nextDouble());
        _ox[i] = x * .8 + cos(a) * far;
        _oy[i] = y * .5 + sin(a) * far;
        _from[i] = .9 * rnd.nextDouble() + .5 * min(1, sqrt(x * x + y * y) / size.width * 1.6);
        final own = rnd.nextDouble();
        _dot[i] = gap * (.62 + .5 * v) * (.8 + .4 * own) * (own > .985 ? 1.5 : 1);
        _shine[i] = (.34 + .66 * pow(v, .8)) * (.86 + .14 * own);
        final color = v < .42
            ? Color.lerp(palette.word, palette.pale, v / .42)!
            : Color.lerp(palette.pale, const Color(0xFFFFFFFF), min(1, (v - .42) / .36))!;
        _ink[i] = color.toARGB32() & 0xFFFFFF;
      }
      final old = owed;
      owed = next;
      next = old..fillRange(0, columns + 2, 0);
    }
    for (var i = 0; i < length; i++) {
      _rc[i * 4 + 2] = _rc[i * 4 + 3] = _sprite;
    }
  }

  static double _between(Float32List of, double x, double y) {
    final u = x.clamp(0.0, portraitWide - 1.001), v = y.clamp(0.0, portraitHigh - 1.001), i = u.floor(), j = v.floor(), fx = u - i, fy = v - j;
    final at = j * portraitWide + i;
    return (of[at] * (1 - fx) + of[at + 1] * fx) * (1 - fy) + (of[at + portraitWide] * (1 - fx) + of[at + portraitWide + 1] * fx) * fy;
  }

  /// A dot with a soft rim.
  static const _sprite = 16.0;
  static final _picture = () {
    final rec = PictureRecorder();
    Canvas(rec).drawCircle(const Offset(8, 8), 7.5, Paint()
      ..shader = Gradient.radial(const Offset(8, 8), 7.5, const [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)], const [0, .55, 1]));
    return rec.endRecording().toImageSync(16, 16);
  }();

  static const _ways = 64;
  final _dx = Float32List(_ways), _dy = Float32List(_ways), _glint = Float32List(_ways);

  /// Draws them [t] seconds after they set out. [gone], 0..1, is how far they
  /// have flown apart again. [clock] is for what never stops.
  void paint(Canvas canvas, Offset c, double t, double clock, double gone) {
    // Each has one of a few ways to drift and to twinkle.
    for (var i = 0; i < _ways; i++) {
      _dx[i] = sin(clock * (.7 + i % 5 * .17) + i * 1.9) * .7;
      _dy[i] = cos(clock * (.6 + i % 7 * .13) + i * 2.3) * .7;
      final g = sin(clock * (.8 + i % 9 * .2) + i * 4.1);
      _glint[i] = .88 + .12 * g + (g > .96 ? .5 : 0);
    }
    final yaw = .22 * sin(clock * .55), cy = cos(yaw), sy = sin(yaw), nod = .06 * sin(clock * .43), apart = gone * gone, seen = 1 - gone;
    final middle = size.width * .16, arrived = t >= gathered, half = _sprite / 2;
    for (var i = 0; i < length; i++) {
      var q = 1.0;
      if (!arrived) {
        final k = (t - _from[i]) / 1.55;
        q = k <= 0 ? 0 : k >= 1 ? 1 : 1 - (1 - k) * (1 - k) * (1 - k);
      }
      final way = i % _ways, z = _z[i] - middle, out = 1 - q + apart * .8, bend = out * (1 - out) * 1.3;
      // On a bent way, not straight.
      final x = _x[i] * cy + z * sy + _ox[i] * out - _oy[i] * bend + _dx[way], y = _y[i] + z * nod + _oy[i] * out + _ox[i] * bend + _dy[way];
      final sc = _dot[i] * (1 + out * .5) / _sprite, at = i * 4;
      _tr[at] = sc;
      _tr[at + 2] = c.dx + x - half * sc;
      _tr[at + 3] = c.dy + y - half * sc;
      var a = _shine[i] * _glint[way] * seen * (q < .25 ? q * 4 : 1);
      if (a > 1) a = 1;
      _cl[i] = (a * 255).toInt() << 24 | _ink[i];
    }
    canvas.drawRawAtlas(_picture, Float32List.sublistView(_tr, 0, length * 4), Float32List.sublistView(_rc, 0, length * 4), Int32List.sublistView(_cl, 0, length),
        BlendMode.modulate, null, Paint()..filterQuality = FilterQuality.medium);
  }
}
