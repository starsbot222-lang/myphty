import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'fonts.dart';
import 'greeting.dart';
import 'paris.dart';
import 'phrases.dart';
import 'rose.dart';
import 'story_parts.dart';
import 'strings.dart';
import 'ui.dart';
import 'voyage.dart';
import 'web_bridge.dart';
import 'word_field.dart';

enum _Step { cover, heart, voyage, paris, name, portrait, days, letter, flowers, roses, question, rose, finale, closing, closed }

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

  /// Phrases named under the heart, or one with every planet. Russian comes first: the song sings it
  /// just as the heart appears.
  static const _heartTour = [1, 0, 9, 7, 36, 11, 29, 4];

  /// Scenes that play one after another, in order.
  List<_Step> get _scenes => [
    _inParis ? _Step.paris : g.space ? _Step.voyage : _Step.heart,
    if (!_inParis) _Step.name, // it has been told there
    if (g.portrait.isNotEmpty) _Step.portrait,
    if (g.since != null) _Step.days,
    if (g.letter.isNotEmpty) _Step.letter,
    if (g.bouquet.isNotEmpty) _Step.flowers,
    if (g.roses.isNotEmpty) _Step.roses,
    if (g.question.isNotEmpty) _Step.question,
  ];
  /// Off where the scene in Paris cannot be shown: the story then begins with the letter.
  late var _inParis = g.paris;
  final _guide = ParisGuide();
  var _part = ParisPart.flight;

  /// Whether the words have been needed yet. They take a while to be laid out.
  late var _worded = !g.paris;

  late final AnimationController _progress;
  var _step = _Step.cover;
  int? _picked;

  /// The planet that one skips to.
  int? _hop;
  var _sound = true;

  /// Listened to rather than set, as rebuilding all of the screen would hold up
  /// the first moments after the press.
  final _unsealed = ValueNotifier(false);

  final _captions = Captions();

  /// From when the words have made way for the rose.
  var _dark = false;
  Timer? _darken;

  late final FontNews _fonts;

  @override
  void initState() {
    super.initState();
    loadSong();
    _fonts = FontNews(_layLines);
    _progress = AnimationController(vsync: this)
      ..addStatusListener((st) {
        if (st != AnimationStatus.completed) return;
        _hop = null;
        // Only at the next planet.
        if (_progress.value < 1) {
          _progress.forward();
        } else if (_step != _Step.question) {
          _next(); // the question waits for an answer
        }
      });
  }

  @override
  void dispose() {
    _fonts.dispose();
    _captions.dispose();
    _unsealed.dispose();
    _progress.dispose();
    _darken?.cancel();
    playSong(false);
    super.dispose();
  }

  /// Again, once the font for some script has arrived.
  void _layLines() => setState(_captions.refresh);

  void _go(_Step step) {
    // Only then, as the cover is still there for a moment while it fades out.
    if (step == _Step.cover) _unsealed.value = false;
    setState(() {
      _step = step;
      _part = ParisPart.flight;
      _worded |= !_abroad;
      _picked = _hop = null;
      _dark = const {_Step.finale, _Step.closing, _Step.closed}.contains(step);
    });
    _progress.stop();
    _darken?.cancel();
    if (step == _Step.rose) _darken = Timer(const Duration(milliseconds: 1400), () => setState(() => _dark = true));
    // While the letter types itself out, or else in the last scene, nobody sees
    // the picture halt for a moment.
    if (step == _Step.letter || step == _scenes.last) prepareRose(g.palette, g.name);
    if (step == _Step.cover || step == _Step.closed) playSong(false);
    if (_inParis) _setOut(step);
    if (!_scenes.contains(step) || step == _Step.paris) return;
    _progress.duration = switch (step) {
      _Step.heart => heartTime,
      _Step.voyage => voyageTime,
      _Step.letter => letterTime(_letterText),
      _Step.question => const Duration(milliseconds: 600), // it waits for an answer
      _ => sceneTime,
    };
    _progress.forward(from: 0);
  }

  /// Whether what one sees is Paris, or something in front of it.
  bool get _abroad => _inParis && const {_Step.cover, _Step.paris, _Step.days, _Step.letter, _Step.question, _Step.rose}.contains(_step);

  /// Has the scene in Paris look as it should behind [step].
  void _setOut(_Step step) {
    switch (step) {
      case _Step.cover:
        _guide.home();
      case _Step.paris:
        _guide
          ..look()
          ..go(ParisPart.flight);
      case _Step.days:
        _guide.look(dim: .34, text: '${daysBetween(g.since!, DateTime.now())}');
      case _Step.letter:
        _guide.look(dim: .24);
      case _Step.question || _Step.rose:
        _guide.look(raise: .16);
      default:
        _guide.look(show: false);
    }
  }

  /// On to another part of it, as far as there is one.
  void _skipPart(double x) {
    final to = _part.index + (x < .3 ? -1 : 1);
    if (to >= ParisPart.values.length) {
      _guide.end();
      return _next();
    }
    final part = ParisPart.values[max(1, to)]; // not through the glass once more
    _guide.go(part);
    setState(() => _part = part);
  }

  void _next() {
    final i = _scenes.indexOf(_step) + 1;
    _go(i < _scenes.length ? _scenes[i] : _Step.rose);
  }

  void _closed() {
    if (widget.preview) return Navigator.pop(context);
    _go(_Step.closed);
    closePage();
  }

  /// Reading a word pauses the story.
  void _look(int? phrase) {
    setState(() => _picked = phrase);
    if (_step != _Step.heart) return;
    phrase == null ? _progress.forward() : _progress.stop();
  }

  void _skipFrom(double x) => x < .3 ? _previous() : _next();

  void _previous() {
    _go(_scenes[max(0, _scenes.indexOf(_step) - 1)]);
    if (_step == _Step.voyage) _progress.forward(from: _flown(voyageWorlds.length - 1)); // not all the way again
    if (_step == _Step.paris) {
      _guide.go(ParisPart.balloon);
      setState(() => _part = ParisPart.balloon);
    }
  }

  /// How much of the flight is over when a planet has been reached.
  static double _flown(int planet) => (reachedAt(planet) + .6) * 1000 / voyageTime.inMilliseconds;
  double get _seconds => _progress.value * voyageTime.inMilliseconds / 1000;

  /// On to the next planet, or back to the one before.
  void _skipPlanet(double x) {
    final to = (_hop ?? worldAt(_seconds + .6)) + (x < .3 ? -1 : 1);
    if (to >= voyageWorlds.length) return _next();
    _progress.animateTo(_flown(_hop = max(0, to)), duration: const Duration(milliseconds: 750), curve: Curves.easeInOut);
  }

  /// Which planet to say something at, or -1 in between.
  int _atPlanet() {
    final t = _seconds, i = worldAt(t), u = t - reachedAt(i);
    final home = i == voyageWorlds.length - 1;
    return u < (i == 0 ? 1.2 : .1) || u > (home ? 4.7 : 2.25) ? -1 : i;
  }

  String get _letterText => '${g.name},\n${g.letter}';

  FieldShape get _shape => switch (_step) {
        _Step.cover => g.space ? FieldShape.space : FieldShape.envelope,
        _Step.voyage => FieldShape.space,
        _Step.letter || _Step.rose || _Step.finale || _Step.closing || _Step.closed => FieldShape.flight,
        _Step.name || _Step.days => FieldShape.text,
        _Step.portrait => FieldShape.portrait,
        _Step.flowers => FieldShape.bouquet,
        _Step.roses => FieldShape.roses,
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
        space: g.space && (_step == _Step.cover || _step == _Step.voyage),
        // Dark behind words that have to be made out by themselves.
        calm: const {_Step.cover, _Step.name, _Step.portrait, _Step.days, _Step.flowers, _Step.roses}.contains(_step),
        child: Stack(fit: StackFit.expand, children: [
          if (_worded)
            Offstage(
              offstage: _dark || _abroad,
              child: TickerMode(
                enabled: !_dark && !_abroad,
                child: WordField(
                  palette: p,
                  name: g.name,
                  text: _step == _Step.days ? '${daysBetween(g.since!, DateTime.now())}' : g.name,
                  shape: _shape,
                  bouquet: g.bouquet,
                  roses: g.roses,
                  portrait: g.portrait,
                  tour: _step == _Step.voyage ? _progress : null,
                  petals: _step == _Step.flowers || _step == _Step.question,
                  dim: _step == _Step.letter ? .14 : 1,
                  center: Alignment(0, tight ? -.3 : _step == _Step.question ? -.38 : -.16),
                  scale: tight ? .75 : 1.05,
                  onFocus: _step == _Step.heart ? _look : null,
                  onMiss: _step == _Step.heart ? _skipFrom : null,
                  sealLabel: g.space ? s.galaxyHint : s.open,
                  onSeal: () {
                    if (_sound) startSong(); // inside a tap, so browsers allow audio
                    _unsealed.value = true;
                  },
                  onOpened: () => _go(_scenes.first),
                ),
            ),
          ),
          if (_inParis && !_dark)
            ParisScene(
              greeting: g,
              guide: _guide,
              news: ParisNews(
                onPart: (part) {
                  if (_step == _Step.paris) setState(() => _part = part);
                },
                onOver: () {
                  if (_step == _Step.paris) _next();
                },
                onMissing: () {
                  setState(() {
                    _inParis = false;
                    _worded = true;
                  });
                  if (_step == _Step.paris) _next();
                },
              ),
            ),
          IgnorePointer(
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 700),
              opacity: _dark ? 1 : 0,
              child: const ColoredBox(color: Colors.black),
            ),
          ),
          if (const {_Step.rose, _Step.finale, _Step.closing}.contains(_step))
            Rose(onDone: () => _go(_Step.finale), closing: _step == _Step.closing, onClosed: _closed),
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
                    playSong(_sound && _step != _Step.closed && (_step != _Step.cover || _unsealed.value));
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
  Widget _phraseTour(List<int> tour, double size) => _changing(() {
        // Nothing until the heart has gathered.
        final length = _progress.duration!.inMilliseconds, wait = gatherTime.inMilliseconds - 150;
        final at = (_progress.value * length - wait) / (length - wait);
        return at < 0 ? -1 : tour[min((at * tour.length).floor(), tour.length - 1)];
      }, (i) => _caption(i, size));

  /// Shows one thing after another as the scene goes on, and nothing at -1.
  Widget _changing(int Function() read, Widget Function(int) show) => Changes(
        animation: _progress,
        read: read,
        builder: (i) => AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          // One fades out before the next fades in, or they would blur together.
          switchInCurve: const Interval(.5, 1),
          switchOutCurve: const Interval(.5, 1),
          transitionBuilder: (child, a) =>
              FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .85, end: 1.0).animate(a), child: child)),
          child: i < 0 ? null : KeyedSubtree(key: ValueKey(i), child: show(i)),
        ),
      );

  /// What is said in Paris: as few words as will do, and none about the ring.
  Widget _said() => AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        child: switch (_part) {
          ParisPart.flight => Passing(
              key: const ValueKey('there'),
              Text(s.toParis, textAlign: TextAlign.center, style: serifStyle(36, weight: 600).copyWith(shadows: _halo)),
              from: 1.6,
              to: 5.2),
          ParisPart.couple || ParisPart.ring => const SizedBox(),
          // In many languages, as the song says it at that moment.
          ParisPart.name => _inTurn(const Duration(milliseconds: 1850), 0, 4),
          ParisPart.balloon => _inTurn(const Duration(milliseconds: 2700), 4, 8),
        },
      );

  Widget _inTurn(Duration each, int from, int to) => InTurn(
        key: ValueKey(from),
        each: each,
        count: to - from,
        builder: (i) => AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          switchInCurve: const Interval(.5, 1),
          switchOutCurve: const Interval(.5, 1),
          child: KeyedSubtree(key: ValueKey(i), child: _caption(_heartTour[from + i], 34)),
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
  Widget _warmUp() => InTurn(
        count: _heartTour.length,
        builder: (i) => ExcludeSemantics(child: Opacity(opacity: .004, child: _bottom([_caption(_heartTour[i], 38)]))),
      );

  Widget _caption(int i, double size) => _captions.of(context, phrases[i], size, g.palette.pale);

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
      case _Step.cover when _inParis:
        return Semantics(
          button: true,
          label: g.name,
          child: GestureDetector(
            key: const ValueKey('seal'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (_sound) startSong(); // inside a tap, so browsers allow audio
              _unsealed.value = true;
              _go(_Step.paris);
            },
            child: Stack(fit: StackFit.expand, children: [
              _warmUp(),
              _bottom([Text(s.globeHint, textAlign: TextAlign.center, style: TextStyle(color: p.pale.withValues(alpha: .85), fontSize: 16))]),
            ]),
          ),
        );
      case _Step.paris:
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _skipPart(d.localPosition.dx / MediaQuery.sizeOf(context).width),
          child: _bottom([_said(), const SizedBox(height: 20)]),
        );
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
                child: Text(g.space ? s.galaxyHint : s.sealHint,
                    textAlign: TextAlign.center, style: TextStyle(color: p.pale.withValues(alpha: .75), fontSize: 15)),
              ),
            ]),
            if (unsealed && g.space)
              _bottom([
                Passing(Text(s.searched, textAlign: TextAlign.center, style: serifStyle(38, weight: 600).copyWith(shadows: _halo)), from: 1, to: 8),
                const SizedBox(height: 60),
              ]),
          ])),
        );
      case _Step.voyage:
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _skipPlanet(d.localPosition.dx / MediaQuery.sizeOf(context).width),
          child: _bottom([
            _changing(
                _atPlanet,
                (i) => i < _heartTour.length
                    ? _caption(_heartTour[i], 38)
                    : Text(s.found, textAlign: TextAlign.center, style: serifStyle(40, weight: 600).copyWith(shadows: _halo))),
            const SizedBox(height: 36),
          ]),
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
      case _Step.portrait:
        return _tapToSkip(_bottom([
          Later(Text(s.onlyYou, textAlign: TextAlign.center, style: serifStyle(34))),
          const SizedBox(height: 40),
        ]));
      case _Step.days:
        return _tapToSkip(_bottom([_Together(g.since!, s: s, palette: p), const SizedBox(height: 40)]));
      case _Step.letter:
        return _tapToSkip(Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(28, 72, 28, 72),
              child: SizedBox(
                width: double.infinity,
                child: Typed(_letterText, style: serifStyle(_letterText.length > 220 ? 23 : 29, height: 1.35)),
              ),
            ),
          ),
        ));
      case _Step.flowers:
        return _tapToSkip(_bottom([
          Text(s.flowersFor(g.bouquet.length), textAlign: TextAlign.center, style: serifStyle(38, weight: 600)),
          const SizedBox(height: 44),
        ]));
      case _Step.roses:
        return _tapToSkip(_bottom([
          Text(s.rosesFor(), textAlign: TextAlign.center, style: serifStyle(38, weight: 600)),
          const SizedBox(height: 44),
        ]));
      case _Step.question:
        return _Question(g.question, s: s, palette: p, onYes: () {
          widget.onYes?.call();
          _next();
        });
      case _Step.rose || _Step.closing:
        return const SizedBox();
      case _Step.finale:
        // Among the petals, until one closes it.
        return Stack(fit: StackFit.expand, children: [
          Center(
            child: DecoratedBox(
              // Dark behind the words, or they would be lost among those of the petals.
              decoration: const BoxDecoration(
                gradient: RadialGradient(colors: [Color(0xC0000000), Color(0x90000000), Color(0x00000000)], stops: [0, .45, 1]),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 150),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(s.finale, style: serifStyle(50, weight: 600))),
              ),
            ),
          ),
          After(
            const Duration(seconds: 3),
            child: Stack(fit: StackFit.expand, children: [
              _bottom([
                Row(children: [
                  Expanded(child: LoveButton(s.again, palette: p, outlined: true, onTap: () => _go(_Step.cover))),
                  const SizedBox(width: 12),
                  Expanded(child: LoveButton(s.close, palette: p, outlined: true, onTap: () => _go(_Step.closing))),
                ]),
                const SizedBox(height: 44),
              ]),
              Positioned(
                right: 12,
                bottom: 14,
                child: TextButton.icon(
                  // In a preview one is there already.
                  onPressed: () => widget.preview ? Navigator.pop(context) : openBot(),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: p.dark.withValues(alpha: .5),
                    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: Text(s.meToo),
                ),
              ),
            ]),
          ),
        ]);
      case _Step.closed:
        // Only seen where the browser did not let the page go.
        return After(
          const Duration(milliseconds: 500),
          child: Stack(fit: StackFit.expand, children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(s.closed, textAlign: TextAlign.center, style: serifStyle(26, color: p.pale)),
              ),
            ),
            _bottom([LoveButton(s.again, palette: p, outlined: true, onTap: () => _go(_Step.cover))]),
          ]),
        );
    }
  }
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
