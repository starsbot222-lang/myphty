import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'typesetter.dart';

/// The ways in which a flower comes to be.
enum Way {
  /// A bud opens.
  bloom,

  /// The bud comes up with its stalk, and opens there.
  grow,

  /// One petal after another opens.
  petals,

  /// Drawn all round, as by the hand of a clock.
  sweep,

  /// Whole petals come flying and join.
  drift,

  /// The words burst out of its middle, and settle.
  burst,

  /// They whirl in from all around.
  whirl,

  /// They light up one by one, like stars.
  sparkle,

  /// A gust of wind brings them.
  wind,

  /// They come down like rain, and fill it from below.
  rain;

  /// Whether the petals are open from the start, and only the words arrive.
  bool get ready => index >= sweep.index;
}

/// A kind of flower one can put into a bouquet.
class Flower {
  const Flower(this.uz, this.ru, this.tone, this._tilt, this._scale, this.way, this._bloom);
  final String uz, ru;

  /// The colour it has unless one picks another: an index into [tones].
  final int tone;

  /// How far its face is turned up to the viewer, and how large it is.
  final double _tilt, _scale;

  /// How it comes to be.
  final Way way;
  final void Function(_Garden, _Head, List<int> tone) _bloom;
}

const flowers = [
  Flower('Atirgul', 'Роза', 0, .95, 1, Way.bloom, _rose),
  Flower('Lola', 'Тюльпан', 4, .32, .84, Way.grow, _tulip),
  Flower('Moychechak', 'Ромашка', 2, 1.02, .98, Way.petals, _daisy),
  Flower('Kungaboqar', 'Подсолнух', 3, 1.08, 1.06, Way.sweep, _sunflower),
  Flower('Nilufar', 'Лотос', 1, .62, 1, Way.grow, _lotus),
  Flower('Sakura', 'Сакура', 1, 1.2, 1, Way.drift, _sakura),
  Flower('Liliya', 'Лилия', 2, .85, .9, Way.burst, _lily),
  Flower('Pion', 'Пион', 7, .9, 1.04, Way.whirl, _peony),
  Flower('Orxideya', 'Орхидея', 5, 1.3, 1, Way.drift, _orchid),
  Flower('Bo‘tako‘z', 'Василёк', 6, .95, .96, Way.burst, _cornflower),
  Flower('Gortenziya', 'Гортензия', 6, 1, 1, Way.sparkle, _hydrangea),
  Flower('Lavanda', 'Лаванда', 5, .2, 1, Way.wind, _lavender),
  Flower('Boychechak', 'Подснежник', 2, .2, 1, Way.bloom, _snowdrop),
  Flower('Qizg‘aldoq', 'Мак', 0, .9, 1, Way.wind, _poppy),
  Flower('Chinnigul', 'Гвоздика', 1, .62, 1, Way.bloom, _carnation),
  Flower('Kartoshkagul', 'Георгин', 4, 1.12, 1, Way.whirl, _dahlia),
  Flower('Gerbera', 'Гербера', 1, 1.12, 1, Way.petals, _gerbera),
  Flower('Xrizantema', 'Хризантема', 3, 1.0, 1, Way.burst, _chrysanthemum),
  Flower('Nargis', 'Нарцисс', 2, .95, 1, Way.sweep, _narcissus),
  Flower('Gulsafsar', 'Ирис', 5, .42, .86, Way.rain, _iris),
  Flower('Magnoliya', 'Магнолия', 1, .55, .98, Way.drift, _magnolia),
  Flower('Kapalakgul', 'Анютины глазки', 5, 1.32, .98, Way.drift, _pansy),
  Flower('Sumbul', 'Гиацинт', 6, .2, 1, Way.rain, _hyacinth),
  Flower('Kalla', 'Калла', 2, .62, .9, Way.grow, _calla),
  Flower('Gibiskus', 'Гибискус', 0, 1.0, .98, Way.bloom, _hibiscus),
  Flower('Plumeriya', 'Плюмерия', 2, 1.15, 1, Way.sweep, _plumeria),
  Flower('Momaqaymoq', 'Одуванчик', 2, .3, .95, Way.wind, _dandelion),
  Flower('Qo‘ng‘iroqgul', 'Колокольчик', 5, .2, 1, Way.sparkle, _bellflower),
  Flower('Strelitsiya', 'Стрелиция', 4, 0, .95, Way.burst, _strelitzia),
  Flower('Paxta', 'Хлопок', 2, 1.1, .95, Way.rain, _cotton),
];

/// The colours a flower comes in, each from the foot of a petal to its tip.
const tones = [
  [0xFFB00F2C, 0xFFFF2F4E, 0xFFFF97A3],
  [0xFFC93A80, 0xFFFF85B8, 0xFFFFE0EC],
  [0xFFAEBBD0, 0xFFFFFFFF, 0xFFFFFFFF],
  [0xFFE28400, 0xFFFFC01E, 0xFFFFEE9E],
  [0xFFC9330C, 0xFFFF6E2E, 0xFFFFC99C],
  [0xFF6A2BB8, 0xFFB768FF, 0xFFEFD6FF],
  [0xFF2438B8, 0xFF4676FF, 0xFFBCD2FF],
  [0xFFD8705A, 0xFFFFBFA2, 0xFFFFF4E8],
];

/// Pale only along the rim, so that each petal stands out from the next.
List<int> _rimmed(List<int> tone) => [tone[0], tone[1], tone[1], Color.lerp(Color(tone[1]), Color(tone[2]), .35)!.toARGB32(), tone[2]];

/// One flower of a bouquet: indices into [flowers] and [tones].
typedef Stem = (int flower, int tone);

/// How many flowers a bouquet may have.
const bouquetSizes = [1, 3, 5, 7];

/// The letter of each kind, and that of each colour. Links already given out
/// rely on them: kinds may only be added at the end.
const _letters = 'abcdefghijklmnopqrstuvwxyzABCD';

/// A bouquet as two letters for each flower, as greetings are kept.
String writeBouquet(List<Stem> stems) => [for (final (f, t) in stems) _letters[f] + _letters[t]].join();

/// Nothing if the text makes no bouquet.
List<Stem> readBouquet(String text) {
  final stems = [
    for (var i = 0; i + 1 < text.length; i += 2) (_letters.indexOf(text[i]), _letters.indexOf(text[i + 1])),
  ];
  final good = text.length.isEven && bouquetSizes.contains(stems.length) &&
      stems.every((s) => s.$1 >= 0 && s.$1 < flowers.length && s.$2 >= 0 && s.$2 < tones.length);
  return good ? stems : const [];
}

/// Half the width of a petal at [s], from 0 at its foot to 1 at its tip; and
/// whether there is any of it at [t], -1..1 from side to side.
typedef _Shape = (double Function(double s) wide, bool Function(double s, double t)? there);

double _broad(double s) => pow(s, .55) * sqrt(max(0, 1 - pow(s, 5))) * 1.12;
double _oval(double s) => sqrt(max(0, 1 - pow(2 * pow(s, .85) - 1, 2)));
double _pointed(double s) => sin(pi * pow(s, .72));
double _strap(double s) => sqrt(min(1, s * 2.6 + .1)) * sqrt(max(0, 1 - pow(s, 7)));
double _trumpet(double s) => .2 + .8 * pow(s, 1.5);
const _Shape _roseLike = (_broad, null), _ovalLike = (_oval, null), _lilyLike = (_pointed, null), _daisyLike = (_strap, null);
bool _notched(double s, double t) => s < 1 - .2 * max(0, 1 - t.abs() * 3);
bool _toothed(double s, double t) => s < 1 - .3 * sin(t * pi * 1.5).abs();
bool _open(double s, double t) => s < .28 || s > .84 || t.abs() > .56;
const _Shape _loopLike = (_oval, _open);
bool _fringed(double s, double t) => s < 1 - .17 * sin(t * pi * 3.5).abs();
const _Shape _fringedLike = (_trumpet, _fringed);
const _Shape _cherryLike = (_broad, _notched), _toothedLike = (_trumpet, _toothed);

/// Where a blossom or leaf sits and how it is held.
class _Head {
  _Head(this.x, this.y, this.size, {this.tilt = 0, this.lean = 0, this.near = 0, this.delay = 0, this.place = -1});

  /// A small one that is part of [parent]: moved from it by [dx], [up] and, towards
  /// the viewer, [out], in sizes of it.
  _Head.on(_Head this.parent, double dx, double up, double out, double size, {this.tilt = 0, this.lean = 0, double later = 0})
      : x = parent.x + parent.size * dx, y = parent.y - parent.size * up, size = parent.size * size, near = parent.near + parent.size * out,
        delay = parent.delay + later, place = parent.place;

  /// The same, on a ball [r] in radius, looking away from its middle.
  _Head.round(_Head parent, double nx, double ny, double nz, double r, double size, {double later = 0})
      : this.on(parent, nx * r, ny * r, nz * r, size, tilt: asin(nz), lean: atan2(nx, ny), later: later);

  _Head? parent;
  final double x, y, size;

  /// How far its face is turned up to the viewer: at 0 it is seen from the side.
  final double tilt;

  /// To which side it leans.
  final double lean;

  /// Moves it before or behind the others.
  final double near;

  /// When it starts to open, in seconds.
  final double delay;

  /// Which flower of the bouquet it is; -1 for the green around them.
  final int place;
  late final double _ct = cos(tilt), _st = sin(tilt), _cl = cos(lean), _sl = sin(lean);

