import 'dart:math';
import 'dart:ui';

import 'typesetter.dart';

/// Words that rest at a place of the cake, given as on a cylinder: how far from
/// its axis, how far round from the front, and [y] downwards.
class Spot extends Slot {
  Spot(Slot s, {required this.r, required this.a, required double y, this.dx = 0, this.at = Place.side, super.turn, super.hue, Part? part})
      : super(s.phrase, s.x, y, s.size, part ?? s.part, tone: s.tone);
  final double r, a;

  /// Moved sideways by this, whichever way the cake has turned.
  final double dx;
  final Place at;
}

enum Place { plate, lowerTop, upperTop, side, candle, berry }

/// A birthday cake with two layers and five candles, seen a little from above.
/// All in pixels from its middle, y downwards.
class Cake {
  Cake(this.width) : _k = width / 236;

  /// Leaves room for the flames above and the text below.
  Cake.on(Size screen) : this(min(min(screen.width * .86, 540), screen.height * .56));

  final double width, _k;

  static const _tilt = .3; // of the camera
  static final _cp = cos(_tilt), _sp = sin(_tilt);

  static const candles = 5;

  /// Where they stand, from above: spread out so that none hides another.
  static const _stand = [(-42.0, 2.0), (-21.0, 15.0), (0.0, -14.0), (21.0, 15.0), (42.0, 2.0)];
  double _far(int i) => sqrt(_stand[i].$1 * _stand[i].$1 + _stand[i].$2 * _stand[i].$2) * _k;
  static double _round(int i) => atan2(_stand[i].$1, _stand[i].$2);
  double get _r1 => 92 * _k;
  double get _r2 => 61 * _k;
  double get _base => 84 * _k;
  double get _step => 32 * _k; // where the upper layer stands
  double get _top => -14 * _k;
  double get candleHigh => 34 * _k;
  double get candleWide => 7.6 * _k;
  double get flameHigh => 25 * _k;

  /// How far round from the front words are set: a half, and what a sway adds.
  static const _seen = pi / 2 + .28;

  /// The angle it is turned by at a time: it only sways, so that its best side shows.
  static double yaw(double t) => .26 * sin(t * .5);

  Offset _project(double r, double a, double y) => Offset(r * sin(a), y * _cp + r * cos(a) * _sp);

  /// The foot of a candle.
  Offset foot(int i, double yaw) => _project(_far(i), _round(i) + yaw, _top);
  double _near(int i, double yaw) => cos(_round(i) + yaw);

  /// Where its flame starts.
  Offset wick(int i, double yaw) => foot(i, yaw) - Offset(0, candleHigh + 2.5 * _k);

  /// Where a word is once the cake has turned, how much of it is seen (0..1) and
  /// what lies nearer. [half] is half the word's width.
  (double x, double y, double seen, double depth) place(Spot s, double yaw, double half) {
    final a = s.a + yaw, z = s.r * cos(a);
    var x = s.r * sin(a) + s.dx;
    final y = s.y * _cp + z * _sp;
    switch (s.at) {
      case Place.side:
        // Words cannot bend round the side, so they wait a little before it and
        // then make way for the next.
        final most = max(0.0, s.r + 2 * _k - half * .8), over = x.abs() - most, facing = cos(a);
        if (over > 0) x = x.sign * most;
        final room = 1 - max(0, over) / (5 * _k);
        return (x, y, facing <= 0 || room <= 0 ? 0 : room * (.35 + .65 * min(1, facing * 1.4)), s.r < _r1 * .9 ? 4 : 2);
      case Place.plate:
        return (x, y, _behind(x, y, _r1, _base) ? 0 : 1, 0);
      case Place.lowerTop:
        return (x, y, _behind(x, y, _r2, _step) ? 0 : 1, 1);
      case Place.upperTop:
        for (var i = 0; i < candles; i++) {
          final c = foot(i, yaw);
          if ((x - c.dx).abs() < candleWide * .5 + half * .6 && y < c.dy + 2 * _k && y > c.dy - candleHigh) return (x, y, 0, 3);
        }
        return (x, y, 1, 3);
      case Place.candle:
        return (x, y, 1, 6 + z / width);
      case Place.berry:
        // Those of the lower layer go round behind the upper one.
        final lower = s.r > _r2;
        return (x, y, lower && z < 0 && _behind(x, y, _r2, _step) ? 0 : 1, lower || z > 0 ? 5 + z / width : 3.5);
    }
  }

