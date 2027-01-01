import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';

import 'book.dart';
import 'space.dart';

/// The worlds in the order one flies past them. The Earth is missing from its
/// place, as it is there that one finds whom one is looking for.
const voyageWorlds = [
  World.sun, World.mercury, World.venus, World.mars, World.jupiter, World.saturn, World.uranus, World.neptune, World.earth, //
];

const _each = 2.7, _home = 5.6, _last = 8;

/// From coming out of the black hole until one has landed.
const voyageTime = Duration(milliseconds: 27200);

/// When a world is reached, in seconds.
double reachedAt(int world) => world * _each;

/// Which world one is at.
int worldAt(double t) => (t / _each).floor().clamp(0, _last);

double _unit(double v) => v < 0 ? 0 : v > 1 ? 1 : v;
double _ease(double v, double from, double to, [Curve curve = Curves.easeInOut]) => curve.transform(_unit((v - from) / (to - from)));

/// Where a word is, and how it is written there.
class Seat {
  const Seat(this.x, this.y, this.size, this.turn, this.alpha);
  final double x, y, size, turn, alpha;
}

/// A flight into a black hole and out among the planets. Before the hole has
/// been entered, times are in seconds since it was pressed, then since one has
/// come out of it.
class Voyage {
  Voyage(this.size, this._cloth) {
    double radius(World w) => switch (w) { World.hole => 56, World.saturn => 84, World.sun => 100, World.uranus => 104, World.mercury => 96, World.mars => 112, World.venus || World.neptune => 124, World.jupiter => 152, World.earth => 138 };
    _hole = Globe(World.hole, radius(World.hole) * _k);
    _globes = [for (final w in voyageWorlds) Globe(w, radius(w) * _k)];
    _work = _prepare().iterator;
  }

  final ui.Size size;
  final Cloth _cloth;
  late final _k = scale(size);
  late final Globe _hole;
  late final List<Globe> _globes;
  late final Iterator<void> _work;
  bool _rehearsed = false;

  /// How large things are, compared with a phone.
  static double scale(ui.Size size) => min(size.width / 390, size.height / 780);

  Iterable<void> _prepare() sync* {
    yield* _cloth.weave();
    for (final g in _globes) {
      yield* g.colour();
    }
  }

  /// Gets the worlds ready for some microseconds, in the order they come.
  void work(int most) {
    final watch = Stopwatch()..start();
    while (watch.elapsedMicroseconds < most && _work.moveNext()) {}
  }

  // Into the hole.

  static final _end = revealTime.inMilliseconds / 1000;

  /// From when all around is dark and the words rush by.
  static const tunnel = 3.5;

  /// How much nearer the hole is.
  static double nearer(double t) => t <= 0 ? 1 : exp(log(17) * _ease(t, 0, 5, Curves.easeInCubic));

  /// The light at the end.
  static double flash(double t) => _ease(t, _end - .8, _end - .05, Curves.easeIn);

  void paintHole(Canvas canvas, Offset at, double time, double t, double shown) {
    if (!_rehearsed && _cloth.woven && _globes.first.coloured) {
      // Once, unseen: the first planet of all takes many times longer, as the
      // skin goes to the graphics card.
      _rehearsed = true;
      _globes.first.paint(canvas, at, _cloth, 0, zoom: .1, shown: .01);
    }
    _hole.paint(canvas, at, _cloth, time + t * t * .5, zoom: nearer(t), shown: shown * (1 - _ease(t, 5, 5.5)));
    final light = _ease(t, 5.5, _end, Curves.easeInQuad);
    if (light <= 0) return;
    final r = size.longestSide * (.05 + .5 * light);
    canvas.drawCircle(at, r, Paint()
      ..blendMode = BlendMode.plus
      ..shader = ui.Gradient.radial(at, r, [
        const Color(0xFFFFF1CC).withValues(alpha: .95 * _unit(light * 4)),
        const Color(0xFFFFB04A).withValues(alpha: .4 * _unit(light * 4)),
        const Color(0x00FF8A3C),
      ], const [0, .22, 1]));
  }

  /// How many words are needed before and after the [tunnel].
  static const falling = 728, flying = 330;
  static const _nowhere = Seat(0, 0, 6, 0, 0);

  /// Turned half round if it would be upside down.
  static double _upright(double a) => atan(tan(a));

  /// The place of a word, [long] times as long as it is high, that is drawn into
  /// the hole. They go round in rings, or they would run into each other.
  static Seat orbit(int nr, double long, double time, double t, ui.Size size) {
    if (t >= tunnel - .3) return _nowhere;
    const round = 28, rings = 26, gap = .05;
    assert(round * rings == falling);
    if (nr >= falling) return _nowhere;
    final ring = nr ~/ round, inner = 56 * 3.75 * scale(size);
    final out = (ring - time * .28 - t * t * .9) % rings, far = inner * exp(out * gap) * pow(nearer(t), .55);
    // The nearer, the faster, and all of a ring alike.
    final a = 2 * pi * (nr % round + ring * .618) / round + 2.6 * exp(-out * .09) + time * .045;
    final high = min(far * .036, far * 2 * pi / round * .9 / long);
    return Seat(cos(a) * far, sin(a) * far * .94, high, _upright(a + pi / 2), .8 * _unit(out / 4) * _unit((rings - out) / 3) * _unit((tunnel - .3 - t) / .9));
  }

