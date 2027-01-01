import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'book.dart';
import 'cake.dart';
import 'emblems.dart';
import 'flowers.dart';
import 'fonts.dart';
import 'greeting.dart';
import 'phrases.dart';
import 'portrait.dart';
import 'roses.dart';
import 'sky.dart';
import 'space.dart';
import 'typesetter.dart';
import 'voyage.dart';

/// From [revealTime] until the heart has gathered and first beats. The song is
/// cut to this too.
const gatherTime = Duration(milliseconds: 1350);

enum FieldShape { heart, text, flight, envelope, emblem, gift, cake, bouquet, portrait, roses, sky, space }

/// Strength of a heartbeat [t] seconds after it began: two quick thumps.
double lubDub(double t) {
  double thump(double t) => t <= 0 ? 0 : t / .07 * exp(1 - t / .07);
  return thump(t) + .7 * thump(t - .27);
}

const serif = 'Cormorant';

TextStyle serifStyle(double size, {Color color = Colors.white, double weight = 500, double height = 1.1}) => TextStyle(
    fontFamily: serif, fontStyle: FontStyle.italic, fontSize: size, height: height, color: color,
    fontWeight: FontWeight.w500, fontVariations: [ui.FontVariation('wght', weight)]);

/// The serif font has only a few Greek letters, which would mix two typefaces
/// within one word, so Greek is set entirely in Roboto.
TextStyle phraseStyle(String text, double size, {double weight = 600}) {
  final style = serifStyle(size, weight: weight);
  return RegExp('[\u0370-\u03FF]').hasMatch(text) ? style.copyWith(fontFamily: 'Roboto') : style;
}

/// Hundreds of tiny "I love you"s that fly around and assemble into shapes.
class WordField extends StatefulWidget {
  const WordField({
    super.key,
    required this.palette,
    required this.shape,
    this.name = '',
    this.text = '',
    this.center = const Alignment(0, 0),
    this.scale = 1,
    this.dim = 1,
    this.emblem = Emblem.heart,
    this.onFocus,
    this.onMiss,
    this.sealLabel = '',
    this.onSeal,
    this.onOpened,
    this.words = phrases,
    this.wind,
    this.onBlown,
    this.fireworks = false,
    this.balloons = false,
    this.away = 0,
    this.bouquet = const [],
    this.chosen,
    this.onPick,
    this.petals = false,
    this.portrait = '',
    this.roses = '',
    this.ahead = 0,
    this.night,
    this.tour,
  });
  final LovePalette palette;
  final FieldShape shape;

  /// Mixed in among the phrases.
  final String name;

  /// What the words spell when [shape] is [FieldShape.text].
  final String text;

  /// Where the shape sits, and how large it is.
  final Alignment center;
  final double scale;

  /// Overall visibility. Fading the words themselves is far cheaper than an
  /// [Opacity] around them, which would need another layer as large as the screen.
  final double dim;

  /// What the words draw when [shape] is [FieldShape.emblem].
  final Emblem emblem;

  /// Makes the words of the heart tappable: the camera flies up to the tapped
  /// word, and the next tap flies back. Called with its [phrases] index
  /// (`phrases.length` for the name), then with null on the way back.
  final ValueChanged<int?>? onFocus;

  /// A tap that hit no word, as a fraction of the width.
  final ValueChanged<double>? onMiss;

  /// For [FieldShape.envelope] and the black hole: the spoken name of its seal, and callbacks for
  /// pressing it and, [revealTime] later, for being inside the burning heart.
  final String sealLabel;
  final VoidCallback? onSeal, onOpened;

  /// What the words say, with the name of the language.
  final List<(String, String)> words;

  /// For [FieldShape.cake]: how hard someone blows at the candles, 0..1, and what
  /// to do once all of them are out. A tap puts out a single one.
  final ValueListenable<double>? wind;
  final VoidCallback? onBlown;

  /// What there is behind the words of [FieldShape.text].
  final bool fireworks, balloons;

  /// Sweeps the words off to the left (-1) or the right (1). With other [words]
  /// and no longer away, they come back in from the opposite side.
  final int away;

  /// For [FieldShape.bouquet]: its flowers, the one being changed, and what to
  /// do when one is tapped, or, with null, the space around them.
  final List<Stem> bouquet;
  final int? chosen;
  final ValueChanged<int?>? onPick;

  /// Whether petals of the [bouquet] fall behind the words.
  final bool petals;

  /// For [FieldShape.portrait]: its light and shade, as [readPortrait] has it.
  final String portrait;

  /// For [FieldShape.roses]: their colours, as [readRoses] has them.
  final String roses;

  /// How many seconds of the portrait's coming together are left out.
  final double ahead;

  /// For [FieldShape.sky]: the day whose night it shows.
  final DateTime? night;

  /// For [FieldShape.space]: how much of the flight past the planets is over,
  /// 0..1. Without it, there is a black hole that waits to be pressed, like the
  /// envelope.
  final Animation<double>? tour;

  @override
  State<WordField> createState() => _WordFieldState();
}

class _Word {
  _Word(this.nr);
  final int nr;
  int phrase = 0, own = 0; // shown now, and by default
  bool extra = false; // only needed where many words are
  Slot? inEnvelope, inText, inEmblem, inGift;
  Spot? inCake;
  Floret? inBloom;
  RoseWord? inRoses;
  SkyWord? inSky;
  Slot? inFire; // for words left over from the envelope
  double x = 0, y = 0, size = 0, alpha = 0, turn = 0; // current, logical px from centre
  double depth = 0; // paint order, nearest last
  double hx = 0, hy = 0, hz = 0; // heart, unit space
  double sx = 0, sy = 0; // a random place, -1..1
  double fx = 0, fy = 0, fz = 1; // flight
  double rate = 1, tint = 0, shade = 1, base = 9;
}

/// Critically damped: starts and stops softly, never overshoots.
class _Spring {
  double v = 0, _speed = 0;
  void step(double goal, double dt) {
    const w = 4.6;
    _speed += ((goal - v) * w * w - 2 * w * _speed) * dt;
    v += _speed * dt;
  }
}

class _Atlas {
  _Atlas(this.image, this.rects, this.font, this.dot);
  final ui.Image image;
  final List<Rect> rects;
  final double font;

  /// A plain dot, for the dust.
  final Rect dot;
}

/// The channels of a colour, 0..255. Mixing colours as [Color]s for a thousand
/// words in every frame is too slow for a phone.
class _Ink {
  _Ink(Color c) : r = c.r * 255, g = c.g * 255, b = c.b * 255;
  final double r, g, b;
}

/// A colour in the making.
class _Mix {
  double r = 0, g = 0, b = 0;
  void start(_Ink ink) {
    r = ink.r;
    g = ink.g;
    b = ink.b;
  }

  void add(_Ink ink, double k) {
    r += (ink.r - r) * k;
    g += (ink.g - g) * k;
    b += (ink.b - b) * k;
  }
}

/// Pictures from an atlas to be drawn in one go.
class _Batch {
  _Batch(int most) : _tr = Float32List(most * 4), _rc = Float32List(most * 4), _cl = Int32List(most);
  final Float32List _tr, _rc;
  final Int32List _cl;
  int length = 0;

  /// [co] and [si] are the scaled cosine and sine of the turn; [x] and [y] the
  /// place of the picture's corner.
  void add(Rect r, double co, double si, double x, double y, int color) {
    final i = length * 4;
    _tr[i] = co;
    _tr[i + 1] = si;
    _tr[i + 2] = x;
    _tr[i + 3] = y;
    _rc[i] = r.left;
    _rc[i + 1] = r.top;
    _rc[i + 2] = r.right;
    _rc[i + 3] = r.bottom;
    _cl[length++] = color;
  }

  void draw(Canvas canvas, ui.Image image, Paint paint, [int from = 0]) {
    if (length <= from) return;
    canvas.drawRawAtlas(image, Float32List.sublistView(_tr, from * 4, length * 4), Float32List.sublistView(_rc, from * 4, length * 4),
        Int32List.sublistView(_cl, from, length), BlendMode.modulate, null, paint);
  }
}

double _unit(double v) => v < 0 ? 0 : v > 1 ? 1 : v;
int _argb(double alpha, double r, double g, double b) =>
    (_unit(alpha) * 255 + .5).toInt() << 24 | (r + .5).toInt() << 16 | (g + .5).toInt() << 8 | (b + .5).toInt();

class _WordFieldState extends State<WordField> with SingleTickerProviderStateMixin {
  static const _count = 1700, _main = 950, _dust = 36, _flameCount = 300, _balloonMost = 110;
  final _rnd = Random(7);
  final _frame = ValueNotifier(0);
  late final List<_Word> _words;
  late final Ticker _ticker;
  _Atlas? _small, _big;
  Duration _last = Duration.zero;
  double _time = 0, _sinceShape = 0;
  Size _size = Size.zero;
  bool _textReady = false;
  int _textJob = 0;
  double _burst = 0;
  late double _dim = widget.dim;
  final _batch = _Batch(_count + _dust), _bigBatch = _Batch(_count), _flames = _Batch(_flameCount), _airy = _Batch(_balloonMost * 6);

  /// How far the words have taken on the colours of a spelled text, or of the
  /// envelope.
  double _textAmt = 0, _envelopeAmt = 0;

  /// How much of the fireworks and balloons there is.
  double _boom = 0, _lift = 0;

  /// A balloon 50 in radius.
  late final _balloon = _typesetter(lead: .62).strew(const Rect.fromLTRB(-50, -60, 50, 62), 9.5, (x, y) {
    final k = y < 0 ? y / 58 : y / 62, wide = 50 * sqrt(max(0, 1 - k * k)) * (y > 0 ? 1 - .22 * k * k : 1);
    return x.abs() < wide;
  }, within: .72, crowd: .05).take(_balloonMost - 8).toList();

  /// A petal 100 long, in rows of words.
  late final _petal = _typesetter().fill(const Rect.fromLTRB(-50, -32, 50, 32), 21, (x, y) {
    final k = (x + 50) / 100;
    return y.abs() < 31 * pow(sin(pi * pow(k.clamp(0, 1), .8)), .8);
  }).take(16).toList();

  late Envelope _envelope;
  Duration? _pressed; // when the seal was
  double _opening = 0, _sink = 0, _flash = 0;
  Book? _book;
  Offset _fireAt = Offset.zero;
  double _fireSize = 0;
  int _rehearsed = 0; // frames of it
  bool _held = false, _opened = false, _dressed = true;

  late Gift _gift;
  late Cake _cake;

  /// How well each candle burns, and for how long it has been out.
  final _burning = List.filled(Cake.candles, 1.0), _out = List.filled(Cake.candles, 0.0);
  double _wind = 0, _cakeYaw = 0;

  Bouquet? _bouquet, _nextBouquet;
  Iterator<void>? _laying; // the steps left until the next one is laid
  double _petalAmt = 0, _choice = 0; // how much of the petals, and of dimming all but the chosen flower
  bool _blown = false;

  /// The face of the portrait, whether it has come and how far it is gone again.
  Particles? _face;
  double _faceGone = 1, _rosesGone = 1;

  Roses? _roses;

  Sky? _sky;
  double _skyGone = 1, _nightAmt = 0;

  /// The flight through space, where it was last, and how far it is gone again.
  Voyage? _voyage;
  Cloth? _cloth;
  double _toured = 0, _spaceGone = 1;

  /// Whether the black hole has not been passed yet.
  bool get _gate => widget.shape == FieldShape.space && widget.tour == null;

  static const _turn = 24.0; // seconds per full rotation
  static const _beatEvery = 1.5;
  double _yaw = 0, _beat = 0, _beatAt = 0, _r = 0;