  /// Whether a layer [r] wide that stands at [y] hides a point behind it.
  bool _behind(double x, double sy, double r, double y) => x.abs() < r + 2 * _k && sy < y * _cp + sqrt(max(0, r * r - x * x)) * _sp + 3 * _k;

  List<Spot> typeset(Typesetter t, double size) {
    final out = <Spot>[], gap = 3 * _k;

    /// The side of a layer: icing that runs down over it.
    void side(double r, double top, double base, double drip) {
      final wide = _seen * r, wave = 27 * _k;
      double edge(double x) => top + drip * (.52 + .34 * cos(2 * pi * x / wave) + .14 * cos(4.6 * pi * x / wave + 1));
      final area = Rect.fromLTRB(-wide, top, wide, base);
      for (final s in [
        ...t.strew(area, size, (x, y) => y < edge(x) - gap, part: Part.flap, within: .7, crowd: .05),
        ...t.strew(area, size, (x, y) => y > edge(x) + gap, part: Part.side, within: .72, crowd: .04),
      ]) {
        out.add(Spot(s, r: r, a: s.x / r, y: s.y));
      }
    }

    /// A flat ring, typeset as it is seen.
    void flat(double from, double to, double y, Part part, Place at) {
      final area = Rect.fromCenter(center: Offset.zero, width: to * 2, height: to * 2 * _sp);
      for (final s in t.strew(area, size, (x, y) {
        final d = x * x + y * y / (_sp * _sp);
        return d > from * from && d < to * to;
      }, part: part, within: .7, crowd: .05)) {
        final z = s.y / _sp;
        out.add(Spot(s, r: sqrt(s.x * s.x + z * z), a: atan2(s.x, z), y: y, at: at));
      }
    }

    flat(_r1 + 8 * _k, 117 * _k, _base, Part.plate, Place.plate);
    flat(_r2 + 2 * _k, _r1 - 5 * _k, _step, Part.flap, Place.lowerTop);
    flat(0, _r2 - 5 * _k, _top, Part.flap, Place.upperTop);
    side(_r1, _step, _base, 25 * _k);
    side(_r2, _top, _step, 20 * _k);
    /// Berries round the rim of a layer.
    void rim(double r, double y, int n) {
      final ball = 6.4 * _k, area = Rect.fromCircle(center: Offset.zero, radius: ball);
      for (var i = 0; i < n; i++) {
        for (final s in t.strew(area, size * .8, (x, y) => x * x + y * y < ball * ball, part: Part.berry, within: .62, crowd: .12, fine: true)) {
          out.add(Spot(s, r: r, a: 2 * pi * (i + .5) / n, y: y - ball * .8 + s.y / _cp, dx: s.x, at: Place.berry));
        }
      }
    }

    rim(_r1 - 8 * _k, _step, 14);
    rim(_r2 - 7 * _k, _top, 9);
    for (var i = 0; i < candles; i++) {
      // Lines of words that run up it.
      for (final s in t.fill(Rect.fromLTWH(0, -candleWide / 2, candleHigh, candleWide), min(size * .92, candleWide * .66), (x, y) => true, part: Part.candle)) {
        out.add(Spot(s, r: _far(i), a: _round(i), y: _top - s.x / _cp, dx: s.y, at: Place.candle, turn: -pi / 2, hue: i));
      }
    }
    return out;
  }