  double _yaw = 0, _grown = 1, _time = 0, _glow = 1;
  late double _x = x, _y = y; // these move as the parent grows
}

/// A petal, or a leaf, or a thread: a strip that leaves the head at the angle
/// [a0] from its axis and bends to [a1] at the tip.
class _Petal {
  _Petal(this.head, this.inks, {this.az = 0, this.long = 1, this.wide = .3, this.a0 = 1, this.a1 = 1, this.cup = 0, this.roll = 0, this.from = 0, this.rise = 0,
      this.shape = _roseLike, this.wave = 0, this.parts = 1, this.late = 0, this.bud = .12, this.dome = 0});
  final _Head head;

  /// Its colours from foot to tip.
  final List<int> inks;

  /// To which side of the head it goes; 0 is towards the viewer.
  final double az;
  final double long, wide, a0, a1;

  /// How strongly it is bent round the axis from side to side.
  final double cup;

  /// Turned about its own length.
  final double roll;

  /// Where it starts: off the axis, and up it.
  final double from, rise;
  final _Shape shape;

  /// How wavy its rim is.
  final double wave;

  /// Into how many pieces its words are laid, so that they follow a bent petal.
  final int parts;

  /// Opens after the others of its head.
  final double late;

  /// The angle it is folded up at.
  final double bud;

  /// If not zero this is no petal but the round middle, as high as this.
  final double dome;

  /// Tells it from all others.
  int get seed => Object.hash(head.place, head.x - (head.parent?.x ?? head.x), head.y - (head.parent?.y ?? head.y), az, a0, long).abs() % 1000003;

  double _saz = 0, _caz = 1, _b0 = 0, _db = 0, _sb0 = 0, _cb0 = 1;

  /// The angle it is seen at in full bloom, and how far it is from that now.
  double _rest = 0, _swung = 0;

  /// Its turn among the petals of its flower, 0..1; and the middle of its words.
  double _turn = 0, _mx = 0, _my = 0;

  /// Folds it by how far it is [open], 0..1.
  void _pose(double open, double yaw) {
    _saz = sin(az + yaw);
    _caz = cos(az + yaw);
    _b0 = bud + (a0 - bud) * open;
    _db = (a1 - a0) * open - .1 * (1 - open);
    if (_db.abs() < 1e-4) _db = 1e-4;
    _sb0 = sin(_b0);
    _cb0 = cos(_b0);
  }

  /// Off the plane of the petal, for a place [u] from its middle line.
  (double, double) _bent(double s, double u, double t) {
    var x = u, y = 0.0;
    if (cup.abs() > .01) {
      x = sin(u * cup) / cup;
      y = (1 - cos(u * cup)) / cup;
    }
    y += wave * sin(t * 7 + az * 5) * s * s;
    if (roll == 0) return (x, y);
    final c = cos(roll), k = sin(roll);
    return (x * c - y * k, x * k + y * c);
  }
}

/// A word on a petal: [s] along it, [u] across and [v] off it. In the round
/// middle these are its height and place.
class Floret extends Slot {
  Floret._(super.phrase, super.x, super.y, super.size, super.part, this._petal, this.s, this.u, this.v, this.r, this.g, this.b, {super.tone, super.turn, this.appears = 0});
  final _Petal? _petal;
  final double s, u, v;

  /// Its own colour, 0..255.
  final double r, g, b;

  /// For a stalk: when it has grown up to here, in seconds.
  final double appears;

  /// Which flower of the bouquet it is on, or -1.
  int get place => _petal?.head.place ?? -1;

  /// Its way, when it sets out on it and how long that takes; where it is from
  /// the middle of its flower, and something of its own, 0..1.
  Way way = Way.bloom;
  double _from = 0, _lasts = 1, _ox = 0, _oy = 0, _lot = 0;

  /// Whether it is still being led to its place by [way].
  bool get led => way.index >= Way.petals.index && _petal!.head._time < _from + _lasts;

  /// For how long that has been there.
  double age(double t) => _petal?.head._time ?? t;

  /// What rounding took away.
  double _dx = 0, _dy = 0;

  /// Where it is now, how it is turned, how large and how much of it is seen:
  /// set by [Bouquet.move].
  double nowX = 0, nowY = 0, nowTurn = 0, nowSize = 0, seen = 1;
  late final double _sway = sin(x * .01), _sway2 = cos(x * .01);
}

/// Collects what a bouquet is made of. It is about 100 wide to either side of
/// the middle, y downwards.
class _Garden {
  _Garden(this.many);

  /// How many flowers there are in all: the more, the simpler each is.
  final int many;
  final petals = <_Petal>[], threads = <_Petal>[];
  final stalks = <(List<Offset>, double, List<int>)>[];

  /// The line each flower's stalk follows, and the number of that stalk.
  final lines = <(List<Offset>, int)>[];

  void ring(_Head h, int n, List<int> inks, {double turn = 0, double long = 1, double wide = .3, double a0 = 1, double a1 = 1, double cup = 0, double from = 0, double rise = 0,
      _Shape shape = _roseLike, double wave = 0, int parts = 1, double late = 0, double bud = .12, double vary = 0}) {
    for (var i = 0; i < n; i++) {
      final k = 1 + vary * sin(i * 2.4 + turn * 9);
      petals.add(_Petal(h, inks, az: turn + 2 * pi * i / n, long: long * k, wide: wide, a0: a0 * (2 - k), a1: a1, cup: cup, from: from, rise: rise,
          shape: shape, wave: wave, parts: parts, late: late, bud: bud));
    }
  }

  void middle(_Head h, double r, double high, List<int> inks, {double rise = 0}) =>
      petals.add(_Petal(h, inks, long: r, wide: r, dome: high, rise: rise));

  /// Threads round the middle, each a single word.
  void thread(_Head h, int n, List<int> inks, {double long = .4, double a0 = .5, double a1 = .9, double from = .02, double rise = 0, double turn = 0}) {
    for (var i = 0; i < n; i++) {
      threads.add(_Petal(h, inks, az: turn + 2 * pi * i / n, long: long, a0: a0, a1: a1, from: from, rise: rise));
    }
  }

  /// A petal in the plane of the picture that leaves the head in the direction [lean].
  void flat(_Head h, double lean, List<int> inks, {double long = 1, double wide = .2, double bend = .2, _Shape shape = _lilyLike, double late = 0, double rise = 0, double face = 1.35}) =>
      petals.add(_Petal(h, inks, az: lean > 0 ? pi / 2 : -pi / 2, a0: lean.abs(), a1: lean.abs() + bend, roll: (lean > 0 ? -1 : 1) * face, long: long, wide: wide,
          shape: shape, cup: 1, late: late, rise: rise, bud: .05));

  /// A leaf that leaves the point in the direction [lean] and droops by [bend].
  void leaf(double x, double y, double size, double lean, {double bend = .6, double wide = .22, List<int> inks = _green, double near = -60, double delay = .7, double face = 1.15, _Shape shape = _lilyLike}) =>
      petals.add(_Petal(_Head(x, y, size, near: near, delay: delay), inks,
          az: lean > 0 ? pi / 2 : -pi / 2, a0: lean.abs(), a1: lean.abs() + bend, roll: (lean > 0 ? -1 : 1) * face, wide: wide, shape: shape, cup: 1.2, bud: .05));

  /// A stalk through these points, thickest at the first.
  void stalk(List<Offset> through, {double thick = 6, List<int> inks = _green}) => stalks.add((through, thick, inks));
}

const _green = [0xFF2C9455, 0xFF4CC97B, 0xFFAEEE9C];

/// The light comes from the upper left, over the viewer's shoulder.
const _lx = -.46, _ly = .62, _lz = .64;

/// A bouquet set in words. In pixels from its middle, y downwards.
class Bouquet {
  Bouquet(this.stems, this.k) {
    _plant(_plants, stems);
    final each = <int, List<_Petal>>{};
    for (final p in _plants.petals) {
      (each[p.head.place] ??= []).add(p);
    }
    for (final mine in each.values) {
      for (final (i, p) in mine.indexed) {
        p._turn = i / mine.length;
      }
    }
  }

  /// Leaves room for the text below.
  Bouquet.on(List<Stem> stems, Size screen, double scale) : this(stems, min(min(screen.width * .47, 300), screen.height * .29 * scale) / 100);

  final List<Stem> stems;

  /// Pixels to a hundredth of its half width.
  final double k;
  late final _plants = _Garden(stems.length);

  /// Until it is in full bloom, in seconds.
  static const bloomed = 4.6;
  static const _left = -112.0, _top = -124.0, _right = 112.0, _bottom = 134.0;

  /// When each flower was put in, for those that were changed later.
  late final started = List.filled(stems.length, 0.0);

  /// Where each flower is, how large by now, and in what colour.
  Iterable<(Offset, double, Color)> get lights sync* {
    for (final h in _heads) {
      if (h.place >= 0 && h.parent == null) yield (Offset(h._x, h._y) * k, h.size * h._glow * k, Color(tones[stems[h.place].$2][1]));
    }
  }

  /// The flower at a point, if any.
  int? hit(Offset p) {
    int? best;
    var least = 1.25;
    for (final (i, (x, y, size, _, near, _)) in _places[stems.length]!.indexed) {
      final d = (p / k - Offset(x, y)).distance / size - near * .001;
      if (d < least) {
        least = d;
        best = i;
      }
    }
    return best;
  }

