import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'greeting.dart';
import 'party_bridge.dart';
import 'party_strings.dart';
import 'story_parts.dart';
import 'strings.dart';
import 'ui.dart';
import 'word_field.dart';

enum _Step { gift, cake, name, age, letter, wish, finale }

/// A birthday: a present to open, a cake with candles to blow out, and a wish.
class BirthdayScreen extends StatefulWidget {
  const BirthdayScreen({super.key, required this.greeting, this.preview = false, this.onWish});
  final Greeting greeting;
  final bool preview;

  /// Called with what the recipient wished for, or with nothing if they would
  /// rather not tell.
  final ValueChanged<String>? onWish;
  @override
  State<BirthdayScreen> createState() => _BirthdayScreenState();
}

/// How the microphone is doing.
enum _Ear { off, asking, on, refused }

class _BirthdayScreenState extends State<BirthdayScreen> with TickerProviderStateMixin {
  Greeting get g => widget.greeting;
  late final s = S(g.lang == 'ru');
  late final t = PartyS(g.lang == 'ru', g.whom);
  late final _age = g.since == null ? 0 : ageTurned(g.since!, DateTime.now());

  /// Languages named under the name.
  late final _tour = [s.ru ? 1 : 0, 9, 7, 13, 11, 35, 2, s.ru ? 0 : 1];

  late final _scenes = [
    _Step.name,
    if (_age > 0) _Step.age,
    if (g.letter.isNotEmpty) _Step.letter,
  ];
  late final AnimationController _progress;
  var _step = _Step.gift;
  var _sound = true, _opened = false;
  final _captions = Captions();
  final _wish = TextEditingController();

  final _wind = ValueNotifier(0.0);
  late final Ticker _hearing = createTicker((_) => _wind.value = breath());
  var _ear = _Ear.off;

  /// The candles are lit a moment after the cake has gathered.
  var _lit = false;
  Timer? _lighting;