  /// The same on the walls of the tunnel that one rushes through.
  static Seat wall(int nr, double long, double time, ui.Size size) {
    const lanes = 46, deep = 7, gap = .6;
    if (nr >= lanes * deep) return _nowhere;
    final t = time - tunnel, lane = nr % lanes, at = (nr ~/ lanes + lane * .618 + t * .45 + t * t * .1) % deep;
    final from = 17 * scale(size) * exp(at * gap), room = from * (exp(gap) - 1), far = from + room / 2;
    final a = 2 * pi * lane / lanes + .07 * at + t * .1, high = min(far * .108, room * .93 / long);
    return Seat(cos(a) * far, sin(a) * far, high, _upright(a), _unit(at / 1.6) * _unit(t / 1.2));
  }

  /// The same among the worlds, where they are like stars. They come from [deep],
  /// 1.6, past the eye at 0.
  static Seat star(double x, double y, double deep, int nr, ui.Size size) {
    if (nr >= flying) return _nowhere;
    return Seat(x * size.width * .5 / deep, y * size.height * .5 / deep, min(44, 6.5 / deep), 0, .42 * _unit((deep - .1) / .2) * _unit((1.6 - deep) / .4));
  }

  // Among the worlds.

  /// How far one has flown after [t] seconds: fast from one world to the next,
  /// slowly past each.
  static double flown(double t) {
    var far = t * .05 + .6 * _ease(t, 0, 1.3, Curves.easeOutCubic) + _ease(t, reachedAt(_last) + 3.9, reachedAt(_last) + _home, Curves.easeIn);
    for (var i = 1; i <= _last; i++) {
      far += .8 * _ease(t, reachedAt(i) - .6, reachedAt(i) + .4);
    }
    return far;
  }

  /// Where a world is, how large and how visible, [u] seconds after it was reached.
  (Offset, double, double) _place(int i, double u) {
    final side = i.isEven ? 1.0 : -1.0, home = i == _last;
    // The sun is there at once, as one comes out of the light.
    final come = i == 0 ? _ease(u, 0, 1.35, Curves.easeOutCubic) : _ease(u, -.95, .55, Curves.easeOutCubic), from = i == 0 ? .25 : .02;
    final zoom = (from * pow(.92 / from, come)) + .05 * max(0, u - .55);
    var at = Offset(-side * size.width * .24, -size.height * .05) * (i == 0 ? 0 : 1 - come);
    if (home) {
      final down = _unit((u - 3.9) / (_home - 3.9)), near = zoom * pow(9, down * down * down);
      // To where the two of them are.
      at -= _globes[i].spot(41.5, 64.5, u) * _globes[i].radius * near * Curves.easeInOut.transform(down);
      return (at, near, 1 - _ease(down, .74, 1, Curves.linear));
    }
    final go = _unit((u - 2.1) / .85), near = zoom * pow(3.2, go * go);
    final wide = switch (voyageWorlds[i]) { World.saturn => 2.35, World.sun => 2.1, World.uranus => 1.9, _ => 1.5 };
    at += Offset(side * (size.width * .5 + _globes[i].radius * near * wide), size.height * .06) * go * go * go;
    return (at, near, 1);
  }

  /// [gone] is how far all of it has disappeared again, [beat] makes the sun and
  /// the Earth throb.
  void paint(Canvas canvas, Offset middle, double t, double gone, double beat) {
    for (var i = _last; i >= 0; i--) {
      final u = t - reachedAt(i);
      if (u < (i == 0 ? 0 : -.95) || u > (i == _last ? _home : 2.95)) continue;
      final globe = _globes[i];
      while (!globe.coloured && _work.moveNext()) {} // it should have been long ago
      final (at, zoom, shown) = _place(i, u);
      final throb = 1 + beat * (i == 0 ? .022 : i == _last ? .008 : 0);
      globe.paint(canvas, middle + at, _cloth, u, zoom: zoom * throb * (1 + gone * gone), shown: shown * (1 - gone));
      if (i == _last) _paintHome(canvas, middle + at, globe, u, zoom, shown * (1 - gone), beat);
    }
  }

  /// A light that beats where the two of them are.
  void _paintHome(Canvas canvas, Offset at, Globe earth, double u, double zoom, double shown, double beat) {
    final k = _ease(u, 1.1, 2.2) * shown;
    if (k <= 0) return;
    final r = earth.radius * zoom, here = at + earth.spot(41.5, 64.5, u) * r, wide = r * (.2 + .05 * beat);
    canvas.drawCircle(here, wide, Paint()
      ..blendMode = BlendMode.plus
      ..shader = ui.Gradient.radial(here, wide, [
        const Color(0xFFFFF3E0).withValues(alpha: .95 * k),
        const Color(0xFFFF5A7A).withValues(alpha: (.5 + .2 * _unit(beat)) * k),
        const Color(0x00FF3B5C),
      ], const [0, .28, 1]));
  }
}