  /// Folds all petals as they are [t] seconds after the words began to gather,
  /// or for good, in full bloom, without it.
  void pose([double? t]) {
    if (t != null) {
      _gust = sin(t * .8);
      _gust2 = sin(t * 1.7);
      _gust3 = cos(t * 1.7);
    }
    for (final h in _heads) {
      h._time = t == null ? 99 : t - (h.place < 0 ? 0 : started[h.place]);
      if (t == null) {
        h
          .._yaw = 0
          .._grown = 1
          .._x = h.x
          .._y = h.y;
      } else {
        final way = _wayOf(h.place), since = h._time - h.delay - (way == Way.grow ? .9 : .3);
        h
          .._yaw = .13 * sin(t * .7 + h.x * .02)
          .._glow = .2 + .8 * _ease(since / 2.1)
          .._grown = way.ready ? 1 : .3 + .7 * _ease(since / 2.1);
        if (way == Way.grow && h.parent == null) {
          final line = _plants.lines[h.place].$1, at = _risen(h._time, h.place) * (line.length - 1), i = min(at.floor(), line.length - 2);
          final on = Offset.lerp(line[i], line[i + 1], at - i)!;
          h
            .._x = on.dx
            .._y = on.dy;
        }
      }
      if (h.parent case final on?) {
        h
          .._x = on._x + (h.x - on.x) * on._grown
          .._y = on._y + (h.y - on.y) * on._grown;
      }
    }
    for (final p in _all) {
      final way = _wayOf(p.head.place), since = p.head._time - p.head.delay;
      final open = t == null
          ? 1.0
          : (1 + .025 * sin(t * 1.1 + p.az)) *
              (way.ready ? 1 : way == Way.petals ? _ease((since - .2 - 2 * p._turn) / 1.3) : _ease((since - .5 - p.late - (way == Way.grow ? .6 : 0)) / 2.2));
      p._pose(open, p.head._yaw);
      final (x1, y1, _) = _place(p, .2, 0, 0);
      final (x2, y2, _) = _place(p, .85, 0, 0);
      final turn = atan2(y2 - y1, x2 - x1);
      if (t == null) p._rest = turn;
      final swung = p.dome != 0 ? 0.0 : turn - p._rest;
      p._swung = swung > pi ? swung - 2 * pi : swung < -pi ? swung + 2 * pi : swung;
    }
  }

  Way _wayOf(int place) => place < 0 ? Way.bloom : flowers[stems[place].$1].way;

  /// How far up its stalk a flower has come that grows with it.
  double _risen(double t, int place) => _ease((t - .1 - .5 * _places[stems.length]![place].$6) / 1.9);

  /// Every word of a flower learns what its way to it is.
  void _send(List<Floret> words) {
    final roots = {
      for (final h in _heads)
        if (h.parent == null && h.place >= 0) h.place: h,
    };
    final counts = <_Petal, int>{};
    for (final f in words) {
      final p = f._petal;
      if (p == null) continue;
      if (counts.update(p, (n) => n + 1, ifAbsent: () => 1) == 1) p._mx = p._my = 0;
      p
        .._mx += f.x
        .._my += f.y;
    }
    counts.forEach((p, n) => p
      .._mx /= n
      .._my /= n);
    for (final f in words) {
      final p = f._petal, root = roots[f.place];
      if (p == null || root == null) continue;
      final size = root.size * k, x = f.x - root.x * k, y = f.y - root.y * k, r = min(1.0, sqrt(x * x + y * y) / size);
      final lot = (sin(f.x * 12.9898 + f.y * 78.233) * 43758.5453) % 1;
      final (from, lasts) = switch (_wayOf(f.place)) {
        Way.petals => (.1 + 2 * p._turn, .3),
        Way.sweep => (1.9 * ((atan2(x, -y) / (2 * pi)) % 1) + .1 * lot, .55),
        Way.drift => (1.5 * p._turn, 1.5),
        Way.burst => (.25 + .15 * lot, 1.9),
        Way.whirl => (.5 * lot + .8 * r, 1.7),
        Way.sparkle => (2.2 * lot, .6),
        Way.wind => (.5 * lot + .5 * (1 - x / size).clamp(0, 2), 1.5),
        Way.rain => (.5 * lot + .7 * (1 - y / size).clamp(0, 2), 1.0),
        _ => (0.0, 0.0),
      };
      f
        ..way = _wayOf(f.place)
        .._from = root.delay + from
        .._lasts = lasts
        .._ox = x
        .._oy = y
        .._lot = lot;
    }
  }

  /// Puts a word where its way has led it by now, before it has arrived.
  void _lead(Floret f) {
    final q = (f._petal!.head._time - f._from) / f._lasts;
    if (q >= 1) return;
    if (q <= 0) {
      f.seen = 0;
      if (f.way == Way.petals) return;
    } else {
      f.seen = min(1, q * 2.5);
    }
    final v = q <= 0 ? 0.0 : 1 - pow(1 - q, 3).toDouble(), left = 1 - v, own = f._lot * 2 - 1;
    switch (f.way) {
      case Way.sweep:
        f
          ..nowX -= f._ox * .55 * left
          ..nowY -= f._oy * .55 * left
          ..nowSize *= 1 + .9 * left;
      case Way.drift:
        final p = f._petal, a = left * (p.seed.isEven ? 1.9 : -1.9), c = cos(a), s = sin(a), dx = f.nowX - p._mx, dy = f.nowY - p._my;
        final mx = p._mx - (f.x - f._ox), my = p._my - (f.y - f._oy), far = left * k * 95 / (sqrt(mx * mx + my * my) + 1);
        f
          ..nowX = p._mx + dx * c - dy * s + mx * far + sin(q * 6 + p.seed) * 9 * k * left
          ..nowY = p._my + dx * s + dy * c + my * far - 46 * k * left
          ..nowTurn += a;
      case Way.burst:
        // Out fast and too far, then back to its place.
        final wide = q <= 0 ? 0.0 : q < .35 ? 1.75 * (1 - pow(1 - q / .35, 3)) : 1 + .75 * (1 - _ease((q - .35) / .65));
        final a = (1 - _ease(q)) * .9 * own;
        f
          ..nowX += f._ox * (wide * cos(a) - 1) - f._oy * wide * sin(a)
          ..nowY += f._oy * (wide * cos(a) - 1) + f._ox * wide * sin(a)
          ..nowTurn += a * 2;
      case Way.whirl:
        final a = -left * 5, wide = 1 + left * (.5 + .8 * f._lot), c = cos(a) * wide, s = sin(a) * wide;
        f
          ..nowX += f._ox * (c - 1) - f._oy * s
          ..nowY += f._oy * (c - 1) + f._ox * s
          ..nowTurn += a;
      case Way.sparkle:
        f.nowSize *= q <= 0 ? .1 : q < .4 ? .1 + 2.3 * q / .4 : 2.4 - 1.4 * _ease((q - .4) / .6);
      case Way.wind:
        f
          ..nowX -= left * (130 + 60 * f._lot) * k
          ..nowY += sin(q * 5 + own * 2) * 26 * k * left
          ..nowTurn += sin(q * 7 + own * 3) * left;
      case Way.rain:
        f
          ..nowY -= left * (120 + 50 * f._lot) * k
          ..nowX += sin(q * 6 + own * 6) * 7 * k * left
          ..nowTurn += own * left;
      default:
    }
  }

  static double _ease(double v) => v <= 0 ? 0 : v >= 1 ? 1 : v * v * v * (v * (v * 6 - 15) + 10);

  late final _all = [..._plants.petals, ..._plants.threads];
  late final _heads = {
    for (final p in _all) ...[?p.head.parent, p.head],
  };

  /// A point of a petal on the screen, and how near it is.
  (double, double, double) _place(_Petal p, double s, double u, double v) {
    final h = p.head;
    double x, y, z;
    if (p.dome != 0) {
      x = u * p._caz + v * p._saz;
      z = v * p._caz - u * p._saz;
      y = s;
    } else {
      final a = p._b0 + p._db * s, ca = cos(a), sa = sin(a);
      final r = p.from + p.long * (p._cb0 - ca) / p._db - v * ca;
      y = p.rise + p.long * (sa - p._sb0) / p._db + v * sa;
      x = r * p._saz + u * p._caz;
      z = r * p._caz - u * p._saz;
    }
    final up = y * h._ct - z * h._st, near = y * h._st + z * h._ct, size = h.size * h._grown;
    return ((h._x + size * (x * h._cl + up * h._sl)) * k, (h._y - size * (up * h._cl - x * h._sl)) * k, h.near + near * h.size);
  }

  /// Moves a word to where it is [t] seconds after they began to gather. Call
  /// [pose] first. All of this is done for every word in every frame, so it is
  /// written out rather than built on [_place].
  void move(Floret f, double t) {
    final p = f._petal;
    // All of it sways in the wind, the more the higher.
    final wind = (_bottom * k - f.y) * .012 * (_gust + .5 * (_gust2 * f._sway2 + _gust3 * f._sway));
    if (p == null) {
      final seen = (t - f.appears) / .35;
      f
        ..nowX = f.x + wind
        ..nowY = f.y
        ..nowTurn = f.turn
        ..nowSize = f.size
        ..seen = seen < 0 ? 0 : seen > 1 ? 1 : seen;
      return;
    }
    final h = p.head, grown = h._grown, size = h.size * grown;
    double x, y, z;
    if (p.dome != 0) {
      x = f.u * p._caz + f.v * p._saz;
      z = f.v * p._caz - f.u * p._saz;
      y = f.s;
    } else {
      final a = p._b0 + p._db * f.s, ca = cos(a), sa = sin(a), r = p.from + p.long * (p._cb0 - ca) / p._db - f.v * ca;
      y = p.rise + p.long * (sa - p._sb0) / p._db + f.v * sa;
      x = r * p._saz + f.u * p._caz;
      z = r * p._caz - f.u * p._saz;
    }
    final up = y * h._ct - z * h._st;
    f
      ..nowX = (h._x + size * (x * h._cl + up * h._sl)) * k + f._dx * grown + wind
      ..nowY = (h._y - size * (up * h._cl - x * h._sl)) * k + f._dy * grown
      ..nowTurn = f.turn + p._swung
      ..nowSize = f.size * (.25 + .75 * grown)
      ..seen = 1;
    if (h._time < bloomed && f.way.index >= Way.petals.index) _lead(f);
  }