  // Camera: the point it looks at (in radii), log of its zoom, and 0..1 focus.
  final _px = _Spring(), _py = _Spring(), _pz = _Spring(), _zoom = _Spring(), _near = _Spring();
  _Word? _focus; // the word being looked at
  _Word? _hero; // the same word, kept until the camera is back
  double _heroZoom = 0;
  TextPainter? _heroText;
  late final List<_Word> _order = List.of(_words);
  Offset? _center;

  late final FontNews _fonts;

  @override
  void initState() {
    super.initState();
    _words = List.generate(_count, _spawn);
    _assignPhrases();
    _buildAtlases();
    _fonts = FontNews(_useFonts);
    _ticker = createTicker(_tick)..start();
  }

  @override
  void didUpdateWidget(WordField old) {
    super.didUpdateWidget(old);
    final other = !identical(old.words, widget.words);
    if (old.name != widget.name || other) {
      _assignPhrases();
      _buildAtlases();
    }
    if (old.text != widget.text || other) _layoutText();
    if (other && old.away != 0) {
      for (final w in _words) {
        w.x = -old.away * _size.width * (.55 + .75 * w.tint) + w.fx * 40;
        w.y = w.fy * _size.height * .4;
        w.alpha = 0;
        w.turn = w.fx * .8;
      }
      _sinceShape = 0;
    }
    if (old.shape != widget.shape || widget.shape == FieldShape.emblem && old.emblem != widget.emblem) {
      if (widget.shape == FieldShape.emblem) _layoutEmblem();
      _sinceShape = 0;
      _focus = null;
      _dressed = false;
      if (_late) _useFonts();
      if (widget.shape == FieldShape.envelope) {
        _pressed = null;
        _opened = false;
        _layoutEnvelope();
      }
      if (widget.shape == FieldShape.space) {
        _pressed = null;
        _opened = false;
      }
      if (widget.shape == FieldShape.gift) {
        _pressed = null;
        _opened = false;
        _layoutGift();
      }
      if (widget.shape == FieldShape.cake) _layoutCake();
      // A newly gathered heart starts out facing the viewer.
      if (widget.shape == FieldShape.heart) {
        if (old.shape != FieldShape.envelope) _yaw = -.45;
        _beatAt = _beatEvery - gatherTime.inMilliseconds / 1000;
      }
    }
    if (!listEquals(old.bouquet, widget.bouquet)) _layoutBouquet();
    if (old.roses != widget.roses) _layoutRoses();
    if (old.portrait != widget.portrait || old.palette != widget.palette) _makeFace();
    // Scatter before spelling something new, but not on every typed letter.
    final spells = widget.shape == FieldShape.text;
    if (spells && (old.shape != widget.shape || old.text != widget.text && old.name == widget.name)) _burst = .9;
  }

  @override
  void dispose() {
    _fonts.dispose();
    _ticker.dispose();
    _frame.dispose();
    _small?.image.dispose();
    _big?.image.dispose();
    _heroText?.dispose();
    _book?.dispose();
    _sky?.dispose();
    _cloth?.dispose();
    super.dispose();
  }

  static bool _inHeart(double x, double y, double z) =>
      pow(x * x + y * y + 2.25 * z * z - 1, 3) - (x * x + .1125 * z * z) * y * y * y <= 0;

  _Word _spawn(int nr) {
    final w = _Word(nr);
    double r(double a, double b) => a + _rnd.nextDouble() * (b - a);
    // A solid heart, so that it looks right from every side. Words crowd near
    // the surface to keep the outline crisp.
    do {
      w.hx = r(-1.2, 1.2);
      w.hy = r(-1.05, 1.25);
      w.hz = r(-.75, .75);
    } while (!_inHeart(w.hx, w.hy, w.hz) || (_inHeart(w.hx * 1.2, w.hy * 1.2, w.hz * 1.2) && _rnd.nextDouble() < .6));
    w.sx = r(-1, 1);
    w.sy = r(-1, 1);
    w.fx = r(-1.1, 1.1);
    w.fy = r(-1.1, 1.1);
    w.fz = r(.12, 1.6);
    w.rate = r(1.6, 4.2);
    w.tint = _rnd.nextDouble();
    w.shade = r(.35, 1);
    w.base = r(8, 13.5);
    w.x = r(-300, 300);
    w.y = r(-400, 400);
    return w;
  }

  void _assignPhrases() {
    final hasName = widget.name.isNotEmpty;
    for (var i = 0; i < _count; i++) {
      _words[i].extra = i >= _main;
      _words[i].own = hasName && i % 8 == 0
          ? widget.words.length
          : i % 5 == 0
              ? (i ~/ 5).isEven ? 0 : 1
              : (i * 17 + i ~/ 40) % widget.words.length;
    }
    _dress();
  }

  void _layoutGift() {
    if (_size.isEmpty) return;
    _gift = Gift.on(_size);
    final t = _typesetter(lead: .62);
    // The rest are in the box and fly out of it.
    final slots = _fit(max(5.8, _gift.width * .0165), 1000, (size) => _gift.typeset(t, size))..shuffle(_rnd);
    for (var i = 0; i < _count; i++) {
      _words[i].inGift = i < slots.length ? slots[i] : null;
    }
  }

  void _layoutCake() {
    if (_size.isEmpty) return;
    _cake = Cake.on(_size);
    final t = _typesetter(lead: .62);
    final slots = _fit(max(4.7, _cake.width * .0145), _count, (size) => _cake.typeset(t, size))..shuffle(_rnd);
    final words = List.of(_words)..shuffle(_rnd);
    for (var i = 0; i < _count; i++) {
      words[i].inCake = i < slots.length ? slots[i] : null;
    }
    _relight();
  }

  /// Starts to lay the bouquet. What there is stays as it is until that is done.
  void _layoutBouquet() {
    if (_size.isEmpty || widget.bouquet.isEmpty || _small == null) return;
    final next = _nextBouquet = Bouquet.on(widget.bouquet, _size, widget.scale);
    _laying = next.lay(_typesetter().widths, least: max(4.7, next.k * 2.75), most: _count).iterator;
  }

  /// Goes on with that for a few milliseconds, while there is something else to see.
  void _layOn(FieldShape shape) {
    if (_laying == null && _bouquet == null) _layoutBouquet();
    final laying = _laying;
    if (laying == null) return;
    final most = shape == FieldShape.bouquet ? 9000 : 3000, watch = Stopwatch()..start();
    while (watch.elapsedMicroseconds < most) {
      if (laying.moveNext()) continue;
      _laying = null;
      return _arrange(_nextBouquet!);
    }
  }

  /// Gives the words their places in a bouquet. If it is shown already, only the
  /// flowers that differ gather and bloom anew.
  void _arrange(Bouquet now) {
    final old = _bouquet, same = old != null && old.stems.length == now.stems.length && old.k == now.k && widget.shape == FieldShape.bouquet;
    _bouquet = now;
    if (same) {
      for (var i = 0; i < now.stems.length; i++) {
        now.started[i] = old.stems[i] == now.stems[i] ? old.started[i] : _sinceShape;
      }
    } else if (widget.shape == FieldShape.bouquet) {
      _sinceShape = 0;
    }
    // A word whose place is still there keeps it.
    final places = <(int, double, double), Floret>{for (final s in now.words!) (s.phrase, s.x, s.y): s};
    final free = <_Word>[];
    for (final w in _words) {
      final was = w.inBloom;
      w.inBloom = was == null || !same ? null : places.remove((was.phrase, was.x, was.y));
      if (w.inBloom == null) free.add(w);
    }
    // Those in sight first, as they have the shortest way.
    if (same) {
      free.sort((a, b) => b.alpha.compareTo(a.alpha));
    } else {
      free.shuffle(_rnd);
    }
    for (final (i, slot) in places.values.indexed) {
      free[i].inBloom = slot;
    }
    if (widget.shape == FieldShape.bouquet) _dress();
  }

  void _makeFace() {
    if (_size.isEmpty) return;
    _face = widget.portrait.isEmpty ? null : Particles.on(widget.portrait, widget.palette, _size, widget.scale);
  }

  /// Gives the words their places among the hundred and one roses.
  void _layoutRoses() {
    if (_size.isEmpty || widget.roses.isEmpty || _small == null) return;
    final now = _roses = Roses.on(widget.roses, _size, widget.scale)..lay(_typesetter().widths);
    final words = List.of(_words)..shuffle(_rnd), slots = now.words!;
    for (var i = 0; i < _count; i++) {
      words[i].inRoses = i < slots.length ? slots[i] : null;
    }
    if (widget.shape == FieldShape.roses) _dress();
  }

  /// Gives the words their places in the constellations.
  void _layoutSky() {
    final night = widget.night;
    if (_size.isEmpty || night == null || _small == null) return;
    _sky?.dispose();
    final now = _sky = Sky(night, _size, widget.center.alongSize(_size))..lay(_typesetter(lead: .62), widget.name, serifStyle(27, weight: 650));
    final words = List.of(_words)..shuffle(_rnd), slots = now.words!;
    for (var i = 0; i < _count; i++) {
      words[i].inSky = i < slots.length ? slots[i] : null;
    }
    if (widget.shape == FieldShape.sky) _dress();
  }

  void _layoutSpace() {
    if (_size.isEmpty || _big == null) return;
    _cloth ??= Cloth(_big!.image, _big!.rects, _big!.font, [
      ..._typesetter().widths.keys,
      if (widget.name.isNotEmpty) ...[widget.words.length, widget.words.length], // it is for them, after all
    ]);
    _voyage = Voyage(_size, _cloth!);
  }

  void _leaveSpace() {
    _cloth?.dispose();
    _cloth = null;
    _voyage = null;
  }

  void _relight() {
    _burning.fillRange(0, Cake.candles, 1);
    _out.fillRange(0, Cake.candles, 0);
    _blown = false;
  }

  /// Seconds after the cake began to gather at which a candle is lit.
  static double _litAt(int i) => 2.1 + .22 * i;
  double _flame(int i) => _burning[i] * Curves.easeOutBack.transform(_unit((_sinceShape - _litAt(i)) / .5));

  /// How much light all the candles give, 0..1.
  double get _light {
    var sum = 0.0;
    for (var i = 0; i < Cake.candles; i++) {
      sum += _flame(i).clamp(0, 1);
    }
    return sum / Cake.candles;
  }

  void _blow(double dt) {
    _wind += ((widget.wind?.value ?? 0) - _wind) * (1 - exp(-dt * 14));
    if (_sinceShape < _litAt(Cake.candles) + .3) return;
    for (var i = 0; i < Cake.candles; i++) {
      if (_burning[i] <= 0) {
        _out[i] += dt;
        continue;
      }
      // Even a light breath puts them out, and one may take several.
      final loss = _wind < .12 ? -.2 : (.7 + _wind) * (1.6 + .5 * sin(i * 2.4));
      _burning[i] = (_burning[i] - loss * dt).clamp(0, 1);
    }
    if (!_blown && _out.every((t) => t > 1.1)) {
      _blown = true;
      widget.onBlown?.call();
    }
  }

  void _pinch(Offset at) {
    if (_sinceShape < _litAt(Cake.candles)) return;
    final i = _cake.hit(at - (_center ?? widget.center.alongSize(_size)), _cakeYaw);
    if (i != null) _burning[i] = 0;
  }

