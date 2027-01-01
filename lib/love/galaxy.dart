part of 'space.dart';

/// A word in the disc of a [Galaxy]; lengths are in radii of it.
class GalaxyWord {
  GalaxyWord(this.u, this.v, this.turn, this.long, this.high, this.phrase, this.color, this.alpha);

  /// Where its middle is, seen from above, and how it is turned.
  final double u, v, turn;
  final double long, high;
  final int phrase;
  final (double, double, double) color;
  final double alpha;
  late final double far = sqrt(u * u + v * v), _cos = cos(turn), _sin = sin(turn);
}

/// A spiral galaxy made of words that lie in its disc, each along its arm, and
/// turn with it.
class Galaxy {
  /// The phrases and their sizes are those of a [Cloth].
  Galaxy(Cloth cloth, double radius) : this.of([for (final p in cloth._slim) (p, cloth.rects[p].width / cloth.font - .12)], radius);

  /// Each phrase comes with its length, where its height is 1.
  Galaxy.of(this._phrases, this.radius) {
    _work = _lay().iterator;
  }

  final List<(int, double)> _phrases;

  /// In pixels.
  final double radius;
  final words = <GalaxyWord>[];
  late final Iterator<void> _work;

  /// How far out its words are there already.
  double _out = 0;

  /// How far it leans to the side, and how high above its disc the viewer is.
  static const roll = -.42, lift = .86;

  /// How steeply the arms wind, and how far away the viewer is, in radii.
  static const _pitch = .33, _distance = 3.3;
  static final _wind = tan(_pitch), _steep = sin(_pitch);

  /// Places some more of its words, from the middle outwards. False when all of
  /// them are there.
  bool step() => _work.moveNext();

  /// How far a place is from the middle line of the nearest arm, in radii of
  /// the galaxy: less than 0 on the inner side. There are two of them, and two
  /// fainter ones in between, [half] way round.
  static double _off(double r, double a, {bool half = false}) {
    final turns = (a - log(max(r, .02) / .11) / _wind) / pi + (half ? .5 : 0);
    return -(turns - turns.roundToDouble()) * pi * r * _steep;
  }

  /// How much of the core there is at a place, and of the arms, where they are
  /// smooth still: the main ones and the faint ones.
  static (double, double, double) _plain(double r, double a) {
    final core = exp(-r * r / .0225), wide = .03 + .05 * r, off = _off(r, a) / wide, other = _off(r, a, half: true) / (wide * .8), start = _soft(.07, .2, r);
    return (core, exp(-off * off) * start, .36 * exp(-other * other) * start * _soft(.25, .45, r));
  }

  /// How much there is at a place, 0..1, what of it is in the core, and how
  /// bright the arm is there.
  static (double, double, double) _much(double r, double a) {
    final (core, main, side) = _plain(r, a);
    // The arms are patchy, and fray at last.
    final x = r * cos(a), y = r * sin(a), rough = .5 + 1.2 * _clouds(x * 5 + 3, y * 5, 2), there = _soft(1.08, .62, r + .25 * (_clouds(x * 3, y * 3, 7) - .5));
    return (_unit(max(core, max(main, side) * rough * there) + .04 * _soft(1.1, .8, r)), core, main * there);
  }

  static _Rgb _ink(double r, double a, double core, double arm) {
    final x = r * cos(a), y = r * sin(a), some = _clouds(x * 9 + 20, y * 9, 4);
    var c = _mix(_rgb(0xFF7FA6FF), _rgb(0xFFF1F5FF), _soft(.3, .9, arm));
    c = _mix(c, _rgb(0xFFFF7FB2), .9 * _soft(.56, .66, some) * _soft(.2, .5, arm)); // where stars are born
    c = _mix(c, _rgb(0xFFFFC98A), _soft(.5, .14, r));
    final off = _off(r, a);
    if (off < 0) c = _mix(c, _rgb(0xFFC0653F), .8 * _soft(.35, .8, -off / (.04 + .05 * r)) * _soft(2.2, 1.3, -off / (.04 + .05 * r)) * _soft(.1, .2, r)); // dust
    return _mix(c, _rgb(0xFFFFF6DF), _unit(core * 1.3));
  }

