import 'dart:async';

import 'package:flutter/material.dart';

import 'greeting.dart';
import 'roses.dart';
import 'word_field.dart';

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
  const InTurn({super.key, required this.count, required this.builder});
  final int count;
  final Widget Function(int i) builder;
  @override
  State<InTurn> createState() => _InTurnState();
}

class _InTurnState extends State<InTurn> {
  int _at = 0;
  late final Timer _timer = Timer.periodic(const Duration(milliseconds: 250), (timer) {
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

/// Comes into sight only once a portrait can be made out.
class Later extends StatelessWidget {
  const Later(this.child, {super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 3200),
        curve: const Interval(.55, 1, curve: Curves.easeOut),
        builder: (_, v, child) => Opacity(opacity: v, child: child),
        child: child,
      );
}

/// Counts a hundred and one roses as they open, over the length of [scene].
class RoseCount extends StatelessWidget {
  const RoseCount(this.scene, this.text, {super.key});
  final AnimationController scene;
  final String Function(int n) text;

  @override
  Widget build(BuildContext context) => Changes(
        animation: scene,
        read: () => Roses.countAt(scene.value * scene.duration!.inMilliseconds / 1000),
        // Figures as tall as capitals, or 101 would look like letters.
        builder: (n) => Text(text(n), textAlign: TextAlign.center, style: serifStyle(38, weight: 600).copyWith(fontFeatures: const [FontFeature.liningFigures()])),
      );
}

/// Corner button; the ring around the arrow shows when the story moves on by itself.
class NextButton extends StatelessWidget {
  const NextButton(this.label, {super.key, required this.palette, required this.progress, required this.onTap});
  final String label;
  final LovePalette palette;
  final Animation<double> progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(40),
          boxShadow: [BoxShadow(color: palette.accent.withValues(alpha: .4), blurRadius: 24)],
        ),
        child: Material(
          color: Color.lerp(palette.dark, palette.mid, .35)!.withValues(alpha: .9),
          shape: StadiumBorder(side: BorderSide(color: palette.pale.withValues(alpha: .35))),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 7, 7, 7),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(label, style: serifStyle(22, weight: 600)),
                const SizedBox(width: 14),
                SizedBox.square(
                  dimension: 48,
                  child: Stack(fit: StackFit.expand, children: [
                    Padding(
                      padding: const EdgeInsets.all(5),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color.lerp(palette.accent, Colors.white, .22)!, palette.accent]),
                        ),
                        child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 22),
                      ),
                    ),
                    RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: progress,
                        builder: (_, _) => CircularProgressIndicator(
                            value: progress.value, strokeWidth: 2.5, color: palette.pale, backgroundColor: palette.pale.withValues(alpha: .18)),
                      ),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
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