  double _gust = 0, _gust2 = 0, _gust3 = 0;

  /// The words, once [lay] is through.
  List<Floret>? words;

  /// Lays the words, whose [widths] are as for a [Typesetter], as small as
  /// [least] if that takes no more than [most]. Each piece is laid the same way
  /// every time, whatever the rest of the bouquet is like.
  ///
  /// This takes far longer than a frame lasts, so it is done step by step.
  Iterable<void> lay(Map<int, double> widths, {required double least, int most = 1700}) sync* {
    Typesetter setter(int seed) => Typesetter(widths, Random(seed), lead: .62);
    pose();
    const step = 1.5; // pixels to a cell
    final w = ((_right - _left) * k / step).ceil(), h = ((_bottom - _top) * k / step).ceil();
    final ox = _left * k, oy = _top * k, n = w * h;
    final owner = Int16List(n)..fillRange(0, n, -1), deep = Float32List(n)..fillRange(0, n, -1e9);
    final along = Float32List(n), across = Float32List(n), light = Float32List(n);
    for (var i = 0; i < _plants.petals.length; i++) {
      _raster(_plants.petals[i], i, (x, y, z, s, t, l) {
        final cx = ((x - ox) / step).floor(), cy = ((y - oy) / step).floor();
        if (cx < 0 || cy < 0 || cx >= w || cy >= h) return;
        final c = cy * w + cx;
        if (deep[c] >= z) return;
        deep[c] = z;
        owner[c] = i;
        along[c] = s;
        across[c] = t;
        light[c] = l;
      }, step);
      yield null;
    }
    final area = owner.where((o) => o >= 0).length * step * step;
    var size = max(least, sqrt(area * _crowd / most));
    while (true) {
      final out = <Floret>[];
      for (final _ in _fill(out, setter, size, step, w, h, owner, deep, along, across, light)) {
        yield null;
      }
      if (out.length <= most) {
        _send(out);
        words = out;
        return;
      }
      size *= max(1.04, sqrt(out.length / most));
    }
  }

  /// How many words of size 1 go into an area of 1, about.
  static const _crowd = .55;

  Iterable<void> _fill(List<Floret> out, Typesetter Function(int) setter, double size, double step, int w, int h, Int16List owner, Float32List deep,
      Float32List along, Float32List across, Float32List light) sync* {
    final ox = _left * k, oy = _top * k, n = w * h, lit = Float32List(n);
    // Whatever lies farther keeps clear of the rim of what lies nearer.
    final gap = max(1, (size * .3 / step).round());
    final heads = [for (final p in _plants.petals) p.head];
    final cells = <int, List<int>>{}, piece = Int32List(n)..fillRange(0, n, -1);
    for (var y = 0; y < h; y++) {
      if (y % 24 == 0) yield null;
      for (var x = 0; x < w; x++) {
        final c = y * w + x, i = owner[c];
        if (i < 0) continue;
        var clear = true, shade = 1.0;
        for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, 1), (1, -1), (-1, -1)]) {
          final nx = x + dx * gap, ny = y + dy * gap;
          if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
          final o = ny * w + nx;
          if (owner[o] >= 0 && owner[o] != i && deep[o] > deep[c]) {
            clear = false;
            break;
          }
          // And in its shadow, a deeper one if it is another flower's.
          for (final far in const [2, 4, 6]) {
            final sx = x + dx * gap * far, sy = y + dy * gap * far;
            if (sx < 0 || sy < 0 || sx >= w || sy >= h) break;
            final o = sy * w + sx, j = owner[o];
            if (j < 0 || j == i || deep[o] <= deep[c]) continue;
            if (heads[j].place != heads[i].place) {
              shade = min(shade, far == 2 ? .38 : far == 4 ? .58 : .78);
            } else if (far == 2) {
              shade = min(shade, identical(heads[j], heads[i]) ? .74 : .66);
            }
          }
        }
        if (!clear) continue;
        lit[c] = light[c] * shade;
        final p = _plants.petals[i], id = i * 8 + ((across[c] + 1) / 2 * p.parts).floor().clamp(0, p.parts - 1);
        piece[c] = id;
        (cells[id] ??= []).add(c);
      }
    }
    for (final MapEntry(key: id, value: mine) in cells.entries) {
      yield null;
      if (mine.length * step * step < size * size * 1.2) continue; // too little for a word
      final p = _plants.petals[id ~/ 8];
      // The words run along the longer side of the piece.
      var mx = 0.0, my = 0.0;
      for (final c in mine) {
        mx += c % w;
        my += c ~/ w;
      }
      mx /= mine.length;
      my /= mine.length;
      var xx = 0.0, yy = 0.0, xy = 0.0;
      for (final c in mine) {
        final dx = c % w - mx, dy = c ~/ w - my;
        xx += dx * dx;
        yy += dy * dy;
        xy += dx * dy;
      }
      final spread = sqrt((xx - yy) * (xx - yy) + 4 * xy * xy) / (xx + yy + 1);
      var angle = p.dome != 0 ? 0.0 : spread > .22 ? .5 * atan2(2 * xy, xx - yy) : p._rest;
      while (angle > pi / 2) {
        angle -= pi;
      }
      while (angle <= -pi / 2) {
        angle += pi;
      }
      final ca = cos(angle), sa = sin(angle), px = ox + (mx + .5) * step, py = oy + (my + .5) * step;
      var l = 1e9, r = -1e9, tp = 1e9, b = -1e9;
      for (final c in mine) {
        final dx = (c % w - mx) * step, dy = (c ~/ w - my) * step, x = dx * ca + dy * sa, y = dy * ca - dx * sa;
        l = min(l, x);
        r = max(r, x);
        tp = min(tp, y);
        b = max(b, y);
      }
      final thin = mine.length * step * step / (r - l + step) < size * 2.2;
      int cell(double x, double y) {
        final cx = ((px + x * ca - y * sa - ox) / step).floor(), cy = ((py + x * sa + y * ca - oy) / step).floor();
        return cx < 0 || cy < 0 || cx >= w || cy >= h ? -1 : cy * w + cx;
      }

      for (final slot in setter(p.seed * 8 + id % 8).strew(Rect.fromLTRB(l - step, tp - step, r + step, b + step), thin ? size * .86 : size, (x, y) {
        final c = cell(x, y);
        return c >= 0 && piece[c] == id;
      }, within: .7, crowd: .06, fine: thin)) {
        final c = cell(slot.x, slot.y);
        if (c < 0 || owner[c] != id ~/ 8) continue;
        final x = px + slot.x * ca - slot.y * sa, y = py + slot.x * sa + slot.y * ca, s = along[c], side = across[c];
        double u, v, at;
        if (p.dome != 0) {
          u = p.long * s * cos(side * pi);
          v = p.long * s * sin(side * pi);
          at = p.rise + p.dome * (1 - s * s);
        } else {
          at = s;
          (u, v) = p._bent(s, side * p.wide * p.shape.$1(s), side);
        }
        final (red, green, blue) = _ink(p.inks, s, piece[c] == id ? lit[c] : light[c] * .74);
        final f = Floret._(slot.phrase, x, y, slot.size, Part.text, p, at, u, v, red, green, blue, tone: slot.tone, turn: angle);
        final (fx, fy, _) = _place(p, at, u, v);
        f
          .._dx = x - fx
          .._dy = y - fy;
        out.add(f);
      }
    }
    for (final p in _plants.threads) {
      final t = setter(p.seed);
      final (x1, y1, _) = _place(p, 0, 0, 0);
      final (x2, y2, _) = _place(p, 1, 0, 0);
      final long = sqrt(pow(x2 - x1, 2) + pow(y2 - y1, 2));
      final word = t.any(long / size), high = min(size * 1.25, long / t.widths[word]!);
      final (x, y, _) = _place(p, .55, 0, 0);
      final flip = p._rest.abs() > pi / 2;
      final (r, g, b) = _ink(p.inks, .7, 1);
      out.add(Floret._(word, x, y, high, Part.berry, p, .55, 0, 0, r, g, b, turn: p._rest + (flip ? pi : 0)));
    }
    for (final (i, (through, thick, inks)) in _plants.stalks.indexed) {
      final of = _plants.lines.indexWhere((l) => l.$2 == i);
      _stalk(out, setter(i), through, thick * k, inks, size, of >= 0 && _wayOf(of) == Way.grow ? of : -1, (x, y) {
        final cx = ((x - ox) / step).floor(), cy = ((y - oy) / step).floor();
        return cx < 0 || cy < 0 || cx >= w || cy >= h || owner[cy * w + cx] < 0;
      });
    }
  }

  /// Words in a row or two along a curve, wherever nothing lies before it. It
  /// may be the stalk that the flower [lifts] comes up with.
  void _stalk(List<Floret> out, Typesetter t, List<Offset> through, double thick, List<int> inks, double size, int lifts, bool Function(double, double) free) {
    final line = _curve(through), rows = max(1, (thick / (size * .74)).round()), high = min(size * 1.15, thick / rows * 1.3);
    final total = [for (var i = 1; i < line.length; i++) (line[i] - line[i - 1]).distance].fold(0.0, (a, b) => a + b) * k;
    for (var row = 0; row < rows; row++) {
      final off = (row - (rows - 1) / 2) * thick / rows;
      var i = 0, gone = 0.0, next = row * high * 1.3;
      while (true) {
        final word = t.any(7), long = t.widths[word]! * high * .94, middle = next + long / 2;
        if (next + long > total) break;
        while (i < line.length - 2 && gone + (line[i + 1] - line[i]).distance * k < middle) {
          gone += (line[i + 1] - line[i]).distance * k;
          i++;
        }
        final a = line[i] * k, d = (line[i + 1] - line[i]) * k, at = a + d * ((middle - gone) / d.distance);
        next += long;
        var turn = atan2(d.dy, d.dx);
        final x = at.dx - sin(turn) * off, y = at.dy + cos(turn) * off, cx = cos(turn) * long * .4, cy = sin(turn) * long * .4;
        if (!free(x, y) || !free(x - cx, y - cy) || !free(x + cx, y + cy)) continue;
        if (turn.abs() > pi / 2) turn += turn > 0 ? -pi : pi;
        final up = middle / total;
        final (r, g, b) = _ink(inks, .25 + .6 * up, rows == 1 ? .85 : 1 - .45 * row / (rows - 1));
        out.add(Floret._(word, x, y, high, Part.plate, null, 0, 0, 0, r, g, b, turn: turn, tone: min(1, up * 5 + .1), appears: lifts < 0 ? .3 + 1.3 * up : _when(up, lifts)));
      }
    }
  }

  /// When a flower that grows with its stalk has come [up] that far.
  double _when(double up, int place) {
    var a = 0.0, b = 4.0;
    for (var i = 0; i < 12; i++) {
      final m = (a + b) / 2;
      _risen(m, place) < up ? a = m : b = m;
    }
    return b;
  }

  /// A smooth line through all the points.
  static List<Offset> _curve(List<Offset> p) {
    Offset at(int i) => p[i.clamp(0, p.length - 1)];
    return [
      for (var i = 0; i < p.length - 1; i++)
        for (var j = 0; j < 16; j++)
          () {
            final t = j / 16, a = at(i - 1), b = at(i), c = at(i + 1), d = at(i + 2);
            return (b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * (t * t) + (b * 3 - a - c * 3 + d) * (t * t * t)) * .5;
          }(),
      p.last,
    ];
  }

  static (double, double, double) _ink(List<int> inks, double s, double light) {
    final x = s.clamp(0.0, 1.0) * (inks.length - 1), i = min(x.floor(), inks.length - 2), f = x - i;
    double channel(int shift) {
      final a = inks[i] >> shift & 255, b = inks[i + 1] >> shift & 255, c = a + (b - a) * f;
      // In full light a little paler, in the shade darker.
      return light > 1 ? c + (255 - c) * min(1, light - 1) : c * light;
    }

    return (channel(16), channel(8), channel(0));
  }

  /// Walks over all the cells of a petal.
  void _raster(_Petal p, int id, void Function(double x, double y, double z, double s, double t, double light) put, double step) {
    final ns = p.dome != 0 ? 8 : 14, nt = p.dome != 0 ? 24 : 10;
    final pts = List.generate((ns + 1) * (nt + 1), (n) {
      final s = n ~/ (nt + 1) / ns, t = n % (nt + 1) / nt * 2 - 1;
      if (p.dome != 0) return _place(p, p.rise + p.dome * (1 - s * s), p.long * s * cos(t * pi), p.long * s * sin(t * pi));
      final (u, v) = p._bent(s, t * p.wide * p.shape.$1(s), t);
      return _place(p, s, u, v);
    });
    final there = p.shape.$2;
    void triangle(int a, int b, int c, (double, double) pa, (double, double) pb, (double, double) pc) {
      final (ax, ay, az) = pts[a];
      final (bx, by, bz) = pts[b];
      final (cx, cy, cz) = pts[c];
      final area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay);
      if (area.abs() < 1e-6) return;
      // Which way it faces; y points down on the screen.
      var nx = (by - ay) * (cz - az) * k - (bz - az) * k * (cy - ay), ny = (bz - az) * k * (cx - ax) - (bx - ax) * (cz - az) * k, nz = area;
      final long = sqrt(nx * nx + ny * ny + nz * nz) * (nz < 0 ? -1 : 1);
      nx /= long;
      ny /= long;
      nz /= long;
      final lit = max(0.0, nx * _lx - ny * _ly + nz * _lz);
      final x0 = (min(ax, min(bx, cx)) / step).floor(), x1 = (max(ax, max(bx, cx)) / step).ceil();
      final y0 = (min(ay, min(by, cy)) / step).floor(), y1 = (max(ay, max(by, cy)) / step).ceil();
      for (var j = y0; j <= y1; j++) {
        for (var i = x0; i <= x1; i++) {
          final x = (i + .5) * step, y = (j + .5) * step;
          final wb = ((x - ax) * (cy - ay) - (cx - ax) * (y - ay)) / area, wc = ((bx - ax) * (y - ay) - (x - ax) * (by - ay)) / area, wa = 1 - wb - wc;
          if (wa < -.02 || wb < -.02 || wc < -.02) continue;
          final s = wa * pa.$1 + wb * pb.$1 + wc * pc.$1, t = wa * pa.$2 + wb * pb.$2 + wc * pc.$2;
          if (there != null && !there(s, t)) continue;
          put(x, y, wa * az + wb * bz + wc * cz, s, t, .6 + .56 * lit);
        }
      }
    }

    for (var i = 0; i < ns; i++) {
      for (var j = 0; j < nt; j++) {
        final a = i * (nt + 1) + j, b = a + 1, c = a + nt + 1, d = c + 1;
        (double, double) at(int n) => (n ~/ (nt + 1) / ns, n % (nt + 1) / nt * 2 - 1);
        triangle(a, b, c, at(a), at(b), at(c));
        triangle(b, d, c, at(b), at(d), at(c));
      }
    }
  }
}

