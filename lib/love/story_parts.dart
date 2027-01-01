import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'greeting.dart';
import 'strings.dart';
import 'ui.dart';
import 'web_bridge.dart';
import 'word_field.dart';

/// How long a scene lasts if nobody taps.
const sceneTime = Duration(seconds: 10);

/// The same for the great heart the love story begins with, as there is the most to see.
const heartTime = Duration(seconds: 15);

/// The same for a letter: a long one takes longer, to write itself out and then
/// to be read.
Duration letterTime(String text) {
  final needed = Typed.duration(text) + Duration(milliseconds: 3000 + text.length * 35);
  return needed > sceneTime ? needed : sceneTime;
}

/// Lines of text laid out only once: some scripts take so long that whatever
/// moves meanwhile would stumble.
class Captions {
  final _lines = <String, TextPainter>{};

  /// Lays them out again, once the font for some script has arrived.
  void refresh() {
    for (final line in _lines.values) {
      line
        ..markNeedsLayout()
        ..layout();
    }
  }

  void dispose() {
    for (final line in _lines.values) {
      line.dispose();
    }
  }

  /// A phrase and the name of its language.
  Widget of(BuildContext context, (String, String) phrase, double size, Color pale) => Column(mainAxisSize: MainAxisSize.min, children: [
        FittedBox(fit: BoxFit.scaleDown, child: _line(context, phrase.$1, phraseStyle(phrase.$1, size))),
        const SizedBox(height: 6),
        _line(context, phrase.$2, TextStyle(color: pale, fontSize: 16)),
      ]);

  Widget _line(BuildContext context, String text, TextStyle style) {
    final line = _lines[text] ??= TextPainter(
        text: TextSpan(text: text, style: Theme.of(context).textTheme.bodyMedium!.merge(style)),
        textDirection: TextDirection.ltr,
        maxLines: 1)
      ..layout();
    return Semantics(label: text, child: CustomPaint(size: line.size, painter: _LinePainter(line)));
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.line);
  final TextPainter line;

  @override
  void paint(Canvas canvas, Size size) => line.paint(canvas, Offset.zero);

  @override
  bool shouldRepaint(_LinePainter old) => true; // the font may have arrived
}

/// Shows one thing after another, then nothing. It counts rather than follow the
/// clock, so that a slow phone skips none.
class InTurn extends StatefulWidget {
  const InTurn({super.key, required this.count, required this.builder, this.each = const Duration(milliseconds: 250)});
  final int count;
  final Duration each;
  final Widget Function(int i) builder;
  @override
  State<InTurn> createState() => _InTurnState();
}

class _InTurnState extends State<InTurn> {
  int _at = 0;
  late final Timer _timer = Timer.periodic(widget.each, (timer) {
    setState(() => _at++);
    if (_at == widget.count) timer.cancel();
  });

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _at < widget.count ? widget.builder(_at) : const SizedBox();
}

/// Rebuilds only when [read] gives something new, not on every tick.
class Changes extends StatefulWidget {
  const Changes({super.key, required this.animation, required this.read, required this.builder});
  final Animation<double> animation;
  final int Function() read;
  final Widget Function(int) builder;
  @override
  State<Changes> createState() => _ChangesState();
}

class _ChangesState extends State<Changes> {
  late int _now = widget.read();

  @override
  void initState() {
    super.initState();
    widget.animation.addListener(_look);
  }

  @override
  void dispose() {
    widget.animation.removeListener(_look);
    super.dispose();
  }

  void _look() {
    final now = widget.read();
    if (now != _now) setState(() => _now = now);
  }

  @override
  Widget build(BuildContext context) => widget.builder(_now);
}

/// Comes into sight only after [wait], by when a portrait can be made out.
class Later extends StatelessWidget {
  const Later(this.child, {super.key, this.wait = const Duration(milliseconds: 1760)});
  final Widget child;
  final Duration wait;

  static const _fade = Duration(milliseconds: 1440);

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: wait + _fade,
        curve: Interval(wait.inMilliseconds / (wait + _fade).inMilliseconds, 1, curve: Curves.easeOut),
        builder: (_, v, child) => Opacity(opacity: v, child: child),
        child: child,
      );
}

/// Comes into sight [from] some seconds on and is gone again [to] some later.
class Passing extends StatelessWidget {
  const Passing(this.child, {super.key, required this.from, required this.to});
  final Widget child;
  final double from, to;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
        tween: Tween(begin: 0.0, end: to),
        duration: Duration(milliseconds: (to * 1000).round()),
        builder: (_, t, child) => Opacity(opacity: ((t - from) / .9).clamp(0, 1) * ((to - t) / .9).clamp(0, 1).toDouble(), child: child),
        child: child,
      );
}

/// Not there at all until [wait] is over, then fades in.
class After extends StatefulWidget {
  const After(this.wait, {super.key, required this.child});
  final Duration wait;
  final Widget child;
  @override
  State<After> createState() => _AfterState();
}

class _AfterState extends State<After> {
  late final Timer _timer;
  var _over = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.wait, () => setState(() => _over = true));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 600),
        child: _over ? widget.child : const SizedBox.expand(),
      );
}

/// Reveals text letter by letter without shifting the layout.
class Typed extends StatefulWidget {
  const Typed(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;

  static Duration duration(String text) => Duration(milliseconds: 600 + text.characters.length * 32);

  @override
  State<Typed> createState() => _TypedState();
}

class _TypedState extends State<Typed> with SingleTickerProviderStateMixin {
  late final _chars = widget.text.characters.toList();
  late final _typing = AnimationController(vsync: this, duration: Typed.duration(widget.text))..forward();