  @override
  void initState() {
    super.initState();
    loadParty();
    PaintingBinding.instance.systemFonts.addListener(_layLines);
    _progress = AnimationController(vsync: this)
      ..addStatusListener((st) {
        if (st == AnimationStatus.completed) _next();
      });
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_layLines);
    _lighting?.cancel();
    _deafen();
    _hearing.dispose();
    _wind.dispose();
    _captions.dispose();
    _wish.dispose();
    _progress.dispose();
    playParty(false);
    super.dispose();
  }

  /// Again, once the font for some script has arrived.
  void _layLines() => setState(_captions.refresh);

  void _go(_Step step) {
    _progress.stop();
    _lighting?.cancel();
    setState(() {
      _step = step;
      if (step == _Step.gift) _opened = false;
      if (step == _Step.cake) _lit = false;
    });
    if (step == _Step.cake) _lighting = Timer(const Duration(milliseconds: 3300), () => setState(() => _lit = true));
    if (step == _Step.gift) {
      playParty(false);
      cheerParty(false);
    }
    if (!_scenes.contains(step)) return;
    _progress.duration = switch (step) {
      _Step.name => const Duration(milliseconds: 13000),
      _Step.age => const Duration(milliseconds: 9000),
      // Time to write it out, then to read it.
      _ => Typed.duration(_letterText) + Duration(milliseconds: 3000 + _letterText.length * 35),
    };
    _progress.forward(from: 0);
  }

  void _next() {
    final i = _scenes.indexOf(_step) + 1;
    _go(i < _scenes.length ? _scenes[i] : _Step.wish);
  }

  void _skipFrom(double x) => x < .3 ? _go(_scenes[max(0, _scenes.indexOf(_step) - 1)]) : _next();

  Future<void> _listen() async {
    if (_ear == _Ear.asking || _ear == _Ear.on) return;
    setState(() => _ear = _Ear.asking);
    final heard = await listen();
    // The candles may have been put out by hand while the browser was asking.
    if (!mounted || _step != _Step.cake) return stopListening();
    setState(() => _ear = heard ? _Ear.on : _Ear.refused);
    if (heard) _hearing.start();
  }

  void _deafen() {
    if (_hearing.isActive) _hearing.stop();
    _wind.value = 0;
    if (_ear == _Ear.on) stopListening();
    _ear = _Ear.off;
  }

  void _blown() {
    _deafen();
    cheerParty(true);
    _go(_Step.name);
  }

  void _tell(String wish) {
    FocusManager.instance.primaryFocus?.unfocus();
    widget.onWish?.call(wish);
    _go(_Step.finale);
  }

  String get _letterText => '${g.name},\n${g.letter}';

  @override
  Widget build(BuildContext context) {
    final p = g.palette;
    return Scaffold(
      backgroundColor: p.dark,
      body: LoveBackground(
        palette: p,
        calm: true, // dark behind words that have to be made out by themselves
        child: Stack(fit: StackFit.expand, children: [
          WordField(
            palette: p,
            name: g.name,
            words: birthdayPhrases,
            text: _step == _Step.age ? '$_age' : g.name,
            shape: switch (_step) {
              _Step.gift => FieldShape.gift,
              _Step.cake => FieldShape.cake,
              _Step.letter || _Step.wish => FieldShape.flight,
              _ => FieldShape.text,
            },
            festive: _step == _Step.name || _step == _Step.finale,
            dim: _step == _Step.letter || _step == _Step.wish ? .16 : 1,
            center: Alignment(0, _step == _Step.cake ? -.1 : -.16),
            sealLabel: t.open,
            onSeal: () {
              if (_sound) playParty(true); // inside a tap, so browsers allow audio
              setState(() => _opened = true);
            },
            onOpened: () => _go(_Step.cake),
            wind: _wind,
            onBlown: _blown,
          ),
          SafeArea(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [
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
                    playParty(_sound && (_step != _Step.gift || _opened));
                  },
                ),
              ]),
            ),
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

  /// Draws each caption once, all but invisibly, while the present waits, as the
  /// first time takes long enough to be seen.
  Widget _warmUp() => InTurn(
        count: _tour.length,
        builder: (i) => ExcludeSemantics(child: Opacity(opacity: .004, child: _bottom([_caption(_tour[i])]))),
      );

  Widget _caption(int i) => _captions.of(context, birthdayPhrases[i], 36, g.palette.pale);

  /// "Happy birthday" in one language after another.
  Widget _greetings() => Changes(
        animation: _progress,
        read: () => min((_progress.value * _tour.length).floor(), _tour.length - 1),
        builder: (i) => AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          // One fades out before the next fades in, or they would blur together.
          switchInCurve: const Interval(.5, 1),
          switchOutCurve: const Interval(.5, 1),
          child: KeyedSubtree(key: ValueKey(i), child: _caption(_tour[i])),
        ),
      );

  Widget _title(String text, [double size = 34]) => Text(text, textAlign: TextAlign.center, style: serifStyle(size, weight: 600));

  Widget _note(String text) =>
      Text(text, textAlign: TextAlign.center, style: TextStyle(color: g.palette.pale.withValues(alpha: .8), fontSize: 15, height: 1.35));

  Widget _content(LovePalette p) {
    switch (_step) {
      case _Step.gift:
        return IgnorePointer(
          child: Stack(fit: StackFit.expand, children: [
            if (!_opened) _warmUp(),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 500),
              opacity: _opened ? 0 : 1,
              child: _bottom([_title(g.name, 44), const SizedBox(height: 14), _note(t.openHint)]),
            ),
          ]),
        );
      case _Step.cake:
        return IgnorePointer(
          ignoring: !_lit,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 600),
            opacity: _lit ? 1 : 0,
            child: _bottom(switch (_ear) {
              _Ear.on => [_title(t.blowNow, 30), const SizedBox(height: 18), _Breath(_wind, palette: p), const SizedBox(height: 18), _note(t.orTap)],
              _Ear.refused => [_title(t.tapOnly, 30), const SizedBox(height: 40)],
              _ => [
                  _title(t.makeWish, 30),
                  const SizedBox(height: 18),
                  LoveButton(t.blow, palette: p, icon: Icons.mic_none_rounded, onTap: _listen),
                  const SizedBox(height: 12),
                  _note(t.orTap),
                ],
            }),
          ),
        );
      case _Step.name:
        return _tapToSkip(_bottom([_greetings(), const SizedBox(height: 44)]));
      case _Step.age:
        return _tapToSkip(_bottom([
          _title(t.age(_age), 38),
          const SizedBox(height: 14),
          FittedBox(
            fit: BoxFit.scaleDown, // on one line
            child: Text(t.daysOld(daysBetween(g.since!, DateTime.now())), style: TextStyle(color: p.pale, fontSize: 18)),
          ),
          const SizedBox(height: 44),
        ]));
      case _Step.letter:
        return Stack(children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 72, 28, 112),
                child: SizedBox(
                  width: double.infinity,
                  child: Typed(_letterText, style: serifStyle(_letterText.length > 220 ? 23 : 29, height: 1.35)),
                ),
              ),
            ),
          ),
          Positioned(right: 20, bottom: 24, child: NextButton(s.next, palette: p, progress: _progress, onTap: _next)),
        ]);
      case _Step.wish:
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 72, 24, 28),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _title(t.whatWish, 38),
                const SizedBox(height: 22),
                TextField(
                  controller: _wish,
                  maxLength: maxWish,
                  minLines: 3,
                  maxLines: 6,
                  textCapitalization: TextCapitalization.sentences,
                  cursorColor: Colors.white,
                  style: const TextStyle(color: Colors.white, fontSize: 18, height: 1.4),
                  decoration: loveInput(p, t.wishHint),
                ),
                const SizedBox(height: 10),
                _note(t.wishGoes),
                const SizedBox(height: 22),
                ValueListenableBuilder(
                  valueListenable: _wish,
                  builder: (_, value, _) {
                    final wish = value.text.trim();
                    return LoveButton(wish.isEmpty ? t.keepWish : t.sendWish, palette: p, outlined: wish.isEmpty, onTap: () => _tell(wish));
                  },
                ),
              ]),
            ),
          ),
        );
      case _Step.finale:
        return _bottom([
          _title(t.happy, 36),
          const SizedBox(height: 8),
          Text(t.dear, textAlign: TextAlign.center, style: serifStyle(24, color: p.pale)),
          const SizedBox(height: 28),
          LoveButton(s.again, palette: p, outlined: true, onTap: () {
            _wish.clear();
            _go(_Step.gift);
          }),
        ]);
    }
  }
}

/// Shows that the breath is heard: a row of dots that light up with it.
class _Breath extends StatelessWidget {
  const _Breath(this.wind, {required this.palette});
  final ValueNotifier<double> wind;
  final LovePalette palette;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 20,
        child: RepaintBoundary(
          child: ValueListenableBuilder(
            valueListenable: wind,
            builder: (_, k, _) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < 9; i++)
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.symmetric(horizontal: 5),
                  decoration:
                      BoxDecoration(shape: BoxShape.circle, color: palette.pale.withValues(alpha: .22 + .78 * (k * 9 - i).clamp(0, 1))),
                ),
            ]),
          ),
        ),
      );
}