  /// Gives every word the phrase its place in the current shape calls for.
  void _dress() {
    _dressed = true;
    for (final w in _words) {
      w.phrase = switch (widget.shape) {
            FieldShape.envelope => (w.inEnvelope ?? w.inFire)?.phrase,
            FieldShape.text => w.inText?.phrase,
            FieldShape.emblem => w.inEmblem?.phrase,
            FieldShape.gift => w.inGift?.phrase,
            FieldShape.cake => w.inCake?.phrase,
            FieldShape.bouquet => w.inBloom?.phrase,
            FieldShape.roses => w.inRoses?.phrase,
            FieldShape.sky => w.inSky?.phrase,
            _ => null,
          } ??
          w.own;
    }
  }

  /// Unless [all] are wanted, sets only phrases the serif font covers: fallback
  /// glyphs are taller and heavier, and would spill over the edges.
  Typesetter _typesetter({bool all = false, double lead = .52}) {
    final slim = RegExp(r'^[\u0000-\u024F\u0400-\u052F\u2018\u2019]+$');
    final tall = {
      for (var p = 0; p < widget.words.length; p++)
        if (!slim.hasMatch(widget.words[p].$1)) p,
    };
    double width(int p) => _small!.rects[p].width / _small!.font;
    return Typesetter({
      for (var p = 0; p < widget.words.length; p++)
        if (all || !tall.contains(p)) p: width(p),
      if (widget.name.isNotEmpty) widget.words.length: width(widget.words.length),
    }, _rnd, lead: lead, tall: tall);
  }

  /// Sets words at the smallest size, from [size] up, that needs at most [most].
  static List<T> _fit<T>(double size, int most, List<T> Function(double) typeset) {
    while (true) {
      final slots = typeset(size);
      if (slots.length <= most) return slots;
      size *= 1.07;
    }
  }

  bool _emblem = false; // whether there is one to go back to

  void _layoutEmblem() {
    _emblem = true;
    // All 40 languages in the heart; the finer shapes need letters of one height.
    final type = _typesetter(all: widget.emblem == Emblem.heart, lead: .64);
    final slots = typesetEmblem(widget.emblem, type)..sort((a, b) => a.y.compareTo(b.y));
    // From top to bottom each time, so that words need not go far for the next.
    for (final w in _words) {
      w.inEmblem = null;
    }
    final n = min(slots.length, _main);
    for (var i = 0; i < n; i++) {
      _words[i * _main ~/ n].inEmblem = slots[i];
    }
  }

  /// Rows of words in a heart 100 in radius.
  static List<Slot> _flatHeart(Typesetter type, double size) => type.fill(heartArea, size, inFlatHeart);

  void _layoutEnvelope() {
    if (_size.isEmpty) return;
    _envelope = Envelope.on(_size);
    final t = _typesetter(lead: .62);
    // The words not used wait inside and come out as the heart.
    final slots = _fit(max(5.8, _envelope.width * .0135), _count - 420, (size) => _envelope.typeset(t, size))..shuffle(_rnd);
    final words = List.of(_words)..shuffle(_rnd);
    for (var i = 0; i < _count; i++) {
      words[i].inEnvelope = i < slots.length ? slots[i] : null;
      words[i].inFire = null;
    }
    // Among those, some draw the outline of the burning heart and the rest fill it.
    final fire = _flatHeart(t, 7.5);
    for (var i = 0; i < min(fire.length, _count - slots.length); i++) {
      words[slots.length + i].inFire = fire[i];
    }
  }

  void _press() {
    if (_pressed != null) return;
    _pressed = _last;
    widget.onSeal?.call();
  }

  /// Draws the words again, as some font has arrived. Not in the middle of the
  /// flight through space, as the worlds would have to be made anew.
  void _useFonts() {
    _late = widget.shape == FieldShape.space && (_pressed != null || widget.tour != null);
    if (!_late) _buildAtlases();
  }

  bool _late = false;

  // Words are rasterised once in white and tinted at draw time: laying out
  // hundreds of paragraphs every frame would be far too slow.
  void _buildAtlases() {
    if (!mounted) return;
    final oldSmall = _small?.image, oldBig = _big?.image;
    _small = _makeAtlas(30);
    _big = _makeAtlas(84);
    oldSmall?.dispose();
    oldBig?.dispose();
    _book?.dispose();
    _book = null;
    _leaveSpace();
    if (widget.shape == FieldShape.emblem) {
      _layoutEmblem();
      _dress();
    }
    _frame.value++;
  }

  /// Prints words onto a page or cover of the book.
  void _print(Canvas canvas, List<Slot> words, Color color) {
    final atlas = _small!;
    canvas.drawAtlas(
        atlas.image,
        [
          for (final w in words)
            RSTransform.fromComponents(
                rotation: 0, scale: w.size / atlas.font, translateX: w.x, translateY: w.y,
                anchorX: atlas.rects[w.phrase].width / 2, anchorY: atlas.rects[w.phrase].height / 2),
        ],
        [for (final w in words) atlas.rects[w.phrase]],
        List.filled(words.length, color),
        BlendMode.modulate,
        null,
        Paint()..filterQuality = FilterQuality.medium);
  }

  _Atlas _makeAtlas(double font) {
    const width = 2048.0, pad = 4.0;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final rects = <Rect>[];
    var x = pad, y = pad, row = 0.0;
    for (final text in [for (final p in widget.words) p.$1, widget.name.isEmpty ? ' ' : widget.name]) {
      final tp = TextPainter(
          text: TextSpan(text: text, style: phraseStyle(text, font, weight: 700)), textDirection: TextDirection.ltr, maxLines: 1)
        ..layout();
      final w = min(tp.width + font * .3, width - 2 * pad);
      if (x + w > width) {
        x = pad;
        y += row + pad;
        row = 0;
      }
      tp.paint(canvas, Offset(x + font * .15, y));
      rects.add(Rect.fromLTWH(x, y, w, tp.height));
      row = max(row, tp.height);
      x += w + pad;
      tp.dispose();
    }
    if (x + 32 > width) {
      x = pad;
      y += row + pad;
      row = 0;
    }
    final dot = Rect.fromLTWH(x, y, 24, 24);
    canvas.drawCircle(dot.center, 11, Paint()..color = Colors.white);
    final pic = rec.endRecording();
    final img = pic.toImageSync(width.toInt(), (y + max(row, 24) + pad).ceil());
    pic.dispose();
    return _Atlas(img, rects, font, dot);
  }

  /// Breaks a text at the space nearest to its middle.
  static String _halved(String text) {
    var best = text.indexOf(' ');
    for (var i = best; i >= 0; i = text.indexOf(' ', i + 1)) {
      if ((i - text.length / 2).abs() < (best - text.length / 2).abs()) best = i;
    }
    return text.replaceRange(best, best + 1, '\n');
  }

  /// Rasterises the text and typesets words, row by row, inside its strokes.
  Future<void> _layoutText() async {
    final job = ++_textJob;
    final text = widget.text;
    if (text.isEmpty || _size.isEmpty) {
      _textReady = false;
      return;
    }
    var shown = text;
    TextPainter layout(double f, [Paint? stroke]) {
      // Letters stand apart, as the words make them wider.
      var style = serifStyle(f, weight: 700, color: widget.palette.word, height: 1).copyWith(letterSpacing: f * .115);
      // `color` and `foreground` are exclusive, so build the stroke style afresh.
      if (stroke != null) {
        style = TextStyle(
            fontFamily: serif, fontStyle: FontStyle.italic, fontSize: f, height: 1, letterSpacing: f * .115, fontWeight: style.fontWeight,
            fontVariations: style.fontVariations, foreground: stroke);
      }
      return TextPainter(text: TextSpan(text: shown, style: style), textDirection: TextDirection.ltr, textAlign: TextAlign.center)..layout();
    }

    final probe = layout(100);
    double fitting(TextPainter p) => min(100 * min(_size.width * .92, 1300) / p.width, min(100 * _size.height * .62 / p.height, 360.0));
    var font = fitting(probe);
    probe.dispose();
    // Two words may be larger one above the other.
    if (text.contains(' ')) {
      shown = _halved(text);
      final two = layout(100);
      final larger = fitting(two);
      two.dispose();
      larger > font * 1.1 ? font = larger : shown = text;
    }
    final tp = layout(font);
    final w = tp.width.ceil() + 8, h = tp.height.ceil() + 8;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    tp.paint(canvas, const Offset(4, 4));
    // Thicken the thin serif strokes so words fit inside them.
    final bold = layout(font, Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..color = widget.palette.word
      ..strokeWidth = font * .048);
    bold.paint(canvas, const Offset(4, 4));
    final pic = rec.endRecording();
    final img = await pic.toImage(w, h);
    final data = await img.toByteData();
    pic.dispose();
    img.dispose();
    tp.dispose();
    bold.dispose();
    if (!mounted || job != _textJob || data == null) return;

    final t = _typesetter();
    // Small enough for the strokes, unless that gets too small to read.
    final least = max(min(font * .033, 7.5), min(_size.width < 600 ? 4.5 : 7.0, font * .06));
    final slots = _fit(least, _count, (size) => t.strew(Rect.fromLTWH(0, 0, w - 1, h - 1), size,
        (x, y) => x < w && y < h && data.getUint8((y.floor() * w + x.floor()) * 4 + 3) > 110, within: .8, crowd: .12, fine: true))
      ..shuffle(_rnd);
    final words = List.of(_words)..shuffle(_rnd);
    for (var i = 0; i < _count; i++) {
      final s = i < slots.length ? slots[i] : null;
      words[i].inText = s == null ? null : Slot(s.phrase, s.x - w / 2, s.y - h / 2, s.size, s.part, tone: s.tone);
    }
    _textReady = true;
    if (widget.shape == FieldShape.text) _dress();
  }

  /// How visible a word is at its place in a shape.
  static double _soft(_Word w, Slot slot) => (.6 + .4 * w.shade) * (.16 + .84 * slot.tone);

  /// Brighter, or the layers of the cake would look alike.
  static double _clear(_Word w, Slot slot) => (.7 + .3 * w.shade) * (.38 + .62 * slot.tone);

  /// The same for a name, whose words have to be so small on a phone that they
  /// would hardly be seen if they were as faint.
  static double _spelt(_Word w, Slot slot) {
    final tiny = ((9 - slot.size) / 4).clamp(0.0, 1.0);
    final least = .3 + .2 * tiny, shade = .8 + .1 * tiny;
    return (shade + (1 - shade) * w.shade) * (least + (1 - least) * slot.tone);
  }

  double get _radius => min(_size.width * .40, _size.height * .30) * widget.scale;