  // What of the disc is taken already, in small squares.
  static const _cell = .0075, _span = 320;

  Iterable<void> _lay() sync* {
    final rnd = Random(5), taken = Uint8List(_span * _span);

    /// Calls [each] with the squares under a word until it says false.
    bool under(double u, double v, double turn, double long, double high, bool Function(int) each) {
      final c = cos(turn), s = sin(turn), n = (long / _cell * 1.7).ceil(), m = (high / _cell * 1.7).ceil();
      for (var j = 0; j <= m; j++) {
        for (var i = 0; i <= n; i++) {
          final x = long * (i / n - .5), y = high * (j / m - .5);
          final p = ((u + x * c - y * s) / _cell + _span / 2).floor(), q = ((v + x * s + y * c) / _cell + _span / 2).floor();
          if (p < 0 || q < 0 || p >= _span || q >= _span || !each(q * _span + p)) return false;
        }
      }
      return true;
    }

    for (var j = _haze.length ~/ _round; j <= _deep; j++) {
      _haze.addAll([for (var i = 0; i < _round; i++) _mist(1.1 * j / _deep, 2 * pi * i / _round)]);
      yield null;
    }
    const rings = 26;
    for (var ring = 0; ring < rings; ring++) {
      // Large ones first, and small ones where there is room left.
      for (final (size, tries) in const [(.056, 16), (.043, 50), (.032, 130), (.023, 260), (.017, 260)]) {
        for (var i = tries * (ring + 3) ~/ 3; i > 0; i--) {
          if (i % 150 == 0) yield null;
          final r = 1.1 * (ring + rnd.nextDouble()) / rings, a = rnd.nextDouble() * 2 * pi;
          final wanted = max(size * 7, sqrt(rnd.nextDouble() / 1.5)), u = r * cos(a), v = r * sin(a);
          // First what is quickly seen, as most of them come to nothing.
          if (taken[(v / _cell + _span / 2).floor() * _span + (u / _cell + _span / 2).floor()] != 0) continue;
          final (smooth, main, side) = _plain(r, a);
          if (max(smooth, max(main, side) * 1.7) + .04 < wanted) continue;
          final (much, core, arm) = _much(r, a);
          if (much < wanted) continue;
          final high = size * (.88 + .24 * rnd.nextDouble()) * (.34 + .8 * sqrt(r));
          final (phrase, wide) = _phrases[rnd.nextInt(_phrases.length)];
          final long = wide * high;
          // No longer than the bend of the arm allows.
          if (long > .05 + r * .75) continue;
          final turn = a + pi / 2 - _pitch + (rnd.nextDouble() - .5) * .14;
          if (!under(u, v, turn, long + .008, high * .82, (at) => taken[at] == 0)) continue;
          under(u, v, turn, long, high * .7, (at) {
            taken[at] = 1;
            return true;
          });
          final bright = _unit(.2 + 1.1 * much) * (.7 + .3 * rnd.nextDouble());
          words.add(GalaxyWord(u, v, turn, long, high, phrase, _ink(r, a, core, arm), bright));
        }
        yield null;
      }
      _out = 1.1 * (ring + 1) / rings;
    }
    _out = 2;
  }

  // A faint haze, so that one sees the arms from afar: its colour and strength
  // at places all round, from the middle outwards. The same for every galaxy.
  static const _round = 80, _deep = 15;
  static final _haze = <(_Rgb, double)>[];

  static (_Rgb, double) _mist(double r, double a) {
    final (much, core, arm) = _much(r, a);
    return (_ink(r, a, core, arm), much * (.15 + .15 * core) * _soft(1.1, .8, r));
  }

  /// How upright a word must be to be seen whole, as it is turned over when it
  /// would be upside down.
  static const _over = .16;