// The flowers themselves. Each head is about 1 in radius.

const _gold = [0xFFFFE169, 0xFFFFB81E, 0xFFE88A0C];

void _rose(_Garden g, _Head h, List<int> tone) {
  final inks = _rimmed(tone);
  g.ring(h, 3, inks, long: .62, wide: .3, a0: .1, a1: .02, cup: 3.4, from: .07, rise: .28, parts: 2, late: .9);
  g.ring(h, 4, inks, turn: .6, long: .7, wide: .4, a0: .22, a1: .25, cup: 2.5, from: .12, rise: .18, parts: 2, late: .7);
  g.ring(h, 5, inks, turn: .2, long: .82, wide: .48, a0: .42, a1: .75, cup: 1.7, from: .14, rise: .1, parts: 3, late: .4);
  g.ring(h, 5, inks, turn: .85, long: .92, wide: .56, a0: .7, a1: 1.35, cup: 1.1, from: .14, parts: 3, late: .2);
  g.ring(h, 6, inks, turn: .3, long: 1.02, wide: .58, a0: 1.05, a1: 1.85, cup: .7, from: .12, rise: -.05, parts: 2);
}

void _tulip(_Garden g, _Head h, List<int> tone) {
  final inks = [tone[0], tone[1], tone[1], tone[2]];
  g.ring(h, 3, inks, turn: pi / 3, long: 1.62, wide: .5, a0: .74, a1: -.3, cup: 1.7, rise: .02, shape: _ovalLike);
  g.ring(h, 3, inks, long: 1.52, wide: .56, a0: 1.08, a1: -.36, cup: 1.3, shape: _ovalLike, late: .15);
}

void _daisy(_Garden g, _Head h, List<int> tone) {
  g.ring(h, 13, tone, long: .78, wide: .125, a0: 1.3, a1: 1.75, from: .24, shape: _daisyLike, cup: 1.5);
  g.middle(h, .3, .17, _gold);
}

void _sunflower(_Garden g, _Head h, List<int> tone) {
  g.ring(h, 15, tone, long: .64, wide: .14, a0: 1.25, a1: 1.75, from: .4, rise: -.02, shape: _lilyLike, vary: .06, cup: 1.4);
  g.ring(h, 15, tone, turn: pi / 15, long: .56, wide: .13, a0: .95, a1: 1.5, from: .4, shape: _lilyLike, vary: .06, late: .3, cup: 1.4);
  g.middle(h, .45, .15, const [0xFFD9A03C, 0xFF7E4720, 0xFF9C5A26], rise: .02);
}

void _lotus(_Garden g, _Head h, List<int> tone) {
  final inks = [tone[2], tone[2], tone[1], tone[1]];
  g.middle(h, .2, .1, _gold, rise: .3);
  g.ring(h, 6, inks, long: .9, wide: .22, a0: .25, a1: .3, cup: 1.6, from: .1, shape: _lilyLike, late: .8);
  g.ring(h, 8, inks, turn: .3, long: .98, wide: .25, a0: .55, a1: .6, cup: 1.5, from: .1, shape: _lilyLike, late: .5);
  g.ring(h, 9, inks, turn: .1, long: 1.0, wide: .27, a0: .95, a1: .9, cup: 1.4, from: .1, shape: _lilyLike, late: .2);
  g.ring(h, 9, inks, turn: .45, long: 1.0, wide: .28, a0: 1.4, a1: 1.2, cup: 1.2, from: .1, shape: _lilyLike);
}