  void _tick(Duration now) {
    final dt = min((now - _last).inMicroseconds / 1e6, .05);
    _last = now;
    _time += dt;
    _sinceShape += dt;
    _burst = max(0, _burst - dt);
    if (_size.isEmpty) return;
    final goal = widget.center.alongSize(_size);
    _center = Offset.lerp(_center ?? goal, goal, 1 - exp(-dt * 3));
    var shape = widget.shape;
    if (widget.bouquet.isNotEmpty && (shape == FieldShape.bouquet || shape == FieldShape.text || shape == FieldShape.flight)) _layOn(shape);
    if (_roses == null && widget.roses.isNotEmpty && (shape == FieldShape.roses || shape == FieldShape.text || shape == FieldShape.flight)) _layoutRoses();
    if (_sky == null && widget.night != null && (shape == FieldShape.sky || shape == FieldShape.text || shape == FieldShape.portrait)) _layoutSky();
    if (shape == FieldShape.space) {
      if (_voyage == null) _layoutSpace();
      // Little by little, and only once the page has settled.
      if (_sinceShape > .5) _voyage?.work(_gate && _pressed == null ? 6000 : 3500);
    } else if (_voyage != null && _spaceGone >= 1 && shape != FieldShape.text) {
      _leaveSpace();
    }
    // The first name typed on the landing page takes a moment to typeset.
    if (shape == FieldShape.text && !_textReady) shape = _emblem ? FieldShape.emblem : FieldShape.heart;
    final radius = _r = _r == 0 ? _radius : _r + (_radius - _r) * (1 - exp(-dt * 4));

    final heart = shape == FieldShape.heart;
    _beatAt += dt;
    if (_beatAt >= _beatEvery) _beatAt %= _beatEvery;
    _beat = heart || shape == FieldShape.envelope || shape == FieldShape.emblem || shape == FieldShape.gift || shape == FieldShape.space ? lubDub(_beatAt) : 0;

    // Turns forever; only while looking at a word does it nearly hold still.
    final near = _near.v.clamp(0.0, 1.0);
    _yaw += dt * (2 * pi / _turn * (1 - near) + near * .03 * cos(_time * .5));
    final cy = cos(_yaw), sy = sin(_yaw);
    // Where a word of the heart is after the turn; z points towards the viewer.
    double turnedX(_Word w) => (w.hx * cy + w.hz * sy) * .86;
    double turnedY(_Word w) => (.1 - w.hy) * .86;
    double turnedZ(_Word w) => (w.hz * cy - w.hx * sy) * .86;

    final focus = _focus;
    final fx = focus == null ? 0.0 : turnedX(focus), fy = focus == null ? 0.0 : turnedY(focus), fz = focus == null ? 0.0 : turnedZ(focus);
    _px.step(fx, dt);
    _py.step(fy, dt);
    _pz.step(fz, dt);
    _zoom.step(focus == null ? 0 : _heroZoom, dt);
    _near.step(focus == null ? 0 : 1, dt);
    if (focus == null && _near.v < .01) _hero = null;
    final sizeK = (radius / 165).clamp(.7, 1.6);
    // Once assembled, words follow the rotation tightly instead of trailing it.
    final lock = max(((_sinceShape - 1) / 1.4).clamp(0.0, 1.0), near);
    final ramp = min(1.0, _sinceShape / 1.5);
    _dim += (widget.dim - _dim) * (1 - exp(-dt * 4));
    _textAmt += ((shape == FieldShape.text && _burst == 0 ? 1 : 0) - _textAmt) * (1 - exp(-dt * 3));
    final spelt = shape == FieldShape.text && _burst == 0;
    _boom += ((spelt && widget.fireworks ? 1 : 0) - _boom) * (1 - exp(-dt * 3));
    _lift += ((spelt && widget.balloons ? 1 : 0) - _lift) * (1 - exp(-dt * 2));
    _petalAmt += ((widget.petals && widget.bouquet.isNotEmpty ? 1 : 0) - _petalAmt) * (1 - exp(-dt * 1.5));
    _faceGone = shape == FieldShape.portrait ? 0 : min(1, _faceGone + dt / 1.1);
    _rosesGone = shape == FieldShape.roses ? 0 : min(1, _rosesGone + dt / .9);
    _skyGone = shape == FieldShape.sky ? 0 : min(1, _skyGone + dt / .9);
    _spaceGone = shape == FieldShape.space ? 0 : min(1, _spaceGone + dt / .6);
    final before = _toured;
    final tour = widget.tour?.value;
    // At 0 it may be the next scene that has begun already.
    if (shape == FieldShape.space && tour != 0) _toured = (tour ?? 0) * voyageTime.inMicroseconds / 1e6;
    final ahead = Voyage.flown(_toured) - Voyage.flown(before);
    _nightAmt += ((shape == FieldShape.sky ? 1 : 0) - _nightAmt) * (1 - exp(-dt * 3));
    _choice += ((widget.chosen == null ? 0 : 1) - _choice) * (1 - exp(-dt * 7));
    final bouquet = shape == FieldShape.bouquet ? (_bouquet?..pose(_sinceShape)) : null;
    final roses = shape == FieldShape.roses ? (_roses?..pose(_sinceShape)) : null;
    final sky = shape == FieldShape.sky ? (_sky?..pose(_sinceShape)) : null;
    final pieces = sky != null || shape == FieldShape.roses || shape == FieldShape.bouquet || shape == FieldShape.envelope || shape == FieldShape.emblem || shape == FieldShape.gift || shape == FieldShape.cake;
    _envelopeAmt += ((pieces ? 1 : 0) - _envelopeAmt) * (1 - exp(-dt * 3));
    // Words change their phrase in flight, where nobody can tell.
    if (!_dressed && _sinceShape > .3) _dress();

    final opening = _opening = _pressed == null ? 0.0 : (now - _pressed!).inMicroseconds / 1e6;
    _flash = max(0, _flash - dt / .9);
    if (shape == FieldShape.envelope) {
      // Once the page has settled, as printing it takes a moment.
      if (_book == null && (_sinceShape > .5 || _pressed != null)) {
        _book = Book(_typesetter(), _print, widget.palette);
        _rehearsed = 0;
      }
      if (_pressed != null) _flash = Book.flash(opening);
      if (!_opened && opening >= revealTime.inMicroseconds / 1e6) {
        _opened = true;
        // The words rush past the camera and then gather from all around.
        // It faces the viewer by the time it has gathered.
        _yaw = -2 * pi / _turn * gatherTime.inMilliseconds / 1000;
        for (final w in _words) {
          w.x = (w.hx * cos(_yaw) + w.hz * sin(_yaw)) * radius * 1.6;
          w.y = (.1 - w.hy) * radius * 1.6;
          w.size = w.base * 1.6;
          w.alpha = 0;
        }
        widget.onOpened?.call();
        return;
      }
    }
    if (_gate && shape == FieldShape.space && _pressed != null) {
      _flash = Voyage.flash(opening);
      if (!_opened && opening >= revealTime.inMicroseconds / 1e6) {
        _opened = true;
        _beatAt = _beatEvery - gatherTime.inMilliseconds / 1000;
        for (final w in _words) {
          w.alpha = w.turn = 0;
        }
        widget.onOpened?.call();
        return;
      }
    }
    if (shape == FieldShape.gift && !_opened && opening >= Gift.openTime.inMicroseconds / 1e6) {
      _opened = true;
      widget.onOpened?.call();
      return;
    }
    _cakeYaw = Cake.yaw(_time);
    if (shape == FieldShape.cake) _blow(dt);
    double part(double from, double length, [Curve curve = Curves.easeInOut]) =>
        curve.transform(((opening - from) / length).clamp(0.0, 1.0));
    final crack = part(0, .55, Curves.easeOut), swing = cos(part(.2, .85) * pi), falling = Book.falling(opening);
    final sink = _sink = shape == FieldShape.envelope ? sin(_time * 1.4) * 5 + part(.2, 1) * _envelope.height * .26 : 0.0;
    if (shape == FieldShape.envelope && _book != null) {
      final (at, size) = _book!.heart(opening, _center!, _size, _envelope, sink);
      _fireAt = at;
      _fireSize = size;
    }
    final facing = .28 * sin(_time * .9), fc = cos(facing), fs = sin(facing), fly = Book.fly(opening);
    final zoomed = exp(_zoom.v), sway = .38 * sin(_time * .7), swayC = cos(sway), swayS = sin(sway), emblemK = radius / 100 * (1 + .03 * _beat);

    final lift = part(.28, .75, Curves.easeOutCubic), gone = part(.75, .5), droop = part(1.3, .9, Curves.easeIn), small = _small;

    for (final w in _words) {
      // Most of the time many words are not needed at all.
      if (w.alpha < .004) {
        final idle = switch (shape) {
          FieldShape.heart || FieldShape.flight => w.extra,
          FieldShape.space => w.nr >= (widget.tour == null && opening < Voyage.tunnel ? Voyage.falling : Voyage.flying),
          FieldShape.emblem => w.extra || w.inEmblem == null,
          FieldShape.text => _burst == 0 && w.inText == null,
          FieldShape.envelope => w.inEnvelope == null ? _fireSize < 1 : falling >= 1,
          FieldShape.gift => w.inGift == null && (opening < .3 || w.rate < 3.5),
          FieldShape.cake => w.inCake == null,
          FieldShape.bouquet => w.inBloom == null,
          FieldShape.portrait => true,
          FieldShape.roses => w.inRoses == null,
          FieldShape.sky => w.inSky == null,
        };
        if (idle) {
          w.alpha = 0;
          w.depth = -99; // out of the way, or sorting would go on around them
          continue;
        }
      }
      double tx, ty, ts, ta, rate = w.rate, turn = 0;
      switch (shape) {
        case FieldShape.flight:
          w.fz -= dt * .30;
          final wrapped = w.fz < .1;
          if (wrapped) w.fz += 1.5;
          w.depth = -w.fz;
          tx = w.fx * _size.width * .42 / w.fz;
          ty = w.fy * _size.height * .42 / w.fz;
          ts = min(90, 13 / w.fz);
          ta = w.shade * _unit((w.fz - .1) / .2) * _unit((1.6 - w.fz) / .5) * .8;
          if (wrapped) {
            w.x = tx;
            w.y = ty;
            w.size = ts;
            w.alpha = 0;
          }
          rate = 2 + 14 * ramp;
        case FieldShape.envelope:
          final slot = w.inEnvelope;
          final v = _envelope;
          rate = _pressed == null ? 2 + w.rate : 26;
          if (slot == null) {
            // The small heart that burns above the open book.
            final row = w.inFire, k = _fireSize * (1 + .05 * _beat);
            final px = row == null ? w.hx * fc * .7 + w.hz * fs : row.x / 100 * fc;
            final py = row == null ? (.1 - w.hy) * .7 : row.y / 100;
            tx = _fireAt.dx - _center!.dx + px * k;
            ty = _fireAt.dy - _center!.dy + py * k;
            ts = min(row == null ? w.base * k / 130 : row.size / 100 * k, 160);
            ta = _fireSize < 1 ? 0 : (row == null ? .5 + .3 * w.shade : 1) * (1 - fly * fly);
            w.depth = row == null ? 4 : 5 + w.tint;
            rate = 60;
          } else {
            tx = slot.x;
            ty = slot.y;
            ts = slot.size;
            ta = _soft(w, slot) * (slot.covered ? crack : 1);
            w.depth = slot.tone;
            if (slot.part == Part.sealHeart) {
              final k = _held ? .92 : 1 + .06 * _beat;
              tx = tx * k + tx.sign * crack * v.width * (.08 + .14 * w.tint);
              ty = v.sealY + (ty - v.sealY) * k + crack * crack * v.height * .3 * w.shade;
              ts *= k;
              ta *= 1 - crack;
              w.depth += 2;
            } else if (slot.part == Part.flap) {
              ty = v.top + (ty - v.top) * swing;
              ta *= .3 + .7 * swing.abs(); // edge-on, the rows pile up
              if (swing < 0) w.depth -= 4;
            }
            ty += sink + falling * _size.height * .5;
            ta *= 1 - falling;
          }
        case FieldShape.gift:
          final slot = w.inGift, b = _gift;
          rate = _pressed == null ? 2 + w.rate : 26;
          if (slot == null) {
            // Shot out of the box, they come down again all over the screen.
            final t = opening - .42 - 1.1 * w.tint;
            rate = 60;
            tx = w.fx * (b.width * .2 + _size.width * .7 * max(0, t));
            ty = b.mouth + (t < 0 ? 0 : _size.height * (-(.75 + .55 * w.shade) * t + .62 * t * t));
            ts = w.base * (.9 + .5 * w.shade);
            ta = w.rate < 3.5 ? 0 : _unit(t * 7) * (.55 + .45 * w.shade); // not all, or they would be a blur
            turn = sin(t * 4 + w.tint * 40) * .7;
            w.depth = 5 + w.tint;
          } else {
            tx = slot.x;
            ty = slot.y - .05 * _beat * b.height * (1 - _unit(opening * 4));
            ts = slot.size;
            ta = _clear(w, slot);
            w.depth = slot.tone;
            if (slot.part == Part.sealHeart) {
              // The bow comes undone.
              final k = _held ? .93 : 1 + .05 * _beat, at = -56 * b.k;
              tx = tx * k + tx.sign * crack * b.width * (.1 + .16 * w.tint);
              ty = at + (ty - at) * k - crack * b.height * .06 + crack * crack * b.height * .3 * w.shade;
              ts *= k;
              ta *= 1 - crack;
              w.depth += 2;
            } else if (b.onLid(slot)) {
              // The lid is thrown off to one side.
              final a = lift * .5, x = tx + 90 * b.k, y = ty - b.mouth;
              tx = x * cos(a) + y * sin(a) - 90 * b.k + lift * b.width * .24;
              ty = b.mouth - x * sin(a) + y * cos(a) - lift * b.height * .42;
              turn = -a;
              ta *= 1 - gone;
              w.depth += 1;
            } else {
              ty += droop * _size.height * .4;
              ta *= 1 - droop;
            }
          }
        case FieldShape.cake:
          final slot = w.inCake;
          rate = 1.5 * w.rate + 80 * lock * lock;
          if (slot == null) {
            tx = w.x;
            ty = w.y + _size.height * .3;
            ts = w.size;
            ta = 0;
            rate = 1.6;
            turn = w.turn;
          } else {
            final half = small == null ? 0.0 : small.rects[w.phrase].width / small.font * slot.size / 2;
            final (x, y, seen, depth) = _cake.place(slot, _cakeYaw, slot.turn == 0 ? half : 0);
            tx = x;
            ty = y;
            ts = slot.size;
            ta = _clear(w, slot) * seen;
            turn = slot.turn;
            w.depth = depth;
          }
        case FieldShape.bouquet:
          final slot = w.inBloom;
          if (slot == null || bouquet == null) {
            tx = w.x;
            ty = w.y;
            ts = w.size;
            ta = 0;
            turn = w.turn;
          } else {
            // Loosely at first, then tightly as the flower opens.
            final age = slot.age(_sinceShape), hold = _unit((age - .7) / 1.3);
            rate = 1.5 * w.rate + 3 + 70 * hold * hold;
            bouquet.move(slot, _sinceShape);
            tx = slot.nowX;
            ty = slot.nowY;
            ts = slot.nowSize;
            turn = slot.nowTurn;
            if (slot.led) {
              // Gone from where it was, and then wherever its way leads it.
              rate = slot.seen > 0 ? 40 : w.alpha > .03 ? 7 : 900;
              if (slot.seen <= 0 && w.alpha > .03) {
                tx = w.x;
                ty = w.y;
                ts = w.size;
                turn = w.turn;
              }
            }
            ta = (.86 + .14 * w.shade) * (.6 + .4 * slot.tone) * slot.seen * (slot.place == widget.chosen ? 1 : 1 - .66 * _choice);
            w.depth = slot.place + slot.tone;
          }
        case FieldShape.roses:
          final slot = w.inRoses;
          if (slot == null || roses == null) {
            tx = w.x;
            ty = w.y;
            ts = w.size;
            ta = 0;
            turn = w.turn;
          } else {
            roses.move(slot, _sinceShape);
            tx = slot.nowX;
            ty = slot.nowY;
            ts = slot.nowSize;
            turn = slot.nowTurn;
            // Gone from where it was, and then wherever the camera has it.
            rate = slot.seen > 0 ? 60 : w.alpha > .03 ? 7 : 900;
            if (slot.seen <= 0 && w.alpha > .03) {
              tx = w.x;
              ty = w.y;
              ts = w.size;
              turn = w.turn;
            }
            ta = slot.seen * (.86 + .14 * w.shade) * (.84 + .16 * slot.tone);
            w.depth = slot.depth;
          }
        case FieldShape.sky:
          final slot = w.inSky;
          if (slot == null || sky == null) {
            tx = w.x * 1.2;
            ty = w.y * 1.2;
            ts = w.size * .8;
            ta = 0;
            turn = w.turn;
          } else {
            sky.move(slot, _sinceShape);
            tx = slot.nowX;
            ty = slot.nowY;
            ts = slot.nowSize;
            turn = slot.nowTurn;
            // Gone from where it was, and then wherever the camera has it.
            rate = slot.seen > 0 ? 60 : w.alpha > .03 ? 5 : 900;
            if (slot.seen <= 0 && w.alpha > .03) {
              tx = w.x * 1.04;
              ty = w.y * 1.04;
              ts = w.size;
              turn = w.turn;
            }
            ta = slot.seen * (slot.drawn ? .8 + .2 * w.shade : .08 + .3 * slot.tone * w.shade);
            w.depth = slot.drawn ? 1 : 0;
          }
        case FieldShape.space:
          final Seat(:x, :y, size: high, turn: way, :alpha) = widget.tour != null
              ? Voyage.star(w.fx, w.fy, w.fz = .1 + (w.fz - ahead - .1) % 1.5, w.nr, _size)
              : opening < Voyage.tunnel
                  ? Voyage.orbit(w.nr, small == null ? 6 : small.rects[w.phrase].width / small.font, _time, opening, _size)
                  : Voyage.wall(w.nr, small == null ? 6 : small.rects[w.phrase].width / small.font, opening, _size);
          tx = x;
          ty = y;
          ts = high;
          // There is something written at the foot of the screen.
          ta = alpha * (.5 + .5 * w.shade) * (1 - .85 * _unit((y / _size.height - .25) / .08));
          w.depth = high;
          // Come round again, or the other way up.
          if ((tx - w.x).abs() + (ty - w.y).abs() > 90 && alpha < .2 || (way - w.turn).abs() > 2) {
            w.x = tx;
            w.y = ty;
            w.size = ts;
            w.turn = way;
          }
          turn = way;
          rate = 60;
        case FieldShape.portrait:
          // They make way for the particles.
          tx = w.x * 1.25 + w.fx * 50;
          ty = w.y * 1.25 + w.fy * 50;
          ts = w.size * .8;
          ta = 0;
          rate = 1.6 + w.rate;
          turn = w.turn;
        case FieldShape.text when _burst > 0:
          tx = w.fx * _size.width * .5;
          ty = w.fy * _size.height * .42;
          ts = w.base * 1.1;
          ta = w.shade * .8;
          w.depth = w.tint;
        case FieldShape.text:
          final slot = w.inText;
          // Each floats a little by itself.
          tx = slot == null ? w.fx * 100 : slot.x + sin(_time * .8 + w.tint * 40) * slot.size * .2;
          ty = slot == null ? 0 : slot.y + sin(_time * .65 + w.shade * 50) * slot.size * .12;
          ts = slot?.size ?? 5;
          ta = slot == null ? 0 : _spelt(w, slot);
          w.depth = slot?.tone ?? 0;
          rate = 2.5 + w.rate;
        case FieldShape.emblem:
          final slot = w.inEmblem, k = emblemK;
          rate = 1.5 * w.rate + 80 * lock * lock;
          if (slot == null) {
            tx = w.x;
            ty = w.y;
            ts = w.size;
            ta = 0;
          } else {
            // Swings gently from side to side, some words nearer than others.
            tx = (slot.x * swayC + w.hz * 7 * swayS) * k;
            ty = slot.y * k + sin(_time * .9 + w.tint * 40) * 1.2;
            ts = slot.size * k * (1 + w.hz * .12);
            ta = widget.emblem == Emblem.cake || widget.emblem == Emblem.gift ? _clear(w, slot) : _soft(w, slot);
            turn = slot.turn;
            w.depth = slot.tone;
          }
        case FieldShape.heart:
          final px = turnedX(w), py = turnedY(w), pz = turnedZ(w);
          // Distance from the camera, 1 being the plane it looks at.
          final dist = 1 - (pz - _pz.v) * .22 * zoomed;
          final persp = zoomed / (dist < .12 ? .12 : dist) * (1 + .032 * _beat);
          tx = (px - _px.v) * radius * persp + sin(_time * .7 + w.tint * 40) * 3 * (1 - near);
          ty = (py - _py.v) * radius * persp;
          ts = w.base * persp * sizeK;
          if (ts > 260) ts = 260;
          final lit = .66 + pz * .55;
          ta = w.shade * (lit < .12 ? .12 : lit > 1 ? 1 : lit) * _unit((dist - .25) / .35) * (1 - .64 * near);
          if (identical(w, _hero)) ta = ta + (1 - ta) * near;
          w.depth = pz;
          rate = w.rate + (_flash > 0 ? 2.5 : 0) + 80 * lock * lock;
      }
      if (w.extra && (heart || shape == FieldShape.flight || shape == FieldShape.space || shape == FieldShape.emblem)) ta = 0;
      if (widget.away != 0) {
        // One after another, whirling.
        tx = w.x + widget.away * _size.width * (.28 + .6 * w.tint);
        ty = w.y - w.fy * _size.height * .22;
        ts = w.size;
        ta = 0;
        turn = widget.away * w.fx * 1.6;
        rate = 2.6 + 2.2 * w.shade;
      }
      final e = 1 - exp(-dt * rate);
      w.x += (tx - w.x) * e;
      w.y += (ty - w.y) * e;
      w.size += (ts - w.size) * e;
      w.alpha += (ta - w.alpha) * e;
      w.turn += (turn - w.turn) * e;
    }
    _sort();
    _frame.value++;
  }

