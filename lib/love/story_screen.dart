import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'greeting.dart';
import 'phrases.dart';
import 'rose.dart';
import 'strings.dart';
import 'ui.dart';
import 'web_bridge.dart';
import 'word_field.dart';

enum _Step { cover, heart, name, days, letter, question, rose, finale }

/// What the recipient sees: a story that plays itself, scene by scene.
class StoryScreen extends StatefulWidget {
  const StoryScreen({super.key, required this.greeting, this.preview = false, this.onYes});
  final Greeting greeting;
  final bool preview;

  /// Called when the recipient answers the question.
  final VoidCallback? onYes;
  @override
  State<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends State<StoryScreen> with SingleTickerProviderStateMixin {
  Greeting get g => widget.greeting;
  late final s = S(g.lang == 'ru');

  /// Phrases named under the heart. Russian comes first: the song sings it
  /// just as the heart appears.
  static const _heartTour = [1, 0, 9, 7, 36, 11, 29, 4];

  /// Scenes that play one after another, in order.
  late final _scenes = [
    _Step.heart,
    _Step.name,
    if (g.since != null) _Step.days,
    if (g.letter.isNotEmpty) _Step.letter,
    if (g.question.isNotEmpty) _Step.question,
  ];
  late final AnimationController _progress;
  var _step = _Step.cover;
  int? _picked;
  var _sound = true;

  /// Listened to rather than set, as rebuilding all of the screen would hold up
  /// the first moments after the press.
  final _unsealed = ValueNotifier(false);

  /// The captions, laid out only once: some scripts take so long that the heart
  /// would stumble.
  final _lines = <String, TextPainter>{};

  /// Whether the words have made way for the rose.
  var _dark = false;
  Timer? _darken;

  @override
  void initState() {
    super.initState();
    loadSong();
    PaintingBinding.instance.systemFonts.addListener(_layLines);
    _progress = AnimationController(vsync: this)
      ..addStatusListener((st) {
        // Only the question waits for an answer.
        if (st == AnimationStatus.completed && _step != _Step.question) _next();
      });
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_layLines);
    for (final line in _lines.values) {
      line.dispose();
    }
    _unsealed.dispose();
    _progress.dispose();
    _darken?.cancel();
    playSong(false);
    super.dispose();
  }

  /// Again, once the font for some script has arrived.
  void _layLines() {
    for (final line in _lines.values) {
      line
        ..markNeedsLayout()
        ..layout();
    }
    setState(() {});
  }

  void _go(_Step step) {
    // Only then, as the cover is still there for a moment while it fades out.
    if (step == _Step.cover) _unsealed.value = false;
    setState(() {
      _step = step;
      _picked = null;
      _dark = step == _Step.finale;
    });
    _progress.stop();
    _darken?.cancel();
    if (step == _Step.rose) _darken = Timer(const Duration(milliseconds: 1400), () => setState(() => _dark = true));
    // While the letter types itself out, or else in the last scene, nobody sees
    // the picture halt for a moment.
    if (step == _Step.letter || step == _scenes.last) prepareRose(g.palette, g.name);
    if (step == _Step.cover) playSong(false);
    if (!_scenes.contains(step)) return;
    _progress.duration = switch (step) {
      _Step.heart => const Duration(milliseconds: 11000),
      _Step.name => const Duration(milliseconds: 7000),
      _Step.days => const Duration(milliseconds: 9000),
      // Time to write it out, then to read it.
      _Step.letter => _Typed.duration(_letterText) + Duration(milliseconds: 3000 + _letterText.length * 35),
      _ => const Duration(milliseconds: 600),
    };
    _progress.forward(from: 0);
  }

  void _next() {
    final i = _scenes.indexOf(_step) + 1;
    _go(i < _scenes.length ? _scenes[i] : _Step.rose);
  }

  /// Reading a word pauses the story.
  void _look(int? phrase) {
    setState(() => _picked = phrase);
    if (_step != _Step.heart) return;
    phrase == null ? _progress.forward() : _progress.stop();
  }