void _sakura(_Garden g, _Head h, List<int> tone) {
  final inks = _rimmed(tone);
  g.ring(h, 5, [tone[0], tone[1], ...inks.sublist(3)], turn: h.lean * 1.2 + pi, long: .95, wide: .48, a0: 1.1, a1: 1.6, from: .06, shape: _cherryLike, cup: .8);
  g.thread(h, 8, [tone[0], 0xFFFFD36A], long: .42, a0: .7, a1: 1.1, turn: .3);
}

void _lily(_Garden g, _Head h, List<int> tone) {
  final inks = [0xFF9ECB6B, Color.lerp(Color(tone[1]), const Color(0xFFFF8DBB), tone[1] == 0xFFFFFFFF ? .75 : 0)!.toARGB32(), tone[2], tone[2]];
  g.ring(h, 3, inks, turn: pi / 3, long: 1.3, wide: .27, a0: .5, a1: 2.0, cup: .9, from: .04, shape: _lilyLike);
  g.ring(h, 3, inks, long: 1.3, wide: .33, a0: .45, a1: 1.95, cup: .9, from: .04, shape: _lilyLike, late: .2);
  g.thread(h, 6, const [0xFFC9E68A, 0xFFFF9A3C], long: .85, a0: .3, a1: .75, turn: .2);
}

void _peony(_Garden g, _Head h, List<int> tone) {
  final inks = _rimmed(tone);
  g.ring(h, 5, inks, long: .55, wide: .26, a0: .1, a1: .3, cup: 2.6, from: .08, rise: .25, wave: .05, parts: 2, late: .9, vary: .1);
  g.ring(h, 7, inks, turn: .4, long: .68, wide: .32, a0: .3, a1: .55, cup: 2.0, from: .14, rise: .16, wave: .06, parts: 2, late: .7, vary: .1);
  g.ring(h, 8, inks, turn: .15, long: .8, wide: .36, a0: .55, a1: .9, cup: 1.5, from: .16, rise: .08, wave: .06, parts: 2, late: .4, vary: .08);
  g.ring(h, 8, inks, turn: .55, long: .9, wide: .42, a0: .85, a1: 1.35, cup: 1.1, from: .16, wave: .06, parts: 2, late: .2, vary: .06);
  g.ring(h, 7, inks, turn: .2, long: 1.02, wide: .52, a0: 1.2, a1: 1.8, cup: .8, from: .14, rise: -.06, wave: .05, parts: 2);
}

void _orchid(_Garden g, _Head h, List<int> tone) {
  final petal = [tone[2], tone[1], tone[1]];
  const lip = [0xFFFFD23F, 0xFFE0218A, 0xFFFF5FB8];
  g.ring(h, 3, petal, turn: pi, long: .98, wide: .29, a0: 1.35, a1: 1.6, from: .04, shape: _ovalLike, cup: .6);
  for (final side in const [-1, 1]) {
    g.petals.add(_Petal(h, petal, az: pi - side * 1.25, long: 1.02, wide: .5, a0: 1.2, a1: 1.6, from: .04, rise: .06, shape: _ovalLike, cup: .5, late: .2));
    g.petals.add(_Petal(h, lip, az: side * .75, long: .36, wide: .13, a0: .5, a1: .9, from: .04, rise: .1, shape: _ovalLike, cup: 2, late: .4));
  }
  g.petals.add(_Petal(h, lip, long: .56, wide: .2, a0: .8, a1: 1.7, from: .02, rise: .1, cup: 1.4, late: .4));
}

void _cornflower(_Garden g, _Head h, List<int> tone) {
  g.ring(h, 9, tone, long: .9, wide: .27, a0: .85, a1: 1.45, from: .12, shape: _toothedLike, cup: 1.8);
  g.ring(h, 7, [tone[0], tone[1], tone[1]], turn: .3, long: .5, wide: .14, a0: .4, a1: .9, from: .08, rise: .12, shape: _toothedLike, cup: 2, late: .4);
  g.thread(h, 7, const [0xFF8A4BE8, 0xFFE58CFF], long: .34, a0: .15, a1: .4, rise: .16);
}

/// The colours of the [i]th of many little flowers: they take turns in being
/// pale, or one could not tell them from each other.
List<int> _among(List<int> tone, int i) {
  final full = Color.lerp(Color(tone[1]), Color(tone[2]), i % 3 * .48)!.toARGB32();
  return [Color.lerp(Color(tone[0]), Color(full), .5)!.toARGB32(), full, full];
}

void _hydrangea(_Garden g, _Head h, List<int> tone) {
  // Many little flowers on a ball.
  final n = g.many > 3 ? 11 : 15;
  for (var i = 0; i < n; i++) {
    final z = 1 - .95 * (i + .4) / n, a = i * 2.39996, side = sqrt(1 - z * z);
    final one = _Head.round(h, side * cos(a), side * sin(a) * .96, z, .76, g.many > 3 ? .42 : .37, later: .9 * (1 - z));
    g.ring(one, 4, _among(tone, i), turn: a, long: .92, wide: .4, a0: 1.3, a1: 1.5, from: .12, shape: _ovalLike);
    g.middle(one, .17, .12, const [0xFFFFF6C4, 0xFFFFE07A], rise: .06);
  }
}

/// A spike of small petals along the axis of the head.
void _spike(_Garden g, _Head h, List<int> tone, double from, double to, int rows, {int n = 5, double long = .3, double wide = .1}) {
  for (var i = 0; i < rows; i++) {
    final k = i / (rows - 1), slim = 1 - .55 * k * k;
    g.ring(h, n, tone, turn: i * .63, long: long * slim, wide: wide * slim, a0: .75 - .35 * k, a1: 1.15 - .6 * k, from: .03, rise: from + (to - from) * k, shape: _ovalLike, late: .5 * k);
  }
}

void _lavender(_Garden g, _Head h, List<int> tone) {
  for (final (dx, up, lean) in const [(0.0, .12, 0.0), (-.44, -.14, -.24), (.44, -.18, .24)]) {
    final one = _Head.on(h, dx, up, dx == 0 ? .3 : 0, 1, tilt: .3, lean: h.lean * .5 + lean, later: dx == 0 ? 0 : .3);
    _spike(g, one, [tone[1], tone[1], tone[2]], -.7, .9, g.many > 3 ? 8 : 11, long: .34, wide: .125);
    if (dx != 0) g.stalk([Offset(h.x + h.size * dx * .2, h.y + h.size * 1.35), Offset(h.x + h.size * dx * .62, h.y + h.size * .8), Offset(h.x + h.size * dx * .82, h.y + h.size * .45)], thick: 4);
  }
}

void _snowdrop(_Garden g, _Head h, List<int> tone) {
  for (final (dx, up, side, size) in const [(.3, .78, 1.0, 1.0), (-.52, .42, -1.0, .88), (.62, -.12, 1.0, .74)]) {
    final bell = _Head.on(h, dx, up, size * .2, size * .86, tilt: -.25, lean: pi - side * .22, later: (1 - size) * 2);
    g.ring(bell, 3, [tone[1], tone[2], tone[2]], turn: pi / 3, long: 1.05, wide: .3, a0: .78, a1: .22, cup: 1.1, shape: _ovalLike, from: .03);
    g.ring(bell, 3, [tone[2], tone[2], 0xFF58C46E, tone[2]], long: .72, wide: .25, a0: .3, a1: .12, cup: 2, shape: _ovalLike, from: .03);
    g.middle(_Head.on(h, dx, up + .07 * size, size * .2, size * .15, tilt: .3), 1, .9, _green);
    // The stalk bends over under its weight.
    final x = h.x + h.size * dx, y = h.y - h.size * up;
    g.stalk([Offset(h.x, h.y + h.size * 1.3), Offset(h.x + h.size * dx * .15, h.y + h.size * (.5 - up)), Offset(x - side * h.size * .2, y - h.size * .24), Offset(x, y - h.size * .1)], thick: 4);
  }
}

void _poppy(_Garden g, _Head h, List<int> tone) {
  final inks = [0xFF5A2140, tone[0], tone[1], tone[1], tone[2]];
  g.ring(h, 3, inks, turn: pi / 3, long: 1.05, wide: .72, a0: 1.0, a1: 1.5, cup: .8, from: .05, wave: .07, parts: 2);
  g.ring(h, 3, inks, long: .98, wide: .7, a0: .78, a1: 1.3, cup: .9, from: .05, wave: .07, parts: 2, late: .25);
  g.middle(h, .17, .2, const [0xFFD5F0A0, 0xFF7FBF5F, 0xFF4F9A4A], rise: .12);
  g.thread(h, 16, const [0xFF8D7BC0, 0xFFD9CBFF], long: .42, a0: .85, a1: 1.2, from: .08, rise: .05);
}