  /// Puts the words in paint order. From one frame to the next hardly any
  /// change places, so moving those few beats sorting all.
  void _sort() {
    final order = _order;
    var moves = 0;
    for (var i = 1; i < order.length; i++) {
      final w = order[i], depth = w.depth;
      var j = i - 1;
      if (order[j].depth <= depth) continue;
      while (j >= 0 && order[j].depth > depth) {
        order[j + 1] = order[j];
        j--;
      }
      order[j + 1] = w;
      moves += i - j;
      if (moves > 20000) return order.sort((a, b) => a.depth.compareTo(b.depth)); // a new shape
    }
  }

  void _tap(Offset p) {
    if (_focus != null) {
      _focus = null;
      widget.onFocus!(null);
      return;
    }
    final q = p - (_center ?? widget.center.alongSize(_size));
    _Word? best;
    var score = double.infinity;
    for (final w in _words) {
      if (w.alpha < .1) continue;
      final r = _small!.rects[w.phrase];
      final hw = r.width / _small!.font * w.size / 2;
      final dx = max(0.0, (q.dx - w.x).abs() - hw), dy = (q.dy - w.y).abs();
      final s = dx + dy - w.alpha * 6 - w.depth * 4; // the nearer, brighter word wins
      if (s < score) {
        score = s;
        best = w;
      }
    }
    if (best == null || score > 14 || widget.shape != FieldShape.heart) {
      widget.onMiss?.call(p.dx / _size.width);
      return;
    }
    // Zoom until the word is large but still fits the screen.
    final text = best.phrase < widget.words.length ? widget.words[best.phrase].$1 : widget.name;
    final painter = TextPainter(
        text: TextSpan(text: text, style: phraseStyle(text, 60)), textDirection: TextDirection.ltr, maxLines: 1)
      ..layout();
    final size = min(min(_size.width * .8, 640) / painter.width * 60, _size.shortestSide * .17);
    _heroText?.dispose();
    _heroText = painter;
    _heroZoom = log(size / (best.base * (_r / 165).clamp(.7, 1.6)));
    _focus = _hero = best;
    widget.onFocus!(best.phrase);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        // Not for the rounding errors of another pixel density.
        if ((box.maxWidth - _size.width).abs() > .5 || (box.maxHeight - _size.height).abs() > .5) {
          _size = box.biggest;
          _center = null;
          _layoutText();
          switch (widget.shape) {
            case FieldShape.envelope:
              _layoutEnvelope();
            case FieldShape.gift:
              _layoutGift();
            case FieldShape.cake:
              _layoutCake();
            default:
          }
          if (_bouquet != null) _layoutBouquet();
          _makeFace();
          _roses = null;
          _sky?.dispose();
          _sky = null;
          _voyage = null;
          _dress();
        }
        final paint = CustomPaint(
            size: Size.infinite, painter: _FieldPainter(this, widget.palette, MediaQuery.devicePixelRatioOf(context)));
        if (widget.shape == FieldShape.envelope || _gate) {
          final (r, y) = _gate ? (min(_size.width / 390, _size.height / 780) * 120, 0.0) : (_envelope.sealRadius * 1.35, _envelope.sealY);
          return Stack(children: [
            Positioned.fill(child: RepaintBoundary(child: paint)),
            Positioned.fromRect(
              rect: Rect.fromCircle(center: widget.center.alongSize(_size) + Offset(0, y), radius: r),
              child: Semantics(
                button: true,
                label: widget.sealLabel,
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    key: const ValueKey('seal'),
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (_) => _held = true,
                    onTapCancel: () => _held = false,
                    onTapUp: (_) => _held = false,
                    onTap: _press,
                  ),
                ),
              ),
            ),
          ]);
        }
        if (widget.shape == FieldShape.gift) {
          return Stack(children: [
            Positioned.fill(child: RepaintBoundary(child: paint)),
            Positioned.fromRect(
              rect: Rect.fromCenter(center: widget.center.alongSize(_size) - Offset(0, 8 * _gift.k), width: _gift.width, height: _gift.height),
              child: Semantics(
                button: true,
                label: widget.sealLabel,
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    key: const ValueKey('gift'),
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (_) => _held = true,
                    onTapCancel: () => _held = false,
                    onTapUp: (_) => _held = false,
                    onTap: _press,
                  ),
                ),
              ),
            ),
          ]);
        }
        if (widget.shape == FieldShape.cake) {
          return RepaintBoundary(
            child: GestureDetector(
                key: const ValueKey('cake'), behavior: HitTestBehavior.opaque, onTapUp: (d) => _pinch(d.localPosition), child: paint),
          );
        }
        if (widget.onPick case final pick? when widget.shape == FieldShape.bouquet) {
          return RepaintBoundary(
            child: GestureDetector(
                key: const ValueKey('bouquet'),
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => pick(_bouquet?.hit(d.localPosition - (_center ?? widget.center.alongSize(_size)))),
                child: paint),
          );
        }
        return RepaintBoundary(
          child: widget.onFocus == null
              ? IgnorePointer(child: paint)
              : GestureDetector(behavior: HitTestBehavior.opaque, onTapUp: (d) => _tap(d.localPosition), child: paint),
        );
      });
}