  void _skipFrom(double x) => x < .3 ? _previous() : _next();

  void _previous() => _go(_scenes[max(0, _scenes.indexOf(_step) - 1)]);

  String get _letterText => '${g.name},\n${g.letter}';

  FieldShape get _shape => switch (_step) {
        _Step.cover => FieldShape.envelope,
        _Step.letter || _Step.rose || _Step.finale => FieldShape.flight,
        _Step.name || _Step.days => FieldShape.text,
        _ => FieldShape.heart,
      };

  @override
  Widget build(BuildContext context) {
    final p = g.palette;
    // On wide screens the heart is limited by height and has to leave room for the text below.
    final size = MediaQuery.sizeOf(context);
    final tight = size.width * .40 > size.height * .30 && _step == _Step.question;
    return Scaffold(
      backgroundColor: p.dark,
      body: LoveBackground(
        palette: p,
        // Dark behind words that have to be made out by themselves.
        calm: _step == _Step.cover || _step == _Step.name || _step == _Step.days,
        child: Stack(fit: StackFit.expand, children: [
          Offstage(
            offstage: _dark,
            child: TickerMode(
              enabled: !_dark,
              child: WordField(
                palette: p,
                name: g.name,
                text: _step == _Step.days ? '${daysBetween(g.since!, DateTime.now())}' : g.name,
                shape: _shape,
                dim: _step == _Step.letter ? .14 : 1,
                center: Alignment(0, tight ? -.3 : _step == _Step.question ? -.38 : -.16),
                scale: tight ? .75 : 1.05,
                onFocus: _step == _Step.heart ? _look : null,
                onMiss: _step == _Step.heart ? _skipFrom : null,
                sealLabel: s.open,
                onSeal: () {
                  if (_sound) startSong(); // inside a tap, so browsers allow audio
                  _unsealed.value = true;
                },
                onOpened: () => _go(_Step.heart),
              ),
            ),
          ),
          IgnorePointer(
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 700),
              opacity: _dark ? 1 : 0,
              child: const ColoredBox(color: Colors.black),
            ),
          ),
          if (_step == _Step.rose) Rose(onDone: () => _go(_Step.finale)),
          SafeArea(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [
                // The same keyed wrapper for both, or a leaving scene would lose its
                // state and, say, type its letter all over again.
                for (final w in [...previous, ?current]) IgnorePointer(key: w.key, ignoring: w != current, child: w),
              ]),
              child: KeyedSubtree(key: ValueKey(_step), child: _content(p)),
            ),
          ),
          SafeArea(
            child: Column(children: [
              const SizedBox(height: 17),
              Row(children: [
                const SizedBox(width: 8),
                if (widget.preview)
                  IconButton(tooltip: s.back, color: p.pale, icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(context)),
                const Spacer(),
                IconButton(
                  tooltip: s.sound,
                  color: p.pale,
                  icon: Icon(_sound ? Icons.volume_up_outlined : Icons.volume_off_outlined),
                  onPressed: () {
                    setState(() => _sound = !_sound);
                    playSong(_sound && (_step != _Step.cover || _unsealed.value));
                  },
                ),
                const SizedBox(width: 8),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  /// Like any story: tap the left side to go back, the rest to skip ahead.
  Widget _tapToSkip(Widget child) => LayoutBuilder(
        builder: (_, box) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _skipFrom(d.localPosition.dx / box.maxWidth),
          child: child,
        ),
      );

  /// Cycles through [tour] over the length of the scene.
  Widget _phraseTour(List<int> tour, double size) => _Changes(
        animation: _progress,
        read: () {
          // Nothing until the heart has gathered.
          final length = _progress.duration!.inMilliseconds, wait = gatherTime.inMilliseconds - 150;
          final at = (_progress.value * length - wait) / (length - wait);
          return at < 0 ? -1 : tour[min((at * tour.length).floor(), tour.length - 1)];
        },
        builder: (i) => AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          // One fades out before the next fades in, or they would blur together.
          switchInCurve: const Interval(.5, 1),
          switchOutCurve: const Interval(.5, 1),
          transitionBuilder: (child, a) =>
              FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .85, end: 1.0).animate(a), child: child)),
          child: i < 0 ? null : KeyedSubtree(key: ValueKey(i), child: _caption(i, size)),
        ),
      );

  Widget _bottom(List<Widget> children) => Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            reverse: true,
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
      );

