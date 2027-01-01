import 'dart:math';

import 'package:flutter/material.dart';

import 'fonts.dart';
import 'greeting.dart';
import 'live.dart';
import 'phrases.dart';
import 'story_parts.dart';
import 'story_screen.dart';
import 'strings.dart';
import 'sung.dart';
import 'ui.dart';
import 'web_bridge.dart';
import 'word_field.dart';

/// The declaration of love in [g], told in the way that was chosen for it.
Widget storyOf(Greeting g, {bool preview = false, VoidCallback? onYes}) =>
    g.seasons || g.tale.isNotEmpty ? SeasonsScreen(greeting: g, preview: preview, onYes: onYes) : StoryScreen(greeting: g, preview: preview, onYes: onYes);

enum _Step { cover, year, days, letter, question, finale, closed }

/// A record out of which a land grows. Two sit there under a tree while the four
/// seasons go by, and all that is written comes in front of it: this story has
/// no other pictures. The stories of [tales] are told in the same way, each with
/// a scene and words of its own.
class SeasonsScreen extends StatefulWidget {
  const SeasonsScreen({super.key, required this.greeting, this.preview = false, this.onYes});
  final Greeting greeting;
  final bool preview;

  /// Called when the recipient answers the question.
  final VoidCallback? onYes;
  @override
  State<SeasonsScreen> createState() => _SeasonsScreenState();
}

class _SeasonsScreenState extends State<SeasonsScreen> with SingleTickerProviderStateMixin {
  Greeting get g => widget.greeting;
  late final s = S(g.lang == 'ru');
  late final _place = g.seasons ? 'seasons' : g.tale;
  late final _parts = livePlaces[_place]!.parts;

  /// A story of parting rather than of love.
  late final _apart = _place == 'knight';

  /// Whether the answer was "yes".
  var _yes = false;
  final _guide = LiveGuide();
  final _captions = Captions();
  late final FontNews _fonts;
  late final AnimationController _progress;
  var _step = _Step.cover;

  /// The part of the year: 0 before the first spring, then the seasons.
  var _part = 0;
  var _sound = true;

  /// Where it cannot be drawn, the story with the letter is told instead.
  var _missing = false;

  /// Russian comes first, as the song sings it.
  static const _tour = [1, 0, 9, 7, 36, 11, 29, 4];

  late final _steps = [
    _Step.year,
    if (g.since != null) _Step.days,
    if (g.letter.isNotEmpty) _Step.letter,
    if (g.question.isNotEmpty) _Step.question,
    _Step.finale,
  ];

  String get _letterText => '${g.name},\n${g.letter}';

  @override
  void initState() {
    super.initState();
    loadSong(_place == 'thread' ? null : _place); // it has the one that all stories share
    _fonts = FontNews(() => setState(_captions.refresh));
    _progress = AnimationController(vsync: this)
      ..addStatusListener((st) {
        if (st == AnimationStatus.completed) _next();
      });
  }

  @override
  void dispose() {
    _fonts.dispose();
    _captions.dispose();
    _progress.dispose();
    playSong(false);
    super.dispose();
  }

  void _go(_Step step) {
    setState(() {
      _step = step;
      _part = 0;
      if (step == _Step.cover) _yes = false;
    });
    _progress.stop();
    switch (step) {
      case _Step.cover:
        _guide.home();
      case _Step.year:
        _guide
          ..look()
          ..go(0);
      case _Step.days:
        _guide.look(dim: .50, text: '${daysBetween(g.since!, DateTime.now())}');
      case _Step.letter:
        _guide.look(dim: .26);
      case _Step.question:
        _guide.look(raise: .10);
      case _Step.finale:
        _guide.look(raise: .10);
        // What comes of the answer. Those who parted only meet again with a "yes".
        if (!g.seasons && (_yes || !_apart)) _guide.go(_parts.length);
      case _Step.closed:
        _guide.look(show: false);
    }
    if (step == _Step.cover || step == _Step.closed) playSong(false);
    if (step != _Step.days && step != _Step.letter) return;
    _progress.duration = step == _Step.days ? sceneTime : letterTime(_letterText);
    _progress.forward(from: 0);
  }

  void _next() => _go(_steps[min(_steps.indexOf(_step) + 1, _steps.length - 1)]);