class _FieldPainter extends CustomPainter {
  _FieldPainter(this.s, this.palette, this.dpr) : super(repaint: s._frame);
  final _WordFieldState s;
  final LovePalette palette;
  final double dpr;

  @override
  void paint(Canvas canvas, Size size) {
    final small = s._small, big = s._big;
    if (small == null || big == null) return;
    final c = s._center ?? s.widget.center.alongSize(size);
    if (s.widget.shape == FieldShape.envelope && s._book != null && s._opening > .8) {
      _paintBook(canvas, size, c, s._book!);
    } else {
      // Behind what is spelled.
      if (s._petalAmt > .02) _drawPetals(canvas, size);
      if (s._lift > .02) _drawBalloons(canvas, size);
      if (s._boom > .02) _drawFireworks(canvas, size);
      if (s.widget.shape == FieldShape.bouquet) _drawLights(canvas, c);
      if (s._roses case final roses? when s.widget.shape == FieldShape.roses) {
        final r = roses.reach * 1.7, k = .11 * (1.35 - roses.light.computeLuminance()) * s._envelopeAmt, at = c + roses.middle;
        canvas.drawCircle(at, r, Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(at, r, [roses.light.withValues(alpha: k), roses.light.withValues(alpha: k * .45), roses.light.withValues(alpha: 0)], const [0, .5, 1]));
      }
      if (s._gate) s._voyage?.paintHole(canvas, c, s._time, s._opening, _unit(s._sinceShape / 1.2));
      _drawWords(canvas, size, c);
      if (!s._gate && s._spaceGone < 1) s._voyage?.paint(canvas, c, s._toured, s._spaceGone, s._beat);
      if (s._sky case final sky? when s._skyGone < 1) {
        sky.paint(canvas, c, small.image, small.rects, small.dot, small.font, s.widget.shape == FieldShape.sky ? s._sinceShape : 99, s._skyGone);
      }
      if (s._roses case final roses? when s._rosesGone < 1) {
        final close = roses.zoom * roses.k * 3 * dpr > 40, atlas = close ? big : small;
        roses.paint(canvas, c, atlas.image, atlas.rects, atlas.font, s.widget.shape == FieldShape.roses ? s._sinceShape : 99, s._rosesGone);
      }
      if (s._face case final face? when s._faceGone < 1) face.paint(canvas, c, s.widget.shape == FieldShape.portrait ? s._sinceShape + s.widget.ahead : 99, s._time, s._faceGone);
      if (s._book != null && s._pressed == null) _rehearse(canvas, size, s._book!);
      if (s.widget.shape == FieldShape.cake) _drawCandles(canvas, c);
      if (s.widget.shape == FieldShape.gift) _drawLight(canvas, c);
    }
    // Leaves as quickly as it came.
    final flash = s.widget.shape == FieldShape.envelope || s._gate ? s._flash : s._flash * s._flash * s._flash;
    if (flash > 0) _drawFlash(canvas, size, c, flash);
    final hero = s._hero, text = s._heroText;
    if (hero != null && text != null) {
      // Real text rather than the atlas, so that it is sharp up close.
      final near = s._near.v.clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(c.dx + hero.x, c.dy + hero.y);
      canvas.scale(hero.size / 60);
      final glow = Paint()
        ..shader = ui.Gradient.radial(
            Offset.zero, text.width * .75, [palette.dark.withValues(alpha: .5 * near), palette.dark.withValues(alpha: 0)]);
      canvas.save();
      canvas.scale(1, .45);
      canvas.drawCircle(Offset.zero, text.width * .75, glow);
      canvas.restore();
      final layer = near < 1;
      if (layer) canvas.saveLayer(null, Paint()..color = Colors.white.withValues(alpha: hero.alpha.clamp(0, 1)));
      text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
      if (layer) canvas.restore();
      canvas.restore();
    }
  }

  void _drawFlash(Canvas canvas, Size size, Offset c, double flash) => canvas.drawRect(
      Offset.zero & size, Paint()
        ..shader = ui.Gradient.radial(c, size.longestSide * .8, [
          for (final (color, k) in s.widget.shape == FieldShape.space
              ? const [(Color(0xFFFFF4DC), 1.0), (Color(0xFFFFCE7C), .97), (Color(0xFFE8862E), .9)] // that of the sun
              : [(Color.lerp(palette.glow, const Color(0xFFFFD9A0), .55)!, 1.0), (palette.glow, .95), (palette.mid, .8)])
            color.withValues(alpha: k * flash),
        ], const [0, .45, 1]));

  /// Draws all that is to come once, while the envelope waits, too faintly to be
  /// seen. A thing's first time takes many times longer, as its pictures and
  /// programs go to the graphics card, and the scene would stumble.
  void _rehearse(Canvas canvas, Size size, Book book) {
    const rest = 5, faint = Color(0x01FFFFFF); // rest a few frames after each
    final n = s._rehearsed++;
    if (n % rest > 0 || n > 9 * rest) return;
    switch (n ~/ rest) {
      case < 4 && final texture:
        book.speck(canvas, texture);
      case 4: // out of the pocket
        canvas.save();
        canvas.clipPath(Path()..addPolygon(const [Offset(0, 0), Offset(0, 4), Offset(5, 9), Offset(10, 4), Offset(10, 0)], true));
        book.speck(canvas, 0);
        canvas.restore();
      case 5: // fading
        canvas.saveLayer(Offset.zero & size, Paint()..color = faint);
        book.speck(canvas, 0);
        canvas.restore();
      case 6:
        book.paintSnow(canvas, size, 3, Offset.zero, .004, front: true);
      case 7:
        for (final r in const [2.0, 60.0]) {
          Book.paintGlow(canvas, 5.905, Offset.zero, r, palette); // small and large differ
        }
        _drawFlames(canvas, 5.905, Offset.zero, 60);
      case 8: // words up close
        final big = s._big!;
        (s._bigBatch..length = 0).add(big.rects.first, .2, 0, 0, 0, faint.toARGB32());
        s._bigBatch.draw(canvas, big.image, Paint()..filterQuality = FilterQuality.medium);
      case 9:
        _drawFlash(canvas, size, Offset.zero, .004);
    }
  }

  /// The book leaving the envelope, with the heart burning in it and snow all around.
  void _paintBook(Canvas canvas, Size size, Offset c, Book book) {
    final t = s._opening, v = s._envelope, snow = Book.snow(t) * (1 - s._flash), whole = Offset.zero & size;
    book.paintSnow(canvas, size, t, s._fireAt, snow, front: false);
    _drawWords(canvas, size, c, inside: false);
    final gone = ((Book.fly(t) - .3) / .5).clamp(0.0, 1.0);
    if (gone < 1) {
      canvas.save();
      if (Book.falling(t) == 0) {
        // Still behind the edge of the pocket.
        final y = c.dy + s._sink, half = v.half;
        canvas.clipPath(Path()
          ..addPolygon([Offset(c.dx - half, 0), Offset(c.dx - half, y + v.top), Offset(c.dx, y + v.tip), Offset(c.dx + half, y + v.top), Offset(c.dx + half, 0)], true));
      }
      if (gone > 0) canvas.saveLayer(whole, Paint()..color = Colors.white.withValues(alpha: 1 - gone));
      book.paint(canvas, t, c, size, v, s._sink);
      if (gone > 0) canvas.restore();
      canvas.restore();
    }
    if (s._fireSize > 1) {
      Book.paintGlow(canvas, t, s._fireAt, s._fireSize, palette);
      _drawFlames(canvas, t, s._fireAt, s._fireSize);
      _drawWords(canvas, size, c, inside: true);
    }
    book.paintSnow(canvas, size, t, s._fireAt, snow, front: true);
  }

  /// The light in the box as it opens.
  void _drawLight(Canvas canvas, Offset c) {
    // Once, unseen, while it is closed: see [_rehearse].
    final t = s._opening, k = t == 0 ? .004 : _unit((t - .3) / .5) * _unit((2.2 - t) / .8);
    if (k > 0) _drawGlow(canvas, c + Offset(0, s._gift.mouth), s._gift.width * .75, k);
    if (t == 0) _drawFlame(canvas, c, 4, .004, 0, 0);
  }

  void _drawGlow(Canvas canvas, Offset at, double r, double k) => canvas.drawCircle(
      at, r, Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(at, r, [
          const Color(0xFFFFB04A).withValues(alpha: .5 * k),
          const Color(0xFFFF7A2A).withValues(alpha: .16 * k),
          const Color(0x00FF7A2A),
        ], const [0, .4, 1]));

