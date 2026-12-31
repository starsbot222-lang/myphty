import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

/// Which piece of the envelope, the present or the cake a word belongs to.
enum Part { text, side, flap, sealHeart, lid, candle, plate, berry }

/// One word set in place: its phrase, centre and size.
class Slot {
  const Slot(this.phrase, this.x, this.y, this.size, this.part, {this.covered = false, this.tone = 1, this.turn = 0, this.hue = 0});
  final int phrase;
  final double x, y, size;
  final Part part;

  /// Under the seal, so unseen until that breaks.
  final bool covered;

  /// 1 for a word wholly within the shape, 0 for one that sticks out as far as
  /// it may. Those are fainter, which makes for a soft outline.
  final double tone;

  /// The angle it is written at.
  final double turn;

  /// Which of the party's colours, for a candle.
  final int hue;
}

/// Draws shapes with nothing but words: [fill] sets them in tight rows that end
/// exactly at the edges, [strew] throws them in loosely for a soft outline.
class Typesetter {
  Typesetter(this.widths, this._rnd, {this.pitch = .66, this.lead = .52, this.tall = const {}}) : _narrowest = widths.entries.reduce((a, b) => a.value <= b.value ? a : b).key;

  /// Phrase index to its width at size 1.
  final Map<int, double> widths;
  final Random _rnd;
  final int _narrowest;
  late final _all = widths.keys.toList();

  /// Height a strewn word keeps to itself, relative to its size.
  final double lead;

  /// Phrases in scripts that stand taller than Latin letters: set smaller, and
  /// given more room.
  final Set<int> tall;

  /// Distance between rows, relative to the word size.
  final double pitch;

  /// Some word at most [wide] times as wide as it is high, or else the narrowest.
  int any(double wide) {
    for (var i = 0; i < 12; i++) {
      final p = _all[_rnd.nextInt(_all.length)];
      if (!tall.contains(p) && widths[p]! <= wide) return p;
    }
    return _narrowest;
  }

  List<Slot> fill(Rect area, double size, bool Function(double x, double y) inside, {Part part = Part.text}) {
    final out = <Slot>[];
    for (var y = area.top + size * .3; y < area.bottom; y += size * pitch) {
      double? from;
      for (var x = area.left; x <= area.right + 1; x++) {
        final ink = x <= area.right && inside(x, y);
        if (ink) {
          from ??= x;
        } else if (from != null) {
          _row(out, from, x, y, size, part);
          from = null;
        }
      }
    }
    return out;
  }

  /// Strews words over a shape, in no rows at all: large ones first, then ever
  /// smaller ones into what is left. At least the part [within] of each lies
  /// inside, so the outline comes from where words crowd and not from an edge.
  ///
  /// With [fine], words half as large then go into the thin parts, where no
  /// other fits.
  List<Slot> strew(Rect area, double size, bool Function(double x, double y) inside,
      {Part part = Part.text, double within = .62, double crowd = .3, bool fine = false}) {
    final cell = max(1.0, size * (fine ? .1 : .16));
    final w = (area.width / cell).ceil(), h = (area.height / cell).ceil();
    // The shape as a summed table, to look up at once how much of a word is in it.
    final sum = Int32List((w + 1) * (h + 1)), cells = <int>[];
    for (var j = 0; j < h; j++) {
      for (var i = 0, row = 0; i < w; i++) {
        if (inside(area.left + (i + .5) * cell, area.top + (j + .5) * cell)) {
          row++;
          cells.add(j * w + i);
        }
        sum[(j + 1) * (w + 1) + i + 1] = sum[j * (w + 1) + i + 1] + row;
      }
    }
    final out = <Slot>[], taken = Uint8List(w * h);
    if (cells.isEmpty) return out;
    double r(double a, double b) => a + (b - a) * _rnd.nextDouble();
    final tries = cells.length * (fine ? 2 : 3);
    for (var n = 0; n < (fine ? tries * 2 : tries); n++) {
      final small = n >= tries, need = small ? within * .85 : within;
      final at = cells[_rnd.nextInt(cells.length)];
      if (taken[at] > 0) continue;
      final k = n % tries / tries, p = _all[_rnd.nextInt(_all.length)], upright = tall.contains(p);
      final s = size * (small ? .66 - .2 * k : 1.45 - .75 * sqrt(k)) * r(.9, 1.1) * (upright ? .8 : 1);
      final long = (widths[p]! - .3) * s / cell, high = (upright ? .95 : lead) * s / cell;
      final x = at % w + r(-.3, .3) * long, y = at ~/ w + r(-.3, .3) * high;
      final l = (x - long / 2).round(), t = (y - high / 2).round(), rr = (x + long / 2).round(), b = (y + high / 2).round();
      final size2 = max(1, (rr - l) * (b - t));
      final cl = l.clamp(0, w), ct = t.clamp(0, h), cr = rr.clamp(0, w), cb = b.clamp(0, h);
      final within2 = (sum[cb * (w + 1) + cr] - sum[ct * (w + 1) + cr] - sum[cb * (w + 1) + cl] + sum[ct * (w + 1) + cl]) / size2;
      if (within2 < need) continue;
      var busy = 0;
      for (var j = ct; j < cb; j++) {
        for (var i = cl; i < cr; i++) {
          if (taken[j * w + i] > 0) busy++;
        }
      }
      if (busy > size2 * crowd) continue;
      for (var j = ct; j < cb; j++) {
        taken.fillRange(j * w + cl, j * w + cr, 1);
      }
      out.add(Slot(p, area.left + x * cell, area.top + y * cell, s, part, tone: small ? .7 : ((within2 - within) / (1 - within)).clamp(0, 1)));
    }
    return out;
  }