void _carnation(_Garden g, _Head h, List<int> tone) {
  final inks = _rimmed(tone);
  // The green cup it comes out of.
  g.ring(h, 4, _green, long: .62, wide: .2, a0: -.35, a1: .1, cup: 3, from: .2, rise: -.95, shape: _ovalLike);
  g.ring(h, 5, inks, long: .62, wide: .32, a0: .1, a1: .35, cup: 2.2, from: .05, rise: .1, shape: _fringedLike, wave: .1, late: .8);
  g.ring(h, 7, inks, turn: .4, long: .74, wide: .36, a0: .35, a1: .75, cup: 1.8, from: .08, rise: .05, shape: _fringedLike, wave: .11, late: .5);
  g.ring(h, 8, inks, turn: .1, long: .88, wide: .4, a0: .65, a1: 1.2, cup: 1.3, from: .08, shape: _fringedLike, wave: .1, late: .25);
  g.ring(h, 9, inks, turn: .5, long: 1.0, wide: .42, a0: .95, a1: 1.65, cup: 1, from: .08, rise: -.05, shape: _fringedLike, wave: .09);
}

void _dahlia(_Garden g, _Head h, List<int> tone) {
  for (final (i, (n, long, wide, a)) in const [(14, .78, .17, 1.5), (14, .7, .16, 1.22), (12, .6, .145, .95), (10, .48, .125, .68), (7, .36, .11, .4)].indexed) {
    g.ring(h, n, tone, turn: i * .225, long: long, wide: wide, a0: a - .1, a1: a + .1, cup: 2.4, from: .26 - i * .04, rise: i * .05, shape: _ovalLike, late: i * .18);
  }
  g.middle(h, .1, .1, [tone[2], tone[1], tone[0]], rise: .34);
}

void _gerbera(_Garden g, _Head h, List<int> tone) {
  g.ring(h, 17, tone, long: .74, wide: .12, a0: 1.38, a1: 1.68, from: .27, shape: _daisyLike, cup: 1.4);
  g.ring(h, 17, tone, turn: pi / 17, long: .58, wide: .11, a0: 1.12, a1: 1.4, from: .25, shape: _daisyLike, cup: 1.4, late: .2);
  g.ring(h, 16, [tone[2], tone[2], tone[2]], long: .2, wide: .05, a0: .7, a1: 1, from: .2, rise: .06, shape: _daisyLike, late: .4);
  g.middle(h, .21, .1, const [0xFFD7E87A, 0xFF9A5A2A, 0xFF7E3F22], rise: .06);
}

void _chrysanthemum(_Garden g, _Head h, List<int> tone) {
  for (final (i, (n, long, a0, a1)) in const [(17, .92, 1.5, 1.95), (16, .86, 1.25, 1.6), (15, .78, 1.0, 1.1), (13, .68, .78, .55), (10, .56, .55, .05), (6, .42, .32, -.3)].indexed) {
    g.ring(h, n, tone, turn: i * .21, long: long, wide: .085, a0: a0, a1: a1, cup: 3, from: .1, rise: i * .03, shape: _daisyLike, late: i * .15, vary: .07);
  }
}

void _narcissus(_Garden g, _Head h, List<int> tone) {
  const cup = [0xFFFFB21E, 0xFFFF9A1A, 0xFFFF6A1F];
  g.ring(h, 3, [tone[0], tone[1], tone[2]], turn: pi / 3, long: 1.0, wide: .33, a0: 1.3, a1: 1.6, from: .08, shape: _ovalLike, cup: .5);
  g.ring(h, 3, [tone[0], tone[1], tone[2]], long: 1.0, wide: .35, a0: 1.2, a1: 1.5, from: .08, shape: _ovalLike, cup: .5, late: .15);
  g.ring(h, 7, cup, turn: .2, long: .5, wide: .2, a0: .12, a1: .75, from: .18, rise: .02, cup: 3, shape: _toothedLike, late: .35, wave: .02);
  g.ring(h, 7, cup, turn: .65, long: .47, wide: .2, a0: .12, a1: .7, from: .17, rise: .02, cup: 3, late: .35);
  g.thread(h, 5, const [0xFFFFE98C, 0xFFFFF3B8], long: .36, a0: .1, a1: .3, rise: .1);
}

void _iris(_Garden g, _Head h, List<int> tone) {
  final fall = [0xFFFFC83A, 0xFFFFE27A, tone[1], tone[1], tone[2]];
  g.petals.add(_Petal(h, fall, long: 1.35, wide: .46, a0: .95, a1: 2.75, cup: .7, from: .04, wave: .04));
  for (final side in const [-1, 1]) {
    g.petals.add(_Petal(h, fall, az: side * 1.72, long: 1.35, wide: .42, a0: .9, a1: 2.6, roll: side * -.85, cup: .6, from: .04, wave: .05));
  }
  g.ring(h, 3, [tone[0], tone[1], tone[2]], turn: pi / 3, long: 1.3, wide: .48, a0: .5, a1: -.55, cup: 1.5, from: .04, rise: .05, wave: .04, late: .3);
  g.ring(h, 3, [tone[2], tone[1]], long: .5, wide: .12, a0: .7, a1: 1.5, cup: 2, rise: .1, shape: _ovalLike, late: .4);
}

void _magnolia(_Garden g, _Head h, List<int> tone) {
  final inks = [tone[0], tone[1], tone[2], tone[2]];
  g.ring(h, 3, inks, turn: .4, long: 1.12, wide: .46, a0: .2, a1: .3, cup: 1.7, from: .08, shape: _ovalLike, late: .6, rise: .05);
  g.ring(h, 4, inks, turn: .1, long: 1.15, wide: .48, a0: .68, a1: .6, cup: 1.4, from: .08, shape: _ovalLike, late: .3);
  g.ring(h, 5, inks, turn: .7, long: 1.15, wide: .46, a0: 1.2, a1: 1.45, cup: 1.1, from: .06, shape: _ovalLike);
  g.middle(h, .13, .34, const [0xFFFFE98C, 0xFFE5B04A, 0xFFC97B3A], rise: .05);
}

void _pansy(_Garden g, _Head h, List<int> tone) {
  final dark = Color.lerp(Color(tone[0]), const Color(0xFF2A0A4A), .55)!.toARGB32(), plain = [tone[0], tone[1], tone[1]], face = [0xFFFFD23F, dark, dark, tone[1], tone[2]];
  for (final side in const [-1, 1]) {
    g.petals.add(_Petal(h, plain, az: pi - side * .48, long: 1.05, wide: .6, a0: 1.3, a1: 1.6, from: .03, rise: side * .015, cup: .4, parts: 1));
    g.petals.add(_Petal(h, face, az: side * 1.32, long: .9, wide: .52, a0: 1.2, a1: 1.5, from: .03, rise: .08 + side * .01, cup: .4, late: .2));
  }
  g.petals.add(_Petal(h, face, long: .98, wide: .72, a0: 1.15, a1: 1.6, from: .02, rise: .14, cup: .4, late: .35, parts: 2));
  g.middle(h, .09, .08, _gold, rise: .2);
}

void _hyacinth(_Garden g, _Head h, List<int> tone) {
  for (var row = 0; row < 6; row++) {
    final k = row / 5, r = .42 * (1 - .5 * k * k), n = row == 5 ? 1 : 3;
    for (var i = 0; i < n; i++) {
      final a = n == 1 ? 0.0 : (i - 1) * .95 + (row.isEven ? .2 : -.2);
      final up = .12 + .5 * k * k, flat = sqrt(1 - up * up);
      final one = _Head.on(h, sin(a) * r, -.82 + 1.72 * k, cos(a) * r, .33 - .05 * k, tilt: asin(flat * cos(a)), lean: atan2(flat * sin(a), up), later: .7 * k);
      g.ring(one, 5, _among(tone, row + i * 2), turn: row * .5 + i, long: .98, wide: .25, a0: .9, a1: 1.8, from: .1, shape: _ovalLike, cup: 1);
      g.middle(one, .17, .1, const [0xFFFFF6C4, 0xFFFFE9A0], rise: .1);
    }
  }
}

void _calla(_Garden g, _Head h, List<int> tone) {
  // One leaf rolled into a funnel, highest behind, where it ends in a point.
  final inks = [0xFF8FCB72, tone[1], tone[1], tone[2], tone[2]];
  g.petals.add(_Petal(h, inks, az: pi, long: 1.9, wide: .62, a0: .2, a1: .95, cup: 1.1, from: .1, rise: -.8, shape: _spatheLike, parts: 2));
  for (final side in const [-1, 1]) {
    g.petals.add(_Petal(h, inks, az: side * 2.05, long: 1.62, wide: .66, a0: .17, a1: 1.0, cup: 1.2, from: .1, rise: -.8, shape: _spatheLike, late: .15));
    g.petals.add(_Petal(h, inks, az: side * .85, long: 1.2, wide: .6, a0: .15, a1: 1.0, cup: 1.6, from: .1, rise: -.8, shape: _spatheLike, late: .3));
  }
  g.petals.add(_Petal(h, _gold, long: 1.5, wide: .085, a0: .02, a1: .1, cup: 6, rise: -.45, shape: _daisyLike, late: .5));
}

double _spathe(double s) => (.3 + .9 * s) * pow(max(0, 1 - pow(s, 4)), .75);
const _Shape _spatheLike = (_spathe, null);