  /// A flame of rising words. [k] is how well it burns, [lean] how far it is blown aside.
  void _drawFlame(Canvas canvas, Offset at, double high, double k, double lean, int from) {
    const n = 34;
    final atlas = s._small!, batch = s._flames..length = 0, t = s._time;
    // Its bright heart.
    canvas.drawCircle(at - Offset(-lean * high * .2, high * .3 * k), high * .34 * k, Paint()
      ..blendMode = BlendMode.plus
      ..shader = ui.Gradient.radial(at - Offset(-lean * high * .2, high * .3 * k), high * .34 * k + .01,
          [const Color(0xFFFFE7A8).withValues(alpha: .6 * k), const Color(0x00FFB04A)]));
    for (var i = 0; i < n; i++) {
      final w = s._words[from + i], age = (t * (.9 + .5 * w.shade) + w.tint * 7 + i / n) % 1.0;
      // Widest near its foot, and pointed.
      final wide = high * .5 * sin(pi * pow(min(1, age * .86 + .12), .72)), rise = age * high * (.45 + .55 * k);
      final x = at.dx + wide * w.fx * .5 + (lean + .1 * sin(t * 5 + from)) * rise * age;
      final y = at.dy - rise;
      final rect = atlas.rects[w.phrase], sc = high * .15 * (1 - .4 * age) / atlas.font;
      final turn = -pi / 2 + lean * .8 * age, co = cos(turn) * sc, si = sin(turn) * sc, hw = min(rect.width, atlas.font * 2.2) / 2, hh = rect.height / 2;
      final ink = _candle[_step(.04 + age * .62)];
      batch.add(Rect.fromLTWH(rect.left, rect.top, hw * 2, rect.height), co, si, x - co * hw + si * hh, y - si * hw - co * hh,
          _argb(k * (1 - age * age) * .75, ink.r, ink.g, ink.b));
    }
    batch.draw(canvas, atlas.image, Paint()
      ..filterQuality = FilterQuality.medium
      ..blendMode = BlendMode.plus);
  }

  void _drawCandles(Canvas canvas, Offset c) {
    final cake = s._cake, high = cake.flameHigh, atlas = s._small!, smoke = s._bigBatch..length = 0;
    final pale = _Ink(palette.pale);
    // All together they light up the room.
    final light = s._light;
    if (light > .01) _drawGlow(canvas, c + cake.wick(2, 0), cake.width * 1.15, .34 * light * (1 + .03 * sin(s._time * 7)));
    for (var i = 0; i < Cake.candles; i++) {
      final at = c + cake.wick(i, s._cakeYaw), k = s._flame(i), out = s._out[i];
      if (k > .01) {
        final flicker = 1 + .06 * sin(s._time * 9 + i * 2) + .05 * sin(s._time * 14 + i);
        final lean = s._wind * (1.3 + .5 * sin(s._time * 23 + i * 3));
        _drawGlow(canvas, at - Offset(0, high * .4), high * 2.4 * k, .75 * k * flicker);
        _drawFlame(canvas, at, high * flicker * (1 - .35 * s._wind), k, lean, i * 34);
      } else if (out > 0 && out < 2.2) {
        for (var j = 0; j < 7; j++) {
          final w = s._words[100 + i * 7 + j], age = out - j * .12;
          if (age < 0) continue;
          final rect = atlas.rects[w.phrase], sc = high * (.24 + .1 * age) / atlas.font;
          smoke.add(rect, sc, 0, at.dx + sin(age * 3 + j) * high * .3 * age - rect.width * sc / 2, at.dy - age * high * 1.7 - rect.height * sc / 2,
              _argb(.4 * _unit(age * 5) * _unit(1 - age / 2), pale.r, pale.g, pale.b));
        }
      }
    }
    smoke.draw(canvas, atlas.image, Paint()..filterQuality = FilterQuality.medium);
  }

  /// Rockets of words, one after another.
  void _drawFireworks(Canvas canvas, Size size) {
    const rockets = 4, sparks = 60, cycle = 2.9;
    final atlas = s._small!, batch = s._flames..length = 0;
    final reach = min(size.width * .36, size.height * .22), show = s._boom;
    for (var i = 0; i < rockets; i++) {
      final all = s._time / cycle + i / rockets, turn = all.floor(), t = (all - turn) * cycle;
      double some(int n) => (sin((turn * 7.13 + i * 3.7 + n) * 12.9898) * 43758.5453) % 1;
      final top = Offset(size.width * (.14 + .72 * some(1)), size.height * (.1 + .24 * some(2)));
      final one = (some(3) * _party.length).toInt(), ink = _party[one], other = _party[(one + 1 + (some(5) * 2).toInt()) % _party.length];
      void spark(double x, double y, int word, double high, double angle, double alpha, _Ink ink) {
        final rect = atlas.rects[s._words[word].phrase], sc = high / atlas.font;
        final co = cos(angle) * sc, si = sin(angle) * sc, hw = rect.width / 2, hh = rect.height / 2;
        batch.add(rect, co, si, x - co * hw + si * hh, y - si * hw - co * hh, _argb(alpha * show, ink.r, ink.g, ink.b));
      }

      const climb = .75;
      if (t < climb) {
        final k = t / climb, y = size.height * (1.02 - .2 * (1 - k)) + (top.dy - size.height * 1.02) * (1 - (1 - k) * (1 - k));
        for (var j = 0; j < 5; j++) {
          spark(top.dx, y + j * 15, i * sparks + j, 8, -pi / 2, (1 - j / 5) * _unit(k * 6) * .9, ink);
        }
        continue;
      }
      final age = t - climb, open = 1 - exp(-3.2 * age), fade = _unit(1.75 - age * .95);
      if (fade <= 0) continue;
      for (var j = 0; j < sparks; j++) {
        final w = s._words[i * sparks + j];
        // Over a ball, seen from outside.
        final z = 1 - 2 * (j + .5) / sparks, a = j * 2.39996, r = sqrt(1 - z * z) * reach * open * (.8 + .4 * some(4));
        final x = cos(a) * r, y = sin(a) * r;
        spark(top.dx + x, top.dy + y + 34 * age * age, i * sparks + j, 5.5 + 3 * w.shade, atan2(y, x) + (x < 0 ? pi : 0),
            fade * fade * (.55 + .45 * w.shade), j.isEven ? ink : other);
      }
    }
    batch.draw(canvas, atlas.image, Paint()
      ..filterQuality = FilterQuality.medium
      ..blendMode = BlendMode.plus);
  }

  /// Balloons of words that rise past what is spelled, each on a string.
  void _drawBalloons(Canvas canvas, Size size) {
    const n = 6, places = [.13, .84, .33, .95, .04, .66];
    final atlas = s._small!, batch = s._airy..length = 0;
    for (var i = 0; i < n; i++) {
      final all = s._time / (13 + i % 3 * 2) + i * .37 + .55, turn = all.floor(), t = all - turn;
      final r = min(size.width * .13, 74) * (1 - .1 * (i % 3)), k = r / 50;
      final y = size.height * (1.16 - 1.4 * t), sway = sin(s._time * .8 + i * 2);
      final x = size.width * places[(i + turn) % n] + sway * r * .22, lean = sway * .1, ink = _party[(i + turn) % _party.length];
      // Faint where the text is.
      final clear = s._lift * (.2 + .7 * _unit((.8 - y / size.height) / .14));
      final cl = cos(lean), sl = sin(lean);
      void put(int phrase, double u, double v, double high, double angle, double alpha, double shine) {
        final rect = atlas.rects[phrase], sc = high / atlas.font, co = cos(angle) * sc, si = sin(angle) * sc, hw = rect.width / 2, hh = rect.height / 2;
        final px = x + u * cl - v * sl, py = y + u * sl + v * cl;
        batch.add(rect, co, si, px - co * hw + si * hh, py - si * hw - co * hh,
            _argb(alpha * clear, ink.r + (255 - ink.r) * shine, ink.g + (255 - ink.g) * shine, ink.b + (255 - ink.b) * shine));
      }

      for (final slot in s._balloon) {
        // Light falls on it from the upper left.
        final dx = slot.x + 20, dy = slot.y + 24, shine = _unit(1 - (dx * dx + dy * dy) / 900) * .75;
        put(slot.phrase, slot.x * k, slot.y * k, slot.size * k, lean, .45 + .5 * slot.tone, shine);
      }
      for (var j = 0; j < 5; j++) {
        final v = 74.0 + j * 19, wave = sin(s._time * 1.6 + j * .9 + i);
        put(s._words[i * 5 + j].own, wave * 3.2 * k, v * k, 6.4 * k, pi / 2 + cos(s._time * 1.6 + j * .9 + i) * .18, .55 - .08 * j, .3);
      }
    }
    batch.draw(canvas, atlas.image, Paint()..filterQuality = FilterQuality.medium);
  }

  /// Each flower glows a little in its own colour.
  void _drawLights(Canvas canvas, Offset c) {
    for (final (at, r, color) in s._bouquet?.lights ?? const <(Offset, double, Color)>[]) {
      final k = .13 * (1.35 - color.computeLuminance()) * s._envelopeAmt * (1 + .12 * sin(s._time * 1.3 + at.dx)), far = r * 1.5;
      canvas.drawCircle(c + at, far, Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(c + at, far, [color.withValues(alpha: k), color.withValues(alpha: k * .5), color.withValues(alpha: 0)], const [0, .5, 1]));
    }
  }

  /// Petals of a few words each that come down turning.
  void _drawPetals(Canvas canvas, Size size) {
    const n = 8;
    final atlas = s._small!, batch = s._airy..length = 0, stems = s.widget.bouquet;
    if (stems.isEmpty) return;
    for (var i = 0; i < n; i++) {
      final all = s._time / (11 + i % 4 * 2.5) + i * .618, round = all.floor(), t = all - round;
      double some(int j) => (sin((round * 5.7 + i * 3.1 + j) * 12.9898) * 43758.5453) % 1;
      final tone = tones[stems[i % stems.length].$2], ink = _Ink(Color(tone[1])), tip = _Ink(Color(tone[2]));
      final swing = sin(s._time * (.9 + .4 * some(1)) + i * 2), k = (.3 + .1 * some(2)) * (size.width < 600 ? 1 : 1.3);
      final x = size.width * (some(3) * 1.1 - .05) + swing * 26, y = size.height * (1.12 * t - .06);
      final lean = swing * .7 + some(4) * 6, thin = .55 + .45 * cos(s._time * 1.1 + i).abs();
      final alpha = s._petalAmt * _unit(t * 8) * _unit((1 - t) * 5) * (.35 + .4 * some(5)), cl = cos(lean), sl = sin(lean);
      for (final slot in s._petal) {
        final u = slot.x * k, v = slot.y * k * thin, sc = slot.size * k * (.75 + .25 * thin) / atlas.font, up = _unit(.5 + slot.x / 90);
        final rect = atlas.rects[slot.phrase], co = cl * sc, si = sl * sc, hw = rect.width / 2, hh = rect.height / 2;
        final px = x + u * cl - v * sl, py = y + u * sl + v * cl;
        batch.add(rect, co, si, px - co * hw + si * hh, py - si * hw - co * hh,
            _argb(alpha * (.5 + .5 * slot.tone), ink.r + (tip.r - ink.r) * up, ink.g + (tip.g - ink.g) * up, ink.b + (tip.b - ink.b) * up));
      }
    }
    batch.draw(canvas, atlas.image, Paint()..filterQuality = FilterQuality.medium);
  }

