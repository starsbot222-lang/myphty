import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'book.dart';
import 'emblems.dart';
import 'greeting.dart';
import 'phrases.dart';
import 'typesetter.dart';

/// From [revealTime] until the heart has gathered and first beats. The song is
/// cut to this too.
const gatherTime = Duration(milliseconds: 1350);

enum FieldShape { heart, text, flight, envelope, emblem }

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
    this.emblem = Emblem.heart,
    this.onFocus,
    this.onMiss,
    this.sealLabel = '',
    this.onSeal,
    this.onOpened,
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

  /// What the words draw when [shape] is [FieldShape.emblem].
  final Emblem emblem;

  /// Makes the words of the heart tappable: the camera flies up to the tapped
  /// word, and the next tap flies back. Called with its [phrases] index
  /// (`phrases.length` for the name), then with null on the way back.
  final ValueChanged<int?>? onFocus;

  /// A tap that hit no word, as a fraction of the width.
  final ValueChanged<double>? onMiss;

  /// For [FieldShape.envelope]: the spoken name of its seal, and callbacks for
  /// pressing it and, [revealTime] later, for being inside the burning heart.
  final String sealLabel;
  final VoidCallback? onSeal, onOpened;

  @override
  State<WordField> createState() => _WordFieldState();
}

class _Word {
  int phrase = 0, own = 0; // shown now, and by default
  bool extra = false; // only needed where many words are
  Slot? inEnvelope, inText, inEmblem;
  Slot? inFire; // for words left over from the envelope
  double x = 0, y = 0, size = 0, alpha = 0; // current, logical px from centre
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
  _Atlas(this.image, this.rects, this.font);
  final ui.Image image;
  final List<Rect> rects;
  final double font;
}

class _WordFieldState extends State<WordField> with SingleTickerProviderStateMixin {
  static const _count = 1700, _main = 950;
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

  /// How far the words have taken on the colours of a spelled text, or of the
  /// envelope.
  double _textAmt = 0, _envelopeAmt = 0;

  late Envelope _envelope;
  Duration? _pressed; // when the seal was
  double _opening = 0, _sink = 0, _flash = 0;
  Book? _book;
  Offset _fireAt = Offset.zero;
  double _fireSize = 0;
  bool _held = false, _opened = false, _dressed = true;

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

  @override
  void initState() {
    super.initState();
    _words = List.generate(_count, (_) => _spawn());
    _assignPhrases();
    _buildAtlases();
    PaintingBinding.instance.systemFonts.addListener(_buildAtlases);
    _ticker = createTicker(_tick)..start();
  }