  /// As it stands in a picture, seen from the front, with words for flames.
  List<Slot> picture(Typesetter t, double size) {
    // Of words that rise, so it is set lying on its side.
    final flame = Rect.fromLTWH(0, -7 * _k, flameHigh, 14 * _k);
    return [
      for (final s in typeset(t, size))
        if (place(s, 0, s.turn == 0 ? t.widths[s.phrase]! * s.size / 2 : 0) case (final x, final y, final seen, _) when seen > .3)
          Slot(s.phrase, x, y, s.size, s.part, tone: s.tone, turn: s.turn, hue: s.hue),
      for (var i = 0; i < candles; i++)
        for (final s in t.strew(flame, size * .72, (x, y) => y.abs() < 6.5 * _k * sin(pi * pow(x / flameHigh, .6)), part: Part.candle, fine: true))
          Slot(s.phrase, wick(i, 0).dx + s.y, wick(i, 0).dy - s.x, s.size, s.part, tone: s.tone, turn: -pi / 2),
    ];
  }

  /// The candle a tap was meant for, if any.
  int? hit(Offset p, double yaw) {
    int? best;
    var least = 34.0;
    for (var i = 0; i < candles; i++) {
      final f = foot(i, yaw), high = candleHigh + flameHigh;
      final d = (p - Offset(f.dx, p.dy.clamp(f.dy - high, f.dy))).distance - _near(i, yaw);
      if (d < least) {
        least = d;
        best = i;
      }
    }
    return best;
  }
}

/// A present tied up with a bow. In pixels from its middle, y downwards.
class Gift {
  Gift(this.width) : k = width / 180;
  Gift.on(Size screen) : this(min(min(screen.width * .74, 430), screen.height * .5));

  final double width, k;

  /// From being pressed until its words have flown out.
  static const openTime = Duration(milliseconds: 2300);

  double get height => 184 * k;

  /// Between the lid and the box, where the words fly out.
  double get mouth => -14 * k;

  /// A few words overlap and the pieces are wide apart, as in the envelope.
  List<Slot> typeset(Typesetter t, double size) {
    final k = this.k, gap = 2.3 * k, band = 13 * k;
    bool ribbon(double x) => x.abs() < band - gap;
    bool beside(double x) => x.abs() > band + gap;
    // The loops of the bow leave the knot like petals, and are open inside.
    bool petal(double x, double y, double from, double long, double wide) {
      const lean = .4;
      final u = x.abs() / k, v = -(y / k + 56), a = u * cos(lean) + v * sin(lean) - from, b = v * cos(lean) - u * sin(lean);
      if (a <= 0 || a >= long) return false;
      return b.abs() < wide * sin(pi * pow(a / long, 1.25));
    }

    bool loop(double x, double y) => petal(x, y, 0, 82, 29) && !petal(x, y, 33, 35, 9.5);
    bool knot(double x, double y) => x * x + pow(y + 56 * k, 2) < pow(11.5 * k, 2);
    bool aroundKnot(double x, double y) => x * x + pow(y + 56 * k, 2) < pow(14.5 * k, 2);
    final box = Rect.fromLTRB(-78 * k, -9 * k, 78 * k, 84 * k), lid = Rect.fromLTRB(-90 * k, -43 * k, 90 * k, -15 * k);
    final bow = Rect.fromLTRB(-90 * k, -124 * k, 90 * k, -40 * k);
    return [
      ...t.strew(box, size, (x, y) => beside(x), part: Part.side, within: .74, crowd: .04),
      ...t.strew(box, size, (x, y) => ribbon(x), part: Part.flap, within: .74, crowd: .04),
      ...t.strew(lid, size, (x, y) => beside(x), part: Part.lid, within: .74, crowd: .04),
      ...t.strew(lid, size, (x, y) => ribbon(x), part: Part.flap, within: .74, crowd: .04),
      ...t.strew(bow, size * .85, (x, y) => y < -46 * k && loop(x, y) && !aroundKnot(x, y), part: Part.sealHeart, within: .74, crowd: .06, fine: true),
      ...t.strew(bow, size * .85, knot, part: Part.sealHeart, within: .7, crowd: .1),
    ];
  }

  bool onLid(Slot s) => s.y < mouth;
}