  /// Picks words whose total width is nearest to the run, then scales them to
  /// fit it exactly.
  void _row(List<Slot> out, double from, double to, double y, double size, Part part) {
    // Neighbours overlap by the blank margin each word carries.
    const margin = .13;
    final room = to - from + 2 * margin * size;
    double wide(int p) => (widths[p]! - margin) * size;
    var best = [_narrowest];
    var bestTotal = wide(_narrowest) + margin * size;
    double miss(double total) => log(room / total).abs();
    for (var i = 0; i < 16; i++) {
      final line = <int>[];
      var total = margin * size;
      while (true) {
        final p = _all[_rnd.nextInt(_all.length)];
        if (total + wide(p) > room * 1.14) break;
        if (line.isNotEmpty && line.last == p) continue;
        line.add(p);
        total += wide(p);
      }
      if (line.isNotEmpty && miss(total) < miss(bestTotal)) {
        best = line;
        bestTotal = total;
      }
    }
    final scale = min(room / bestTotal, 1.25);
    if (scale < .42) return; // a sliver no word fits
    var x = (from + to) / 2 - bestTotal * scale / 2;
    for (final p in best) {
      final w = widths[p]! * size * scale;
      out.add(Slot(p, x + w / 2, y, size * scale, part));
      x += w - margin * size * scale;
    }
  }
}

/// Whether a point lies in a heart 100 in radius.
bool inFlatHeart(double x, double y) {
  final u = x / 100, v = 1.25 * (.23 - y / 95);
  return u * u + pow(v - sqrt(u.abs()), 2) < 1;
}

const heartArea = Rect.fromLTRB(-100, -98, 100, 98);

/// The geometry of a sealed envelope, centred on the origin.
class Envelope {
  Envelope(this.width);

  /// Fits an envelope to the screen, leaving room for the open flap.
  Envelope.on(Size screen) : this(min(min(screen.width * .88, 540), screen.height * .64));

  final double width;
  double get height => width * .64;
  double get half => width / 2;

  /// The hinge of the flap, its tip, and the seal upon it.
  double get top => -height / 2;
  double get tip => height * .13;
  double get sealY => tip - height * .05;
  double get sealRadius => width * .15;

  bool _heart(double x, double y, double size) => inFlatHeart(x / size * 100, (y - sealY) / size * 100 - 4);

  /// Few words overlap and the pieces are wide apart, or one could not make out
  /// what it is.
  List<Slot> typeset(Typesetter t, double size) {
    final area = Rect.fromCenter(center: Offset.zero, width: width, height: height), gap = width * .019;
    // Height of the flap's edge.
    double edge(double x) => tip - (tip - top) * x.abs() / half;
    List<Slot> piece(Part part, bool Function(double x, double y) inside) => [
          ...t.strew(area, size, (x, y) => inside(x, y) && !_heart(x, y, sealRadius * 1.3), part: part, within: .74, crowd: .04),
          // Under the heart, to be seen once it breaks.
          for (final s in t.strew(area, size, (x, y) => inside(x, y) && _heart(x, y, sealRadius * 1.3), part: part, within: .74, crowd: .04))
            Slot(s.phrase, s.x, s.y, s.size, part, covered: true, tone: s.tone),
        ];
    return [
      ...piece(Part.flap, (x, y) => y < edge(x) - gap),
      ...piece(Part.side, (x, y) => y > edge(x) + gap),
      ...t.strew(area, size * .78, (x, y) => _heart(x, y, sealRadius), part: Part.sealHeart, within: .78, crowd: .1, fine: true),
    ];
  }
}