  /// Draws it with its middle [at] some place, [t] seconds on. [near] is how many
  /// times nearer the viewer is, who also rises [above] the disc, 0..1; [shown]
  /// is how much of it there is, which begins in the middle. Below [foot]
  /// something else is written.
  void paint(Canvas canvas, Offset at, Cloth cloth, double t, {double near = 1, double above = 0, double shown = 1, double fade = 1, double foot = double.infinity}) {
    if (shown <= 0 || fade <= 0) return;
    final high = lift + (pi / 2 - lift) * above, up = sin(high), ahead = cos(high), lean = roll * (1 - .5 * above), cr = cos(lean), sr = sin(lean);
    final spin = -t * .05, cs = cos(spin), ss = sin(spin), far = _distance / near, wide = radius * _distance;

    /// Where a place in the disc is seen, and how large a radius is there.
    (double, double, double) seen(double u, double v) {
      final x = u * cs - v * ss, y = u * ss + v * cs, k = wide / max(.02, far - y * ahead), b = y * up;
      return (at.dx + (x * cr - b * sr) * k, at.dy + (x * sr + b * cr) * k, k);
    }

    final there = _unit(shown * 1.6) * fade, thin = pow(near, -.45).toDouble(); // the light is thinner from near by
    // The bulge in the middle.
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(lean);
    canvas.scale(1, .5 + .5 * up);
    final r = radius * .5 * pow(near, .6);
    Globe._glow(canvas, Offset.zero, r, const Color(0xFFFFD9A0), [(0, .78 * there), (.12, .5 * there * thin), (.34, .17 * there * thin), (1, 0)]);
    canvas.restore();

    final deep = _haze.length ~/ _round - 1;
    for (var i = 0; i <= _round; i++) {
      // A whole spoke at once, as all of it lies in a line.
      final a = 2 * pi * i / _round + spin, x = cos(a) * cr - sin(a) * up * sr, y = cos(a) * sr + sin(a) * up * cr, z = sin(a) * ahead;
      for (var j = 0; j <= deep; j++) {
        final d = 1.1 * j / _deep, k = d * wide / max(.02, far - d * z);
        final (ink, much) = _haze[j * _round + i % _round];
        Globe._point(at.dx + x * k, at.dy + y * k, 0, 0, much * there * thin * _unit((shown * 2.2 - d * 1.2) * 1.5) * _unit((_out - d) * 5), ink);
      }
    }
    for (var i = 0; i < _round; i++) {
      for (var j = 0; j < deep; j++) {
        final a = i * (deep + 1) + j;
        Globe._quad(a + 1, a, a + deep + 2, a + deep + 1); // cut along the arms, not across
      }
    }
    Globe._flush(canvas, null, 1, ui.BlendMode.plus);

    final font = cloth.font;
    for (final w in words) {
      final born = _unit((shown * 2.2 - w.far * 1.2) * 3);
      if (born <= 0) continue;
      final (x, y, k) = seen(w.u, w.v);
      final size = w.high * k;
      // Behind the viewer, off the screen, or too near to be read.
      if (k > wide / .05 || x < -size * 9 || x > at.dx * 2 + size * 9 || y < -size * 9 || y > at.dy * 2 + size * 9) continue;
      final ax = w._cos * cs - w._sin * ss, ay = w._cos * ss + w._sin * cs, sx = ax * cr - ay * up * sr;
      final glow = w.alpha * there * born * _soft(0, _over, sx.abs()) * _soft(110, 50, size) * (1 - .9 * _unit((y - foot) / 50));
      if (glow < .01) continue;
      final rect = cloth.rects[w.phrase], turn = sx < 0 ? -1 : 1;
      final lu = w._cos * rect.width / font * w.high / 2 * turn, lv = w._sin * rect.width / font * w.high / 2 * turn;
      final hu = -w._sin * rect.height / font * w.high / 2 * turn, hv = w._cos * rect.height / font * w.high / 2 * turn, from = Globe._points;
      for (var e = 0; e < 4; e++) {
        final i = e.isEven ? -1 : 1, j = e < 2 ? -1 : 1;
        final (x, y, _) = seen(w.u + lu * i + hu * j, w.v + lv * i + hv * j);
        Globe._point(x, y, e.isEven ? rect.left : rect.right, e < 2 ? rect.top : rect.bottom, glow, w.color);
      }
      Globe._quad(from, from + 1, from + 2, from + 3);
    }
    Globe._flush(canvas, cloth._words, 2);
  }
}