  @override
  void didUpdateWidget(WordField old) {
    super.didUpdateWidget(old);
    if (old.name != widget.name) {
      _assignPhrases();
      _buildAtlases();
    }
    if (old.text != widget.text) _layoutText();
    if (old.shape != widget.shape || widget.shape == FieldShape.emblem && old.emblem != widget.emblem) {
      if (widget.shape == FieldShape.emblem) _layoutEmblem();
      _sinceShape = 0;
      _focus = null;
      _dressed = false;
      if (widget.shape == FieldShape.envelope) {
        _pressed = null;
        _opened = false;
        _layoutEnvelope();
      }
      // A newly gathered heart starts out facing the viewer.
      if (widget.shape == FieldShape.heart) {
        if (old.shape != FieldShape.envelope) _yaw = -.45;
        _beatAt = _beatEvery - gatherTime.inMilliseconds / 1000;
      }
    }
    // Scatter before spelling something new, but not on every typed letter.
    final spells = widget.shape == FieldShape.text;
    if (spells && (old.shape != widget.shape || old.text != widget.text && old.name == widget.name)) _burst = .9;
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_buildAtlases);
    _ticker.dispose();
    _frame.dispose();
    _small?.image.dispose();
    _big?.image.dispose();
    _heroText?.dispose();
    _book?.dispose();
    super.dispose();
  }

  static bool _inHeart(double x, double y, double z) =>
      pow(x * x + y * y + 2.25 * z * z - 1, 3) - (x * x + .1125 * z * z) * y * y * y <= 0;

  _Word _spawn() {
    final w = _Word();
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
          ? phrases.length
          : i % 5 == 0
              ? (i ~/ 5).isEven ? 0 : 1
              : (i * 17 + i ~/ 40) % phrases.length;
    }
    _dress();
  }

  /// Gives every word the phrase its place in the current shape calls for.
  void _dress() {
    _dressed = true;
    for (final w in _words) {
      w.phrase = switch (widget.shape) {
            FieldShape.envelope => (w.inEnvelope ?? w.inFire)?.phrase,
            FieldShape.text => w.inText?.phrase,
            FieldShape.emblem => w.inEmblem?.phrase,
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
      for (var p = 0; p < phrases.length; p++)
        if (!slim.hasMatch(phrases[p].$1)) p,
    };
    double width(int p) => _small!.rects[p].width / _small!.font;
    return Typesetter({
      for (var p = 0; p < phrases.length; p++)
        if (all || !tall.contains(p)) p: width(p),
      if (widget.name.isNotEmpty) phrases.length: width(phrases.length),
    }, _rnd, lead: lead, tall: tall);
  }

  /// Sets words at the smallest size, from [size] up, that needs at most [most].
  static List<Slot> _fit(double size, int most, List<Slot> Function(double) typeset) {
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
    final t = _typesetter();
    // The words not used wait inside and come out as the heart.
    final slots = _fit(max(5.8, _envelope.width * .0165), _count - 420, (size) => _envelope.typeset(t, size))..shuffle(_rnd);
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
    for (final text in [for (final p in phrases) p.$1, widget.name.isEmpty ? ' ' : widget.name]) {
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
    final pic = rec.endRecording();
    final img = pic.toImageSync(width.toInt(), (y + row + pad).ceil());
    pic.dispose();
    return _Atlas(img, rects, font);
  }

  /// Rasterises the text and typesets words, row by row, inside its strokes.
  Future<void> _layoutText() async {
    final job = ++_textJob;
    final text = widget.text;
    if (text.isEmpty || _size.isEmpty) {
      _textReady = false;
      return;
    }
    TextPainter layout(double f, [Paint? stroke]) {
      var style = serifStyle(f, weight: 700, color: widget.palette.word);
      // `color` and `foreground` are exclusive, so build the stroke style afresh.
      if (stroke != null) {
        style = TextStyle(
            fontFamily: serif, fontStyle: FontStyle.italic, fontSize: f, height: 1.1, fontWeight: style.fontWeight,
            fontVariations: style.fontVariations, foreground: stroke);
      }
      return TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, maxLines: 1)..layout();
    }

    final probe = layout(100);
    final font = min(100 * min(_size.width * .9, 1300) / probe.width, min(_size.height * .36, 360.0));
    probe.dispose();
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
    final least = max(font * .033, min(MediaQuery.devicePixelRatioOf(context) >= 2 ? 4.5 : 7.0, font * .06));
    final slots = _fit(least, _count, (size) => t.strew(Rect.fromLTWH(0, 0, w - 1, h - 1), size,
        (x, y) => x < w && y < h && data.getUint8((y.floor() * w + x.floor()) * 4 + 3) > 110, within: .74))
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

  /// The same for a name, whose words have to be so small on a phone that they
  /// would hardly be seen if they were as faint.
  static double _spelt(_Word w, Slot slot) {
    final tiny = ((9 - slot.size) / 4).clamp(0.0, 1.0);
    final least = .2 + .3 * tiny, shade = .7 + .2 * tiny;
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
    // The first name typed on the landing page takes a moment to typeset.
    if (shape == FieldShape.text && !_textReady) shape = _emblem ? FieldShape.emblem : FieldShape.heart;
    final radius = _r = _r == 0 ? _radius : _r + (_radius - _r) * (1 - exp(-dt * 4));

    final heart = shape == FieldShape.heart;
    _beatAt += dt;
    if (_beatAt >= _beatEvery) _beatAt %= _beatEvery;
    _beat = heart || shape == FieldShape.envelope || shape == FieldShape.emblem ? lubDub(_beatAt) : 0;

    // Turns forever; only while looking at a word does it nearly hold still.
    final near = _near.v.clamp(0.0, 1.0);
    _yaw += dt * (2 * pi / _turn * (1 - near) + near * .03 * cos(_time * .5));
    final cy = cos(_yaw), sy = sin(_yaw);
    (double, double, double) solid(_Word w) {
      final px = w.hx * .86, py = (w.hy - .1) * .86, pz = w.hz * .86;
      return (px * cy + pz * sy, -py, pz * cy - px * sy);
    }

    final focus = _focus;
    final (fx, fy, fz) = focus == null ? (0.0, 0.0, 0.0) : solid(focus);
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
    _textAmt += ((shape == FieldShape.text && _burst == 0 ? 1 : 0) - _textAmt) * (1 - exp(-dt * 3));
    _envelopeAmt += ((shape == FieldShape.envelope || shape == FieldShape.emblem ? 1 : 0) - _envelopeAmt) * (1 - exp(-dt * 3));
    // Words change their phrase in flight, where nobody can tell.
    if (!_dressed && _sinceShape > .3) _dress();

    final opening = _opening = _pressed == null ? 0.0 : (now - _pressed!).inMicroseconds / 1e6;
    _flash = max(0, _flash - dt / .9);
    if (shape == FieldShape.envelope) {
      // Once the page has settled, as printing it takes a moment.
      if (_book == null && (_sinceShape > .5 || _pressed != null)) _book = Book(_typesetter(), _print, widget.palette);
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

    for (final w in _words) {
      double tx, ty, ts, ta, rate = w.rate;
      switch (shape) {
        case FieldShape.flight:
          w.fz -= dt * .30;
          final wrapped = w.fz < .1;
          if (wrapped) w.fz += 1.5;
          w.depth = -w.fz;
          tx = w.fx * _size.width * .42 / w.fz;
          ty = w.fy * _size.height * .42 / w.fz;
          ts = min(90, 13 / w.fz);
          ta = w.shade * ((w.fz - .1) / .2).clamp(0, 1) * ((1.6 - w.fz) / .5).clamp(0, 1) * .8;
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
            final (px, py) = row == null ? (w.hx * fc * .7 + w.hz * fs, (.1 - w.hy) * .7) : (row.x / 100 * fc, row.y / 100);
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
            if (slot.part == Part.seal || slot.part == Part.sealHeart) {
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
          final slot = w.inEmblem, k = radius / 100 * (1 + .03 * _beat);
          rate = 1.5 * w.rate + 80 * lock * lock;
          if (slot == null) {
            (tx, ty, ts, ta) = (w.x, w.y, w.size, 0);
          } else {
            // Swings gently from side to side, some words nearer than others.
            final a = .38 * sin(_time * .7), z = w.hz * 7;
            tx = (slot.x * cos(a) + z * sin(a)) * k;
            ty = slot.y * k + sin(_time * .9 + w.tint * 40) * 1.2;
            ts = slot.size * k * (1 + w.hz * .12);
            ta = _soft(w, slot);
            w.depth = slot.tone;
          }
        case FieldShape.heart:
          final (px, py, pz) = solid(w); // pz points towards the viewer
          // Distance from the camera, 1 being the plane it looks at.
          final zoom = exp(_zoom.v);
          final dist = 1 - (pz - _pz.v) * .22 * zoom;
          final persp = zoom / max(dist, .12) * (1 + .032 * _beat);
          tx = (px - _px.v) * radius * persp + sin(_time * .7 + w.tint * 40) * 3 * (1 - near);
          ty = (py - _py.v) * radius * persp;
          ts = min(w.base * persp * sizeK, 260);
          ta = w.shade * (.66 + pz * .55).clamp(.12, 1) * ((dist - .25) / .35).clamp(0, 1) * (1 - .64 * near);
          if (identical(w, _hero)) ta = ta + (1 - ta) * near;
          w.depth = pz;
          rate = w.rate + (_flash > 0 ? 2.5 : 0) + 80 * lock * lock;
      }
      if (w.extra && shape != FieldShape.text && shape != FieldShape.envelope) ta = 0;
      final e = 1 - exp(-dt * rate);
      w.x += (tx - w.x) * e;
      w.y += (ty - w.y) * e;
      w.size += (ts - w.size) * e;
      w.alpha += (ta - w.alpha) * e;
    }
    _order.sort((a, b) => a.depth.compareTo(b.depth));
    _frame.value++;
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
    final text = best.phrase < phrases.length ? phrases[best.phrase].$1 : widget.name;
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
        if (box.biggest != _size) {
          _size = box.biggest;
          _center = null;
          _layoutText();
          if (widget.shape == FieldShape.envelope) {
            _layoutEnvelope();
            _dress();
          }
        }
        final paint = CustomPaint(
            size: Size.infinite, painter: _FieldPainter(this, widget.palette, MediaQuery.devicePixelRatioOf(context)));
        if (widget.shape == FieldShape.envelope) {
          final r = _envelope.sealRadius * 1.35;
          return Stack(children: [
            Positioned.fill(child: RepaintBoundary(child: paint)),
            Positioned.fromRect(
              rect: Rect.fromCircle(center: widget.center.alongSize(_size) + Offset(0, _envelope.sealY), radius: r),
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
    final dust = Paint();
    for (var i = 0; i < 36; i++) {
      final w = s._words[i];
      final y = (w.sy * .5 + .5 - s._time * (.004 + w.tint * .008)) % 1;
      dust.color = palette.pale.withValues(alpha: .12 + .3 * pow(sin(s._time * (.4 + w.tint) + i), 2));
      canvas.drawCircle(Offset((w.sx * .5 + .5) * size.width, y * size.height), .6 + w.tint * .8, dust);
    }
    void words([bool Function(_Word)? which]) {
      _draw(canvas, size, c, small, (px) => px <= 40, which);
      _draw(canvas, size, c, big, (px) => px > 40, which);
    }

    if (s.widget.shape == FieldShape.envelope && s._book != null && s._opening > .8) {
      _paintBook(canvas, size, c, s._book!, words);
    } else {
      words();
    }
    // Leaves as quickly as it came.
    final flash = s.widget.shape == FieldShape.envelope ? s._flash : s._flash * s._flash * s._flash;
    if (flash > 0) {
      canvas.drawRect(
          Offset.zero & size, Paint()
            ..shader = ui.Gradient.radial(c, size.longestSide * .8, [
              Color.lerp(palette.glow, const Color(0xFFFFD9A0), .55)!.withValues(alpha: flash),
              palette.glow.withValues(alpha: .95 * flash),
              palette.mid.withValues(alpha: .8 * flash),
            ], const [0, .45, 1]));
    }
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

  /// The book leaving the envelope, with the heart burning in it and snow all around.
  void _paintBook(Canvas canvas, Size size, Offset c, Book book, void Function([bool Function(_Word)?]) words) {
    final t = s._opening, v = s._envelope, snow = Book.snow(t) * (1 - s._flash), whole = Offset.zero & size;
    book.paintSnow(canvas, size, t, s._fireAt, snow, front: false);
    words((w) => w.inEnvelope != null);
    final gone = ((Book.fly(t) - .3) / .5).clamp(0.0, 1.0);
    if (gone < 1) {
      canvas.save();
      if (Book.falling(t) == 0) {
        // Still behind the edge of the pocket.
        final y = c.dy + s._sink, half = v.width * .455;
        canvas.clipPath(Path()
          ..addPolygon([Offset(c.dx - half, 0), Offset(c.dx - half, y + v.top), Offset(c.dx, y + v.tip), Offset(c.dx + half, y + v.top), Offset(c.dx + half, 0)], true));
      }
      if (gone > 0) canvas.saveLayer(whole, Paint()..color = Colors.white.withValues(alpha: 1 - gone));
      book.paint(canvas, t, c, size, v, s._sink);
      if (gone > 0) canvas.restore();
      canvas.restore();
    }
    if (s._fireSize > 1) {
      Book.paintGlow(canvas, t, s._fireAt, s._fireSize);
      _drawFlames(canvas, t, s._fireAt, s._fireSize);
      words((w) => w.inEnvelope == null);
    }
    book.paintSnow(canvas, size, t, s._fireAt, snow, front: true);
  }

  /// Words that rise off the heart like tongues of fire.
  void _drawFlames(Canvas canvas, double t, Offset at, double r) {
    const n = 300;
    final atlas = s._small!;
    final tr = Float32List(n * 4), rc = Float32List(n * 4);
    final cl = Int32List(n);
    for (var i = 0; i < n; i++) {
      final w = s._words[i];
      final age = (t * (.5 + .5 * w.shade) + w.tint * 7) % 1.0;
      // They leave its whole outline, rise highest in the middle and close in on a tip.
      final from = Book.outline(2 * pi * (i + .5) / n), high = 1 - from.dx.abs();
      final sway = sin(t * 4.2 + w.tint * 40 + age * 5) * .12 * age;
      final x = at.dx + r * (from.dx * (1.02 - .45 * age * age) + sway);
      final y = at.dy + r * (from.dy - age * (.55 + .95 * high * high) * (.6 + .6 * w.shade));
      final rect = atlas.rects[w.phrase], sc = r * .15 * (1 - .7 * age) / atlas.font;
      final turn = -pi / 2 - from.dx * .45 * age + cos(t * 4.2 + w.tint * 40 + age * 5) * .22;
      final co = cos(turn) * sc, si = sin(turn) * sc;
      tr[i * 4] = co;
      tr[i * 4 + 1] = si;
      tr[i * 4 + 2] = x - co * rect.width / 2 + si * rect.height / 2;
      tr[i * 4 + 3] = y - si * rect.width / 2 - co * rect.height / 2;
      rc[i * 4] = rect.left;
      rc[i * 4 + 1] = rect.top;
      rc[i * 4 + 2] = rect.right;
      rc[i * 4 + 3] = rect.bottom;
      final alpha = Book.burn(t) * (1 - Book.fly(t)) * min(1, age * 3) * (1 - age);
      cl[i] = Book.fire(.12 + age * .8).withValues(alpha: alpha.clamp(0, 1)).toARGB32();
    }
    canvas.drawRawAtlas(atlas.image, tr, rc, cl, BlendMode.modulate, null, Paint()
      ..filterQuality = FilterQuality.medium
      ..blendMode = BlendMode.plus);
  }

  /// A darker, richer version of a colour, for the heartbeat.
  static Color _deep(Color c) {
    final h = HSLColor.fromColor(c);
    return h.withSaturation(1).withLightness(h.lightness * .7).toColor();
  }

  void _draw(Canvas canvas, Size size, Offset c, _Atlas atlas, bool Function(double) pick, [bool Function(_Word)? which]) {
    final n = s._words.length;
    final tr = Float32List(n * 4), rc = Float32List(n * 4);
    final cl = Int32List(n);
    final flush = (s._beat * .32).clamp(0.0, .4);
    final word = Color.lerp(palette.word, _deep(palette.word), flush)!;
    final pale = Color.lerp(palette.pale, _deep(palette.pale), flush)!;
    final bright = Color.lerp(palette.pale, Colors.white, .45)!;
    final emblem = s.widget.shape == FieldShape.emblem;
    final letter = <Part, Color>{
      Part.stripe: Color.lerp(palette.word, palette.accent, .3)!,
      Part.stripe2: Colors.white,
      Part.flap: Color.lerp(palette.pale, Colors.white, .85)!,
      Part.fold: Color.lerp(palette.pale, palette.word, .42)!,
      Part.side: Color.lerp(palette.pale, palette.word, emblem ? .5 : .78)!,
      Part.seal: palette.word,
      Part.sealHeart: Colors.white,
    };
    var k = 0;
    for (final w in s._order) {
      final fs = w.size;
      if (w.alpha < .02 || identical(w, s._hero) || !pick(fs * dpr) || which != null && !which(w)) continue;
      final r = atlas.rects[w.phrase];
      final sc = fs / atlas.font;
      final x = c.dx + w.x - r.width * sc / 2, y = c.dy + w.y - r.height * sc / 2;
      if (x > size.width || y > size.height || x + r.width * sc < 0 || y + r.height * sc < 0) continue;
      tr[k * 4] = sc;
      tr[k * 4 + 2] = x;
      tr[k * 4 + 3] = y;
      rc[k * 4] = r.left;
      rc[k * 4 + 1] = r.top;
      rc[k * 4 + 2] = r.right;
      rc[k * 4 + 3] = r.bottom;
      var col = w.tint > .78 ? pale : Color.lerp(word, pale, w.tint * .45)!;
      // Several tones, as in the heart, so that single words can be told apart.
      if (s._textAmt > .01) col = Color.lerp(col, bright, s._textAmt * (.5 + .5 * w.shade))!;
      final burning = s.widget.shape != FieldShape.envelope ? s._flash : w.inEnvelope == null ? 1.0 : 0.0;
      if (burning > 0) {
        // Red, to stand out from the yellow flames, and hottest at the top.
        final heat = w.inFire == null ? .9 : .56 + w.inFire!.y / 420 + .07 * sin(s._time * 7 + w.tint * 40);
        col = Color.lerp(col, Book.fire(heat), burning)!;
      }
      final piece = letter[(emblem ? w.inEmblem : w.inEnvelope)?.part];
      if (s._envelopeAmt > .01 && piece != null) col = Color.lerp(col, piece, s._envelopeAmt * (.75 + .25 * w.shade))!;
      if (emblem && piece == null) col = Color.lerp(col, bright, .25 + .4 * w.shade)!;
      cl[k] = col.withValues(alpha: (w.alpha * (1 + flush * .4)).clamp(0, 1)).toARGB32();
      k++;
    }
    if (k == 0) return;
    void stamp(double alpha) => canvas.drawRawAtlas(
        atlas.image, Float32List.sublistView(tr, 0, k * 4), Float32List.sublistView(rc, 0, k * 4), Int32List.sublistView(cl, 0, k),
        BlendMode.modulate, null, Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Colors.white.withValues(alpha: alpha));
    stamp(1);
    // Tiny letters have hairlines that nearly vanish; printing them twice
    // makes them bolder.
    final bold = max(s._textAmt, s._envelopeAmt).clamp(0.0, 1.0);
    if (bold > .01) stamp(dpr >= 2 ? bold : bold * .7);
  }

  @override
  bool shouldRepaint(_FieldPainter old) => old.palette != palette || old.dpr != dpr;
}

/// Glowing backdrop shared by every screen.
class LoveBackground extends StatelessWidget {
  const LoveBackground({super.key, required this.palette, required this.child, this.center = Alignment.center, this.calm = false});
  final LovePalette palette;
  final Widget child;
  final Alignment center;

  /// Dimmer variant for screens with a lot of text.
  final bool calm;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 700),
        constraints: const BoxConstraints.expand(),
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: center,
            radius: 1.15,
            colors: calm
                ? [Color.lerp(palette.mid, palette.dark, .35)!, Color.lerp(palette.mid, palette.dark, .7)!, palette.dark]
                : [palette.glow, palette.mid, palette.dark],
            stops: const [0, .42, 1],
          ),
        ),
        child: child,
      );
}