  /// Like any story: a tap on the left goes back, anywhere else on.
  void _skip(double x) {
    final back = x < .3, last = _parts.length - 1;
    if (_step != _Step.year) {
      final to = max(0, _steps.indexOf(_step) + (back ? -1 : 1));
      _go(_steps[to]);
      if (_steps[to] == _Step.year) _turnTo(last);
    } else if (!back && _part == last) {
      _guide.end();
      _next();
    } else {
      _turnTo(max(1, _part + (back ? -1 : 1))); // the land grows only once
    }
  }

  void _turnTo(int part) {
    _guide.go(part);
    setState(() => _part = part);
  }

  void _close() {
    if (widget.preview) return Navigator.pop(context);
    _go(_Step.closed);
    closePage();
  }

  /// Keeps what is written readable in front of all those lights.
  List<Shadow> get _halo => [for (final blur in const [6.0, 14.0, 24.0]) Shadow(color: g.palette.dark, blurRadius: blur)];

  TextStyle _serif(double size) => serifStyle(size, weight: 600).copyWith(shadows: _halo);

  Widget _bottom(List<Widget> children) => Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 48),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
      );

  Widget _caption(int i) => _captions.of(context, phrases[_tour[i]], 36, g.palette.pale);

  Widget _line(String text, double from, double to) =>
      Passing(key: ValueKey(text), FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: _serif(34))), from: from, to: to);

  /// What is written while the scene goes by; the name is told by the scene itself.
  Widget _told() => AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: switch ((_place, _part)) {
          ('sands', 1) => _line(s.soughtLong, .6, 3.8),
          ('sands', 2) => _line(s.everyRoad, .6, 4.2),
          ('sands', 4) => _line(s.foundAtLast, 2, 9),
          ('thread', 0) => _line(s.everyHeart, .5, 3.4),
          ('thread', 1) => _line(s.itTangles, .4, 3.9),
          ('thread', 2) => _line(s.neverBreaks, .4, 4.2),
          ('thread', 4) => _line(s.ledToYou, 2.4, 11),
          ('knight', 1) => _line(s.sheLeft, .4, 3.1),
          ('knight', 2) => _line(s.twoTears, .6, 3.3),
          ('knight', 5) => Stack(key: const ValueKey('later'), alignment: Alignment.bottomCenter, children: [_line(s.youLeft, 1.6, 6.6), _line(s.beHappy, 6.6, 11.8)]),
          _ => const SizedBox(),
        },
      );

  /// The name below, and in the middle of the heart what is being sung.
  Widget _sung() => Stack(fit: StackFit.expand, children: [
        Align(
          alignment: const Alignment(0, -.10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 36),
            child: Sung(sungLines(s), from: _part == 0 ? 0 : _parts[_part], shadows: _dark),
          ),
        ),
        _bottom([_name]),
      ]);
  Widget get _name => FittedBox(fit: BoxFit.scaleDown, child: Text(g.name, style: _serif(50)));

  /// Darker still, for what stands among the words of the heart.
  static const _dark = [Shadow(color: Color(0xFF140003), blurRadius: 5), Shadow(color: Color(0xFF140003), blurRadius: 12), Shadow(color: Color(0xFF140003), blurRadius: 26), Shadow(color: Color(0xFF140003), blurRadius: 26)];

  /// "I love you" in two languages for every season from the chorus on.
  Widget _said() => AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        child: switch (_part) {
          0 => const SizedBox(),
          1 => Passing(key: const ValueKey('spring'), Text(s.everySeason, textAlign: TextAlign.center, style: _serif(34)), from: .8, to: 6),
          final part => InTurn(
              key: ValueKey(part),
              // The chorus begins a little after the summer does.
              each: Duration(milliseconds: part == 2 ? 1550 : 2170),
              count: part == 2 ? 4 : 3,
              builder: (i) => AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                switchInCurve: const Interval(.5, 1),
                switchOutCurve: const Interval(.5, 1),
                child: part == 2 && i == 0
                    ? const SizedBox()
                    : KeyedSubtree(key: ValueKey(i), child: _caption(part == 2 ? i - 1 : (part * 3 - 6 + i) % _tour.length)),
              ),
            ),
        },
      );

  Widget _tap(Widget child) => LayoutBuilder(
        builder: (_, box) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _skip(d.localPosition.dx / box.maxWidth),
          child: child,
        ),
      );

  Widget _content(LovePalette p) => switch (_step) {
        _Step.cover => Semantics(
            button: true,
            label: g.name,
            child: GestureDetector(
              key: const ValueKey('record'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (_sound) startSong(); // inside a tap, so browsers allow audio
                _go(_missing ? _steps[1] : _Step.year);
              },
              child: Stack(fit: StackFit.expand, children: [
                // Drawn once, all but invisibly, as the first time takes long.
                if (g.seasons) InTurn(count: _tour.length, builder: (i) => ExcludeSemantics(child: Opacity(opacity: .004, child: _bottom([_caption(i)])))),
                _bottom([
                  if (_apart) ...[Text(_missing ? g.name : s.aKnight, textAlign: TextAlign.center, style: _serif(34)), const SizedBox(height: 14)],
                  if (_place == 'yours') ...[_name, const SizedBox(height: 14)],
                  Text(switch (_place) { 'sands' => s.hourglassHint, 'knight' => s.knightHint, 'yours' => s.heartHint, 'thread' => s.threadHint, _ => s.recordHint }, textAlign: TextAlign.center, style: TextStyle(color: g.seasons ? p.pale.withValues(alpha: .85) : Colors.white, fontSize: 16, shadows: g.seasons ? null : _halo)),
                ]),
              ]),
            ),
          ),
        _Step.year => _tap(_place == 'yours' ? _sung() : _bottom([g.seasons ? _said() : _told()])),
        _Step.days => _tap(_bottom([Together(g.since!, s: s, palette: p, apart: _apart)])),
        _Step.letter => _tap(Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 72, 28, 72),
                child: SizedBox(
                  width: double.infinity,
                  child: Typed(_letterText, style: serifStyle(_letterText.length > 220 ? 23 : 29, height: 1.35).copyWith(shadows: _halo)),
                ),
              ),
            ),
          )),
        _Step.question => Question(g.question, s: s, palette: p, onNo: _apart ? _next : null, onYes: () {
            widget.onYes?.call();
            _yes = true;
            _next();
          }),
        _Step.finale => Stack(fit: StackFit.expand, children: [
            Align(
              alignment: Alignment(0, g.seasons ? .52 : .62),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(switch (_place) { 'sands' => s.ourTime, 'knight' => _yes ? s.waited : s.farewell, 'yours' => s.oneHeart, 'thread' => s.tiedForever, _ => s.finale }, style: _serif(46))),
              ),
            ),
            After(const Duration(seconds: 3), child: Ending(s: s, palette: p, preview: widget.preview, onAgain: () => _go(_Step.cover), onClose: _close)),
          ]),
        // Only seen where the browser did not let the page go.
        _Step.closed => After(
            const Duration(milliseconds: 500),
            child: Stack(fit: StackFit.expand, children: [
              Center(
                child: Padding(padding: const EdgeInsets.all(24), child: Text(s.closed, textAlign: TextAlign.center, style: serifStyle(26, color: p.pale))),
              ),
              _bottom([LoveButton(s.again, palette: p, outlined: true, onTap: () => _go(_Step.cover))]),
            ]),
          ),
      };

  @override
  Widget build(BuildContext context) {
    // That one says "I love you" throughout, which would not do here.
    if (_missing && !_apart) return StoryScreen(greeting: g, preview: widget.preview, onYes: widget.onYes);
    final p = g.palette;
    return Scaffold(
      backgroundColor: p.dark,
      body: LoveBackground(
        palette: p,
        calm: true,
        child: Stack(fit: StackFit.expand, children: [
          if (!_missing) LiveScene(
            _place,
            greeting: g,
            guide: _guide,
            news: LiveNews(
              onPart: (part) {
                if (_step == _Step.year) setState(() => _part = part);
              },
              onOver: () {
                if (_step == _Step.year) _next();
              },
              onMissing: () => setState(() => _missing = true),
            ),
          ),
          SafeArea(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [
                // The same keyed wrapper for both, or a leaving scene would lose its state.
                for (final w in [...previous, ?current]) IgnorePointer(key: w.key, ignoring: w != current, child: w),
              ]),
              child: KeyedSubtree(key: ValueKey(_step), child: _content(p)),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 17, 8, 0),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (widget.preview)
                  IconButton(tooltip: s.back, color: p.pale, icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(context)),
                const Spacer(),
                IconButton(
                  tooltip: s.sound,
                  color: p.pale,
                  icon: Icon(_sound ? Icons.volume_up_outlined : Icons.volume_off_outlined),
                  onPressed: () {
                    setState(() => _sound = !_sound);
                    playSong(_sound && _step != _Step.closed && _step != _Step.cover);
                  },
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
