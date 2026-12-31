import 'dart:math';
import 'dart:ui';

import 'cake.dart';
import 'typesetter.dart';

/// What the words on the landing page turn into, one after another.
enum Emblem { heart, letter, book, infinity, cake, gift }

/// Few words may overlap here, as this is the first thing one sees.
const _crowd = .03;

/// Words that draw an emblem about 100 in radius, centred on the origin.
List<Slot> typesetEmblem(Emblem emblem, Typesetter type) => switch (emblem) {
      Emblem.heart => type.strew(heartArea, 7.2, inFlatHeart, crowd: _crowd),
      Emblem.letter => _letter(type),
      Emblem.book => _book(type),
      Emblem.infinity => _infinity(type),
      Emblem.cake => _raised(Cake(212).picture(type, 4.6), 0),
      Emblem.gift => _raised(Gift(162).typeset(type, 5), 14),
    };

List<Slot> _raised(List<Slot> slots, double by) =>
    [for (final s in slots) Slot(s.phrase, s.x, s.y + by, s.size, s.part, tone: s.tone, turn: s.turn, hue: s.hue)];

/// A closed envelope, plainer than the one in the story: a flap, what it lies
/// on and a heart, with wide gaps between them.
List<Slot> _letter(Typesetter type) {
  const wide = 102.0, high = 66.0, tip = 22.0, heartY = 14.0;
  // Height of the flap's edge.
  double edge(double x) => tip - (tip + high) * x.abs() / wide;
  bool clear(double x, double y) => !inFlatHeart(x / .42, (y - heartY) / .42);
  bool heart(double x, double y) => inFlatHeart(x / .29, (y - heartY) / .29);
  const area = Rect.fromLTRB(-wide, -high, wide, high);
  return [
    ...type.strew(area, 5, (x, y) => y < edge(x) - 5 && clear(x, y), part: Part.flap, within: .7, crowd: _crowd),
    ...type.strew(area, 5, (x, y) => y > edge(x) + 5 && clear(x, y), part: Part.side, within: .7, crowd: _crowd),
    ...type.strew(area, 4.2, heart, part: Part.sealHeart, within: .74, crowd: _crowd),
  ];
}

/// An open book seen from the front, with a heart rising from it.
List<Slot> _book(Typesetter type) {
  // The pages rise from the fold and then level out.
  double curve(double x) => -15 * sin(pi * min(1, x.abs() / 104 * .9 + .1));
  bool page(double x, double y) => x.abs() > 4 && x.abs() < 100 && y > -14 + curve(x) && y < 76 + curve(x);
  bool cover(double x, double y) => x.abs() < 106 && y > 0 && y < 91 + curve(x) * .55 && !(x.abs() < 103 && y < 82 + curve(x));
  bool heart(double x, double y) => inFlatHeart(x / .34, (y + 62) / .34);
  const area = Rect.fromLTRB(-107, -100, 107, 94);
  return [
    ...type.strew(area, 5.8, page, part: Part.flap, crowd: _crowd),
    ...type.strew(area, 4.6, cover, part: Part.side, crowd: _crowd),
    ...type.strew(area, 4.6, heart, part: Part.sealHeart, crowd: _crowd),
  ];
}

List<Slot> _infinity(Typesetter type) {
  final line = [
    for (var i = 0; i < 120; i++)
      () {
        final a = 2 * pi * i / 120, d = 1 + sin(a) * sin(a);
        return Offset(86 * cos(a) / d, 112 * sin(a) * cos(a) / d);
      }(),
  ];
  return type.strew(const Rect.fromLTRB(-106, -62, 106, 62), 6.6, (x, y) {
    final p = Offset(x, y);
    return line.any((q) => (p - q).distanceSquared < 17 * 17);
  }, crowd: _crowd);
}