void _hibiscus(_Garden g, _Head h, List<int> tone) {
  final inks = [0xFF7A0F3A, tone[0], tone[1], tone[1], tone[2]];
  g.ring(h, 5, inks, turn: .3, long: 1.06, wide: .58, a0: .95, a1: 1.6, cup: .6, from: .05, wave: .07, parts: 1);
  const pollen = [0xFFFFF3B0, 0xFFFFE169];
  g.petals.add(_Petal(h, const [0xFFFFC9B0, 0xFFFFE0A0, 0xFFFFF3B0], az: -1.2, long: 1.0, wide: .07, a0: .75, a1: .95, rise: .05, cup: 4, shape: _daisyLike, late: .5));
  // Pollen round its end.
  final tip = _Head.on(h, -.72, .1, .8, .26, tilt: 1.2, later: .7);
  g.middle(tip, .5, .4, pollen);
  g.thread(tip, 9, pollen, long: .95, a0: 1.2, a1: 1.5, from: .35);
}

void _plumeria(_Garden g, _Head h, List<int> tone) {
  for (var i = 0; i < 5; i++) {
    g.petals.add(_Petal(h, [0xFFFFA81E, 0xFFFFD34F, tone[1], tone[2], tone[2]], az: 2 * pi * i / 5 + pi, long: 1.05, wide: .42, a0: 1.05, a1: 1.5, from: .02, roll: .42, cup: .5, shape: _ovalLike, late: i * .06));
  }
}

void _dandelion(_Garden g, _Head h, List<int> tone) {
  // A ball of little parachutes, each on its own hair.
  final n = g.many > 3 ? 15 : g.many > 1 ? 24 : 34;
  for (var i = 0; i < n; i++) {
    final z = 1 - 1.02 * (i + .3) / n, a = i * 2.39996, side = sqrt(1 - z * z), x = side * cos(a), y = side * sin(a);
    final tuft = _Head.round(h, x, y, max(0, z), .84, g.many > 3 ? .26 : .2, later: .5 * (i % 5) / 5);
    g.thread(tuft, g.many > 3 ? 6 : 7, [tone[1], tone[2]], long: .95, a0: 1.25, a1: 1.35, from: .1, turn: a);
    if (side > .62) g.threads.add(_Petal(h, [tone[0], tone[0]], az: atan2(x, -y * sin(h.tilt) + z * cos(h.tilt)), long: .5, a0: acos((y * cos(h.tilt) + z * sin(h.tilt)).clamp(-1, 1)), a1: acos((y * cos(h.tilt) + z * sin(h.tilt)).clamp(-1, 1)) + .02, from: 0, rise: 0));
  }
  g.middle(_Head.on(h, 0, 0, .1, .17, tilt: pi / 2), 1, 1, const [0xFFE9D79A, 0xFFB08A4A, 0xFF8A6A3A]);
}

void _bellflower(_Garden g, _Head h, List<int> tone) {
  final inks = [tone[0], tone[1], tone[1]];
  for (final (i, (dx, up, side)) in const [(-.04, .78, 0.0), (-.5, .42, -1.0), (.5, .28, 1.0), (-.54, -.34, -1.0), (.54, -.48, 1.0)].indexed) {
    final bell = _Head.on(h, dx, up, .1 + i * .05, .62, tilt: -.3, lean: pi - side * .42, later: .3 * i);
    // A round body, and its rim turned out in five points.
    g.ring(bell, 5, inks, turn: .2, long: .92, wide: .36, a0: 1.05, a1: -.08, cup: 2.1, from: .06, shape: _bellLike);
    g.ring(bell, 5, [tone[1], tone[2], tone[2]], turn: .2, long: .5, wide: .27, a0: .25, a1: 1.75, cup: 1.2, from: .47, rise: .68, shape: _tipLike, late: .5);
    g.ring(bell, 5, _green, long: .34, wide: .09, a0: 1.1, a1: 1.5, from: .05, rise: -.04, shape: _lilyLike);
    final x = h.x + h.size * dx, y = h.y - h.size * up;
    if (side != 0) g.stalk([Offset(h.x, y + h.size * .3), Offset(h.x + h.size * dx * .5, y - h.size * .06), Offset(x, y - h.size * .03)], thick: 3.5);
  }
  g.stalk([Offset(h.x, h.y + h.size), Offset(h.x + h.size * .03, h.y), Offset(h.x + h.size * .02, h.y - h.size * .86), Offset(h.x - h.size * .04, h.y - h.size * .84)], thick: 4);
}

double _bell(double s) => .35 + .65 * sqrt(s);
double _tip(double s) => sqrt(1 - s) * (1.1 - .1 * s);
const _Shape _bellLike = (_bell, null), _tipLike = (_tip, null);

void _strelitzia(_Garden g, _Head h, List<int> tone) {
  final base = _Head.on(h, -.42, -.42, 0, 1, lean: 0);
  const blue = [0xFF2438B8, 0xFF3D6BFF, 0xFF8FB4FF];
  // The beak lies flat, the flames rise out of it.
  for (final (i, (lean, long)) in const [(-.42, 1.15), (-.08, 1.45), (.27, 1.5), (.62, 1.35)].indexed) {
    g.flat(base, lean, [tone[0], tone[1], tone[1], tone[2]], long: long, wide: .17, bend: lean < 0 ? -.05 : .1, late: .15 * i);
  }
  g.flat(_Head.on(h, -.36, -.4, .2, 1), .98, blue, long: 1.3, wide: .1, bend: .1, late: .5);
  g.flat(_Head.on(h, -.6, -.52, .4, 1), 1.42, const [0xFF3E9A5A, 0xFF6CBF6A, 0xFFE2585A, 0xFFFF9A7A], long: 1.75, wide: .15, bend: .16);
}

void _cotton(_Garden g, _Head h, List<int> tone) {
  // Brown, dry leaves behind the down.
  g.ring(h, 4, const [0xFF8A5A3A, 0xFFC98F5E, 0xFFF0C79A], turn: 0, long: 1.1, wide: .2, a0: 1.3, a1: 1.5, from: .08, rise: -.2, shape: _lilyLike);
  final down = [tone[2], tone[2], tone[1], Color.lerp(Color(tone[0]), Color(tone[1]), .6)!.toARGB32(), Color.lerp(Color(tone[0]), const Color(0xFF3A2440), .2)!.toARGB32()];
  for (var i = 0; i < 4; i++) {
    final a = pi / 2 * i + pi / 4;
    g.middle(_Head.on(h, sin(a) * .56, cos(a) * .54, .1 + .02 * i, .43, tilt: pi / 2, later: .2 * i), 1, 1, down);
  }
}

/// Where the flowers stand: x, y, size, lean, how near, and when they open.
const _places = {
  1: [(0.0, -34.0, 74.0, 0.0, 40.0, .3)],
  3: [(0.0, -46.0, 56.0, 0.0, 40.0, .5), (-50.0, 12.0, 45.0, -.4, 20.0, .2), (50.0, 8.0, 45.0, .4, 20.0, .35)],
  5: [
    (0.0, -18.0, 50.0, 0.0, 40.0, .5), (-55.0, 10.0, 40.0, -.45, 20.0, .2), (55.0, 6.0, 40.0, .45, 20.0, .35),
    (-37.0, -70.0, 40.0, -.2, 0.0, .7), (40.0, -72.0, 40.0, .2, 0.0, .8),
  ],
  7: [
    (0.0, -26.0, 43.0, 0.0, 40.0, .5), (-59.0, -16.0, 36.0, -.4, 20.0, .2), (59.0, -20.0, 36.0, .4, 20.0, .35),
    (-37.0, -78.0, 35.0, -.2, 0.0, .7), (39.0, -80.0, 35.0, .2, 0.0, .8), (-33.0, 34.0, 36.0, -.3, 30.0, .1), (35.0, 32.0, 36.0, .3, 30.0, .15),
  ],
};
const _tie = Offset(0, 92);

void _plant(_Garden g, List<Stem> stems) {
  final places = _places[stems.length]!;
  for (final (i, (flower, tone)) in stems.indexed) {
    final (x, y, size, lean, near, delay) = places[i];
    final kind = flowers[flower];
    kind._bloom(g, _Head(x, y, size * kind._scale, tilt: kind._tilt, lean: lean, near: near, delay: delay, place: i), tones[tone]);
    // From under the ribbon up to the flower.
    final through = [Offset(-x * .34 - 2 + 5.0 * (i % 3 - 1), 131), _tie + Offset(-x * .05, 0), Offset(x * .55, 40 + y * .35), Offset(x, y)];
    g.lines.add((Bouquet._curve(through), g.stalks.length));
    g.stalk(through, thick: stems.length == 1 ? 8 : 5);
  }
  final far = stems.length == 1 ? .8 : 1.0;
  for (final side in const [-1.0, 1.0]) {
    g.leaf(side * 5, 78, 62 * far, side * 1.0, wide: .24);
    g.leaf(side * 4, 72, 54 * far, side * .42, wide: .21, bend: .4, delay: .5);
    if (stems.length > 1) g.leaf(side * 16, 58, 56, side * 1.2, wide: .19, bend: .35, delay: .9, near: -70);
    // The ribbon: a loop and a tail.
    g.leaf(side * 6, 95, 44, side * 1.12, wide: .33, bend: .3, inks: _satin, near: 60, delay: .4, shape: _loopLike, face: pi / 2);
    g.leaf(side * 4, 101, 34, side * 2.5, wide: .15, bend: -.15, inks: _satin, near: 58, delay: .6, shape: _daisyLike, face: pi / 2);
  }
  g.middle(_Head(0, 95, 9, tilt: pi / 2, near: 90, delay: .3), 1, .5, _satin);
}

const _satin = [0xFFFFB63A, 0xFFFFD76B, 0xFFFFF3C9];