  @override
  void dispose() {
    _typing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Changes(
        animation: _typing,
        read: () => (_typing.value * _chars.length).floor(),
        builder: (n) => RepaintBoundary(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: _chars.take(n).join()),
              TextSpan(text: _chars.skip(n).join(), style: const TextStyle(color: Colors.transparent)),
            ]),
            textAlign: TextAlign.center,
            style: widget.style,
          ),
        ),
      );
}

/// What one may do when a story has come to its end.
class Ending extends StatelessWidget {
  const Ending({super.key, required this.s, required this.palette, required this.preview, required this.onAgain, required this.onClose});
  final S s;
  final LovePalette palette;
  final bool preview;
  final VoidCallback onAgain, onClose;

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 72),
              child: Row(children: [
                Expanded(child: LoveButton(s.again, palette: palette, outlined: true, onTap: onAgain)),
                const SizedBox(width: 12),
                Expanded(child: LoveButton(s.close, palette: palette, outlined: true, onTap: onClose)),
              ]),
            ),
          ),
        ),
        Positioned(
          right: 12,
          bottom: 14,
          child: TextButton.icon(
            // In a preview one is there already.
            onPressed: () => preview ? Navigator.pop(context) : openBot(),
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: palette.dark.withValues(alpha: .5),
              textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
            label: Text(s.meToo),
          ),
        ),
      ]);
}

/// "N days together" caption with a running clock.
class Together extends StatefulWidget {
  const Together(this.since, {super.key, required this.s, required this.palette, this.apart = false});
  final DateTime since;

  /// The days since they parted instead.
  final bool apart;
  final S s;
  final LovePalette palette;
  @override
  State<Together> createState() => _TogetherState();
}

class _TogetherState extends State<Together> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return Column(children: [
      Text((widget.apart ? widget.s.daysApart : widget.s.daysTogether)(daysBetween(widget.since, now)), textAlign: TextAlign.center, style: serifStyle(34)),
      const SizedBox(height: 12),
      Text(widget.s.span(calendarDiff(widget.since, now)), style: TextStyle(color: widget.palette.pale, fontSize: 18)),
      const SizedBox(height: 4),
      Text('${two(now.hour)}:${two(now.minute)}:${two(now.second)}',
          style: const TextStyle(
              color: Colors.white, fontSize: 32, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()])),
    ]);
  }
}

/// "Yes" grows, "No" runs away and can never be pressed, unless there is an [onNo].
class Question extends StatefulWidget {
  const Question(this.text, {super.key, required this.s, required this.palette, required this.onYes, this.onNo});
  final String text;
  final S s;
  final LovePalette palette;
  final VoidCallback onYes;
  final VoidCallback? onNo;
  @override
  State<Question> createState() => _QuestionState();
}

class _QuestionState extends State<Question> {
  static const _w = 130.0, _h = 58.0;
  final _rnd = Random();
  Offset? _no;
  var _escapes = 0;

  /// Moves "No" away as soon as a finger or cursor comes near it.
  void _shy(Offset at, Size area, Rect no, Rect yes) {
    if (widget.onNo != null || !no.inflate(22).contains(at) || yes.contains(at)) return;
    final keepOut = yes.inflate(24);
    var best = no.topLeft;
    var bestGap = -1.0;
    for (var i = 0; i < 80; i++) {
      final next = Offset(
          12 + _rnd.nextDouble() * max(0, area.width - _w - 24), 60 + _rnd.nextDouble() * max(0, area.height - _h - 72));
      final rect = next & const Size(_w, _h);
      if (keepOut.overlaps(rect)) continue;
      final gap = (rect.center - at).distance;
      if (gap > bestGap) {
        best = next;
        bestGap = gap;
      }
      if (gap > 170 && i > 3) break; // far enough, and still unpredictable
    }
    setState(() {
      _no = best;
      _escapes++;
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final area = box.biggest;
        final p = widget.palette;
        final grow = min(1 + _escapes * .08, 1.6);
        final top = area.height * .80;
        final yesW = _w * grow, yesH = _h * grow;
        final yes = Rect.fromLTWH(_escapes == 0 ? area.width / 2 - _w - 8 : (area.width - yesW) / 2, top, yesW, yesH);
        final no = (_no ?? Offset(area.width / 2 + 8, top)) & const Size(_w, _h);
        void shy(PointerEvent e) => _shy(e.localPosition, area, no, yes);
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: shy,
          onPointerMove: shy,
          onPointerHover: shy,
          child: Stack(children: [
            Positioned(
              left: 24,
              right: 24,
              bottom: area.height - top + 28,
              child: Text(widget.text, textAlign: TextAlign.center, style: serifStyle(38, weight: 600)),
            ),
            AnimatedPositioned.fromRect(
              duration: const Duration(milliseconds: 250),
              rect: yes,
              child: LoveButton(widget.s.yes, palette: p, onTap: widget.onYes),
            ),
            AnimatedPositioned.fromRect(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              rect: no,
              // Never receives the press itself, even if caught mid-flight.
              child: IgnorePointer(ignoring: widget.onNo == null, child: LoveButton(widget.s.no, palette: p, outlined: true, onTap: widget.onNo ?? () {})),
            ),
          ]),
        );
      });
}
