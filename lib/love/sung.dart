import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'strings.dart';
import 'web_bridge.dart';
import 'word_field.dart';

/// Something written while the song sings: small words above large ones, each
/// with the second it comes, until [to]. The [note] says it in the reader's language.
typedef SungLine = ({List<(double, String)> small, List<(double, String)> large, double to, String note});

/// When "I", "wanna", "be" and "yours" are sung, measured in web/music/yours.m4a.
/// The first "yours" is when the halves of the heart meet.
const sungAt = [
  [10.55, 10.91, 11.40, 11.80],
  [12.23, 12.70, 13.11, 13.58],
  [14.33, 14.50, 14.95, 15.38],
  [17.36, 17.92, 18.49, 18.89],
  [20.92, 21.66, 22.07, 22.42],
  [24.47, 24.90, 25.59, 26.02],
  [28.06, 28.50, 29.15, 29.58],
];

/// All that is written. What comes before the chorus are words of our own, as
/// long as the lines that are sung there.
List<SungLine> sungLines(S s) => [
      (small: [(1.65, s.halfHeart)], large: [(2.9, s.withMe)], to: 5.3, note: ''),
      (small: [(5.4, s.otherHalf)], large: [(6.6, s.withYou)], to: 7.95, note: ''),
      (small: [(8.05, s.letThem)], large: [(9.0, s.beOne)], to: 10.45, note: ''),
      for (final (i, [me, wanna, be, yours]) in sungAt.indexed)
        (
          small: [(me, 'I'), (wanna, 'wanna')],
          large: [(be, 'be'), (yours, 'yours')],
          to: i + 1 < sungAt.length ? (sungAt[i + 1][0] - .05).clamp(0, yours + 2.2) : yours + 1.6,
          note: s.toBeYours,
        ),
    ];

/// Shows [lines] in step with the song itself, wherever it is. While it cannot be
/// heard the time goes on alone, [from] what it was.
class Sung extends StatefulWidget {
  const Sung(this.lines, {super.key, this.from = 0, required this.shadows});
  final List<SungLine> lines;
  final double from;
  final List<Shadow> shadows;
  @override
  State<Sung> createState() => _SungState();
}

class _SungState extends State<Sung> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final _time = ValueNotifier(widget.from);
  var _before = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((now) {
      final step = (now - _before).inMicroseconds / 1e6, song = songTime();
      _before = now;
      _time.value = song >= 0 ? song : _time.value + step;
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  Widget _words(List<(double, String)> words, double t, TextStyle style) => Text.rich(
        TextSpan(children: [
          for (final (i, (at, word)) in words.indexed)
            TextSpan(text: i == 0 ? word : ' $word', style: TextStyle(color: style.color!.withValues(alpha: ((t - at + .06) / .2).clamp(0, 1)), shadows: t < at ? const [] : null)),
        ]),
        style: style,
        textAlign: TextAlign.center,
      );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: _time,
        builder: (_, t, _) {
          final line = widget.lines.where((l) => t >= l.small.first.$1 - .1 && t < l.to).firstOrNull;
          if (line == null) return const SizedBox();
          return Opacity(
            opacity: ((line.to - t) / .3).clamp(0, 1),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _words(line.small, t, TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w600, shadows: widget.shadows)),
                _words(line.large, t, serifStyle(60, weight: 600, color: const Color(0xFFFFF0DC), height: 1.05).copyWith(shadows: widget.shadows)),
                if (line.note.isNotEmpty)
                  Opacity(opacity: ((t - line.large.last.$1) / .5).clamp(0, 1), child: Text(line.note, style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w500, shadows: widget.shadows))),
              ]),
            ),
          );
        },
      );
}