  /// Draws each caption once, all but invisibly, while the letter waits. The
  /// first time takes long enough to make the heart stumble on its cue.
  Widget _warmUp() => _InTurn(
        count: _heartTour.length,
        builder: (i) => ExcludeSemantics(child: Opacity(opacity: .004, child: _bottom([_caption(_heartTour[i], 38)]))),
      );

  Widget _caption(int i, double size) => Column(mainAxisSize: MainAxisSize.min, children: [
        FittedBox(fit: BoxFit.scaleDown, child: _line(phrases[i].$1, phraseStyle(phrases[i].$1, size))),
        const SizedBox(height: 6),
        _line(phrases[i].$2, TextStyle(color: g.palette.pale, fontSize: 16)),
      ]);

  Widget _line(String text, TextStyle style) {
    final line = _lines[text] ??= TextPainter(
        text: TextSpan(text: text, style: Theme.of(context).textTheme.bodyMedium!.merge(style)),
        textDirection: TextDirection.ltr,
        maxLines: 1)
      ..layout();
    return Semantics(label: text, child: CustomPaint(size: line.size, painter: _LinePainter(line)));
  }

  /// Shown only while the camera is at a word.
  Widget _hint(TextStyle style) => Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(56, 28, 56, 0),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: _picked == null
                ? null
                : Text(s.tapBack, textAlign: TextAlign.center, style: style.copyWith(shadows: _halo)),
          ),
        ),
      );

  /// Keeps small text readable on top of the flying words.
  List<Shadow> get _halo => [for (final blur in const [6.0, 14.0, 24.0]) Shadow(color: g.palette.dark, blurRadius: blur)];

  /// Names the language of the word the camera is looking at.
  Widget _language() => Align(
        key: const ValueKey('language'),
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: Text(_picked! < phrases.length ? phrases[_picked!].$2 : s.myLove,
            style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w600, shadows: _halo)),
      );

  Widget _content(LovePalette p) {
    final small = TextStyle(color: p.pale, fontSize: 17);
    switch (_step) {
      case _Step.cover:
        // The envelope itself is part of the word field behind this.
        return IgnorePointer(
          child: ValueListenableBuilder(valueListenable: _unsealed, builder: (_, unsealed, _) => Stack(fit: StackFit.expand, children: [
            if (!unsealed) _warmUp(),
            _bottom([
              // Makes way for the book.
              AnimatedOpacity(
                duration: const Duration(milliseconds: 2600),
                curve: const Interval(.6, 1),
                opacity: unsealed ? 0 : 1,
                child: Text(g.name, textAlign: TextAlign.center, style: serifStyle(44, weight: 600)),
              ),
              const SizedBox(height: 14),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 300),
                opacity: unsealed ? 0 : 1,
                child: Text(s.sealHint,
                    textAlign: TextAlign.center, style: TextStyle(color: p.pale.withValues(alpha: .75), fontSize: 15)),
              ),
            ]),
          ])),
        );
      case _Step.heart:
        // Lets taps through to the words behind it.
        return IgnorePointer(
          child: Stack(children: [
            _hint(small),
            _bottom([
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                child: _picked == null ? _phraseTour(_heartTour, 38) : _language(),
              ),
              const SizedBox(height: 36),
            ]),
          ]),
        );
      case _Step.name:
        return _tapToSkip(_bottom([
          Text(s.myLove, textAlign: TextAlign.center, style: serifStyle(34)),
          const SizedBox(height: 40),
        ]));
      case _Step.days:
        return _tapToSkip(_bottom([_Together(g.since!, s: s, palette: p), const SizedBox(height: 40)]));
      case _Step.letter:
        return Stack(children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 72, 28, 112),
                child: SizedBox(
                  width: double.infinity,
                  child: _Typed(_letterText, style: serifStyle(_letterText.length > 220 ? 23 : 29, height: 1.35)),
                ),
              ),
            ),
          ),
          Positioned(right: 20, bottom: 24, child: _NextButton(s.next, palette: p, progress: _progress, onTap: _next)),
        ]);
      case _Step.question:
        return _Question(g.question, s: s, palette: p, onYes: () {
          widget.onYes?.call();
          _next();
        });
      case _Step.rose:
        return const SizedBox();
      case _Step.finale:
        // The screen has closed; this is written on the dark that is left.
        return Stack(fit: StackFit.expand, children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(s.finale, style: serifStyle(46, weight: 600))),
            ),
          ),
          _bottom([LoveButton(s.again, palette: p, outlined: true, onTap: () => _go(_Step.cover))]),
        ]);
    }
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
class _InTurn extends StatefulWidget {
  const _InTurn({required this.count, required this.builder});
  final int count;
  final Widget Function(int i) builder;
  @override
  State<_InTurn> createState() => _InTurnState();
}