  /// Words that rise off the heart like tongues of fire.
  void _drawFlames(Canvas canvas, double t, Offset at, double r) {
    const n = _WordFieldState._flameCount;
    final atlas = s._small!, batch = s._flames..length = 0;
    final glow = Book.burn(t) * (1 - Book.fly(t));
    if (glow <= 0) return;
    for (var i = 0; i < n; i++) {
      final w = s._words[i];
      final age = (t * (.5 + .5 * w.shade) + w.tint * 7) % 1.0;
      // They leave its whole outline, rise highest in the middle and close in on a tip.
      final from = _outline[i], high = 1 - from.dx.abs();
      final wave = t * 4.2 + w.tint * 40 + age * 5;
      final x = at.dx + r * (from.dx * (1.02 - .45 * age * age) + sin(wave) * .12 * age);
      final y = at.dy + r * (from.dy - age * (.55 + .95 * high * high) * (.6 + .6 * w.shade));
      final rect = atlas.rects[w.phrase], sc = r * .15 * (1 - .7 * age) / atlas.font;
      final turn = -pi / 2 - from.dx * .45 * age + cos(wave) * .22;
      final co = cos(turn) * sc, si = sin(turn) * sc, hw = rect.width / 2, hh = rect.height / 2;
      final ink = _blaze[_step(.12 + age * .8)];
      batch.add(rect, co, si, x - co * hw + si * hh, y - si * hw - co * hh,
          _argb(glow * (age < 1 / 3 ? age * 3 : 1) * (1 - age), ink.r, ink.g, ink.b));
    }
    batch.draw(canvas, atlas.image, Paint()
      ..filterQuality = FilterQuality.medium
      ..blendMode = BlendMode.plus);
  }

  static final _outline = [
    for (var i = 0; i < _WordFieldState._flameCount; i++) Book.outline(2 * pi * (i + .5) / _WordFieldState._flameCount),
  ];
  /// The colours of fire, by [_step].
  static List<_Ink> _inks([LovePalette? palette]) => [for (var i = 0; i < 128; i++) _Ink(Book.fire(i / 127, palette))];
  static int _step(double k) => (_unit(k) * 127 + .5).toInt();
  static final _candle = _inks(), _blazes = <String, List<_Ink>>{};
  late final _blaze = _blazes[palette.id] ??= _inks(palette);

  /// A darker, richer version of a colour, for the heartbeat.
  static Color _deep(Color c) {
    final h = HSLColor.fromColor(c);
    return h.withSaturation(1).withLightness(h.lightness * .7).toColor();
  }

  static const _gold = Color(0xFFFFCB52);

  /// Not only the colours of the palette, or it would be no party.
  static final _party = [for (final c in const [_gold, Color(0xFFFF7FB4), Color(0xFF62CDFF), Color(0xFF6FE6B4), Color(0xFFFF8A6B)]) _Ink(c)];
  static final _warm = _Ink(const Color(0xFFFFC98A));
  late final _confetti = [
    _Ink(Colors.white), _Ink(palette.word), ..._party,
  ];
  late final _bright = _Ink(Color.lerp(palette.pale, Colors.white, .45)!);

  /// Whether the emblem is of many pieces, which have to differ all the more.
  bool get _piled => s.widget.emblem == Emblem.cake || s.widget.emblem == Emblem.gift;

  bool get _isGift => switch (s.widget.shape) { FieldShape.gift => true, FieldShape.emblem => s.widget.emblem == Emblem.gift, _ => false };

  /// The colours of the pieces, by [Part].
  late final _parts = [
    for (final part in Part.values)
      switch (part) {
        Part.text => null,
        Part.sealHeart => _Ink(_isGift ? Color.lerp(_gold, Colors.white, .3)! : Colors.white),
        Part.flap => _Ink(_isGift ? _gold : Color.lerp(palette.pale, Colors.white, .85)!),
        Part.side => _Ink(Color.lerp(palette.pale, palette.word, s.widget.shape == FieldShape.emblem && !_piled ? .5 : .78)!),
        Part.lid => _Ink(Color.lerp(palette.pale, palette.word, .36)!),
        Part.candle => _Ink(Color.lerp(palette.pale, _gold, .72)!),
        Part.plate => _Ink(Color.lerp(palette.pale, _gold, .55)!),
        Part.berry => _Ink(const Color(0xFFFF5C74)),
      },
  ];

  /// Draws the words over some dust. While the book is out, only those that
  /// wait [inside] the envelope, or only the others.
  void _drawWords(Canvas canvas, Size size, Offset c, {bool? inside}) {
    final small = s._small!, big = s._big!, batch = s._batch..length = 0, bigBatch = s._bigBatch..length = 0;
    if (inside != true) {
      final pale = _Ink(palette.pale);
      for (var i = 0; i < _WordFieldState._dust; i++) {
        final w = s._words[i], twinkle = sin(s._time * (.4 + w.tint) + i), scale = (.6 + w.tint * .8) / 11;
        final y = (w.sy * .5 + .5 - s._time * (.004 + w.tint * .008)) % 1;
        batch.add(small.dot, scale, 0, (w.sx * .5 + .5) * size.width - 12 * scale, y * size.height - 12 * scale,
            _argb((.12 + .3 * twinkle * twinkle) * s._dim * (1 - s._nightAmt), // no false stars
                pale.r, pale.g, pale.b));
      }
    }
    final dust = batch.length;

    final beat = s._beat * .32, flush = beat < 0 ? 0.0 : beat > .4 ? .4 : beat;
    final word = _Ink(Color.lerp(palette.word, _deep(palette.word), flush)!), pale = _Ink(Color.lerp(palette.pale, _deep(palette.pale), flush)!);
    final bright = _bright, blaze = _blaze, parts = _parts, hero = s._hero;
    final shape = s.widget.shape, emblem = shape == FieldShape.emblem, envelope = shape == FieldShape.envelope;
    final textAmt = s._textAmt, envelopeAmt = s._envelopeAmt, flash = s._flash, time = s._time;
    final cake = shape == FieldShape.cake ? s._cake : null, light = cake == null ? 0.0 : s._light;
    // Now and then a gleam runs over the name.
    final gleam = (time % 4.2) / 1.5 * 1.6 - .8, gleams = s._boom > .02;
    final mix = _Mix(), strength = (1 + flush * .4) * s._dim, width = size.width, height = size.height, cx = c.dx, cy = c.dy;
    for (final w in s._order) {
      if (w.alpha < .02 || identical(w, hero)) continue;
      if (inside != null && inside != (w.inEnvelope == null)) continue;
      final large = w.size * dpr > 40, atlas = large ? big : small;
      final rect = atlas.rects[w.phrase], sc = w.size / atlas.font, hw = rect.width * sc / 2, hh = rect.height * sc / 2;
      final x = cx + w.x, y = cy + w.y;
      if (x - hw > width || y - hh > height || x + hw < 0 || y + hh < 0) continue;
      mix.start(pale);
      if (w.tint <= .78) mix.add(word, 1 - w.tint * .45);
      // Several tones, as in the heart, so that single words can be told apart.
      if (textAmt > .01) mix.add(bright, textAmt * (.68 + .32 * w.shade));
      final burning = !envelope ? flash : w.inEnvelope == null ? 1.0 : 0.0;
      if (burning > 0) {
        // Deep, to stand out from the light flames, and hottest at the top.
        final row = w.inFire;
        mix.add(blaze[_step(row == null ? .9 : .52 + row.y / 600 + .07 * sin(time * 7 + w.tint * 40))], burning);
      }
      final slot = switch (shape) {
        FieldShape.emblem => w.inEmblem,
        FieldShape.gift => w.inGift,
        FieldShape.cake => w.inCake,
        FieldShape.bouquet || FieldShape.portrait || FieldShape.roses || FieldShape.sky => null,
        _ => w.inEnvelope,
      };
      final piece = slot == null ? null : parts[slot.part.index];
      if (piece != null) {
        if (envelopeAmt > .01) mix.add(slot!.part == Part.candle ? _party[slot.hue % _party.length] : piece, envelopeAmt * (.75 + .25 * w.shade));
        // The nearer to the candles, the more of their light.
        if (cake != null) mix.add(_warm, light * .3 * _unit(.75 - w.y / cake.width * 1.7));
      } else if (shape == FieldShape.roses) {
        if (w.inRoses case final rose?) {
          mix
            ..r += (rose.r - mix.r) * envelopeAmt
            ..g += (rose.g - mix.g) * envelopeAmt
            ..b += (rose.b - mix.b) * envelopeAmt;
        }
      } else if (shape == FieldShape.bouquet) {
        if (w.inBloom case final bloom?) {
          mix
            ..r += (bloom.r - mix.r) * envelopeAmt
            ..g += (bloom.g - mix.g) * envelopeAmt
            ..b += (bloom.b - mix.b) * envelopeAmt;
        }
      } else if (shape == FieldShape.sky) {
        if (w.inSky?.drawn ?? false) mix.add(bright, envelopeAmt * (.55 + .4 * w.shade));
      } else if (emblem) {
        mix.add(bright, .25 + .4 * w.shade);
      } else if (shape == FieldShape.gift || shape == FieldShape.cake) {
        mix.add(_confetti[(w.tint * _confetti.length).toInt()], .85);
      }
      if (gleams && shape == FieldShape.text) {
        final d = (w.x / width + w.y / height * .3 - gleam) / .09;
        if (d.abs() < 3) mix.add(_party[0], exp(-d * d) * .95 * s._boom);
      }
      final color = _argb(w.alpha * (cake == null ? strength : strength * (.72 + .28 * light)), mix.r, mix.g, mix.b);
      if (w.turn.abs() < .01) {
        (large ? bigBatch : batch).add(rect, sc, 0, x - hw, y - hh, color);
      } else {
        final co = cos(w.turn), si = sin(w.turn);
        (large ? bigBatch : batch).add(rect, co * sc, si * sc, x - co * hw + si * hh, y - si * hw - co * hh, color);
      }
    }
    final paint = Paint()..filterQuality = FilterQuality.medium;
    batch.draw(canvas, small.image, paint);
    // Tiny letters have hairlines that nearly vanish; printing them twice
    // makes them bolder.
    final bold = _unit(max(textAmt, envelopeAmt)) * (dpr >= 2 ? 1 : .7);
    final again = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Colors.white.withValues(alpha: bold);
    if (bold > .01) batch.draw(canvas, small.image, again, dust);
    bigBatch.draw(canvas, big.image, paint);
    if (bold > .01) bigBatch.draw(canvas, big.image, again);
  }

  @override
  bool shouldRepaint(_FieldPainter old) => old.palette != palette || old.dpr != dpr;
}

/// Glowing backdrop shared by every screen.
class LoveBackground extends StatelessWidget {
  const LoveBackground({super.key, required this.palette, required this.child, this.center = Alignment.center, this.calm = false, this.space = false});
  final LovePalette palette;
  final Widget child;
  final Alignment center;

  /// Dimmer variant for screens with a lot of text.
  final bool calm;

  /// As dark as it is between the stars.
  final bool space;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 700),
        constraints: const BoxConstraints.expand(),
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: center,
            radius: 1.15,
            colors: space
                ? [for (final (c, k) in [(palette.mid, .72), (palette.dark, .3), (palette.dark, .75)]) Color.lerp(c, Colors.black, k)!]
                : calm
                ? [Color.lerp(palette.mid, palette.dark, .35)!, Color.lerp(palette.mid, palette.dark, .7)!, palette.dark]
                : [palette.glow, palette.mid, palette.dark],
            stops: const [0, .42, 1],
          ),
        ),
        child: child,
      );
}