class _InTurnState extends State<_InTurn> {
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
class _Changes extends StatefulWidget {
  const _Changes({required this.animation, required this.read, required this.builder});
  final Animation<double> animation;
  final int Function() read;
  final Widget Function(int) builder;
  @override
  State<_Changes> createState() => _ChangesState();
}

class _ChangesState extends State<_Changes> {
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

/// Corner button; the ring around the arrow shows when the story moves on by itself.
class _NextButton extends StatelessWidget {
  const _NextButton(this.label, {required this.palette, required this.progress, required this.onTap});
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

/// "N days together" caption with a running clock.
class _Together extends StatefulWidget {
  const _Together(this.since, {required this.s, required this.palette});
  final DateTime since;
  final S s;
  final LovePalette palette;
  @override
  State<_Together> createState() => _TogetherState();
}

class _TogetherState extends State<_Together> {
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
      Text(widget.s.daysTogether(daysBetween(widget.since, now)), textAlign: TextAlign.center, style: serifStyle(34)),
      const SizedBox(height: 12),
      Text(widget.s.span(calendarDiff(widget.since, now)), style: TextStyle(color: widget.palette.pale, fontSize: 18)),
      const SizedBox(height: 4),
      Text('${two(now.hour)}:${two(now.minute)}:${two(now.second)}',
          style: const TextStyle(
              color: Colors.white, fontSize: 32, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()])),
    ]);
  }
}

/// Reveals text letter by letter without shifting the layout.
class _Typed extends StatefulWidget {
  const _Typed(this.text, {required this.style});
  final String text;
  final TextStyle style;

  static Duration duration(String text) => Duration(milliseconds: 600 + text.characters.length * 32);

  @override
  State<_Typed> createState() => _TypedState();
}

class _TypedState extends State<_Typed> with SingleTickerProviderStateMixin {
  late final _chars = widget.text.characters.toList();
  late final _typing = AnimationController(vsync: this, duration: _Typed.duration(widget.text))..forward();

  @override
  void dispose() {
    _typing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Changes(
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

/// "Yes" grows, "No" runs away and can never be pressed.
class _Question extends StatefulWidget {
  const _Question(this.text, {required this.s, required this.palette, required this.onYes});
  final String text;
  final S s;
  final LovePalette palette;
  final VoidCallback onYes;
  @override
  State<_Question> createState() => _QuestionState();
}

class _QuestionState extends State<_Question> {
  static const _w = 130.0, _h = 58.0;
  final _rnd = Random();
  Offset? _no;
  var _escapes = 0;

  /// Moves "No" away as soon as a finger or cursor comes near it.
  void _shy(Offset at, Size area, Rect no, Rect yes) {
    if (!no.inflate(22).contains(at) || yes.contains(at)) return;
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
              child: IgnorePointer(child: LoveButton(widget.s.no, palette: p, outlined: true, onTap: () {})),
            ),
          ]),
        );
      });
}
