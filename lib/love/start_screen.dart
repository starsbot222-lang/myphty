import 'dart:async';

import 'package:flutter/material.dart';

import 'compose_screen.dart';
import 'emblems.dart';
import 'greeting.dart';
import 'order_sheet.dart';
import 'party_strings.dart';
import 'phrases.dart';
import 'server.dart';
import 'strings.dart';
import 'ui.dart';
import 'web_bridge.dart';
import 'word_field.dart';

/// Landing page: type a name and watch the words turn into it.
class StartScreen extends StatefulWidget {
  const StartScreen({super.key});
  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> with WidgetsBindingObserver {
  final _name = TextEditingController();
  final _focus = FocusNode();
  var _ru = false, _birthday = false, _leaving = false;
  int _turn = 0;
  bool _missing = false;
  late Timer _morph = _morphing();
  Timer? _change;

  Timer _morphing() => Timer.periodic(const Duration(seconds: 7), (_) => setState(() => _turn++));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (inTelegram) Server.loadAccount();
    _morph;
  }

  /// Back from the bank's app, say: the order may have moved on.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && inTelegram) Server.loadAccount();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _morph.cancel();
    _change?.cancel();
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _go() {
    if (!inTelegram) return openBot(); // only there can a link be had
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _missing = true);
      _focus.requestFocus();
      return;
    }
    _focus.unfocus();
    Navigator.push(context, MaterialPageRoute(builder: (_) => ComposeScreen(name: name, lang: _ru ? 'ru' : 'uz', birthday: _birthday)));
  }

  /// Sweeps the words away to one side; the others then come in from the other.
  void _swap() {
    if (_leaving) return;
    setState(() => _leaving = true);
    _change = Timer(const Duration(milliseconds: 430), () {
      setState(() {
        _leaving = false;
        _birthday = !_birthday;
        _turn = 0;
      });
      // So that the new shape stays for its full time.
      _morph.cancel();
      _morph = _morphing();
    });
  }

  /// Slides in from the side the words come from.
  Widget _sliding(Widget child, String key) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 520),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeOutCubic,
        transitionBuilder: (child, a) {
          final comes = child.key == ValueKey((key, _birthday)), side = (_birthday ? 1 : -1) * (comes ? .35 : -.35);
          return FadeTransition(
              opacity: CurvedAnimation(parent: a, curve: const Interval(.35, 1)),
              child: SlideTransition(position: Tween(begin: Offset(side, 0), end: Offset.zero).animate(a), child: child));
        },
        child: KeyedSubtree(key: ValueKey((key, _birthday)), child: child),
      );

  Widget _lang(String label, bool ru) => InkWell(
        onTap: () => setState(() => _ru = ru),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Container(
            padding: const EdgeInsets.only(bottom: 5),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _ru == ru ? Colors.white : Colors.transparent, width: 2))),
            child: Text(label, style: TextStyle(fontSize: 16, color: Colors.white.withValues(alpha: _ru == ru ? 1 : .75))),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = S(_ru), t = PartyS(_ru);
    final p = _birthday ? birthdayPalette : palettes.first;
    final name = _name.text.trim();
    return Scaffold(
      backgroundColor: p.dark,
      body: LoveBackground(
        palette: p,
        calm: name.isNotEmpty,
        center: const Alignment(0, -.4),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  child: Column(children: [
                    const SizedBox(height: 10),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [_lang('O‘zbekcha', false), _lang('Русский', true)]),
                    SizedBox(
                      height: (box.maxHeight - 412).clamp(190, 560),
                      child: WordField(
                        palette: p,
                        name: name,
                        text: name,
                        scale: 1.25,
                        words: _birthday ? birthdayPhrases : phrases,
                        away: !_leaving ? 0 : _birthday ? 1 : -1,
                        // The heart, then something else, then the heart again.
                        emblem: _birthday
                            ? (_turn.isEven ? Emblem.cake : Emblem.gift)
                            : _turn.isEven
                                ? Emblem.heart
                                : const [Emblem.letter, Emblem.book, Emblem.infinity][_turn ~/ 2 % 3],
                        shape: name.isEmpty ? FieldShape.emblem : FieldShape.text,
                      ),
                    ),
                    Container(
                      constraints: const BoxConstraints(maxWidth: 520),
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                      child: Column(children: [
                        _sliding(Text(_birthday ? t.title : s.title, textAlign: TextAlign.center, style: serifStyle(36, height: 1.12)), 'title'),
                        const SizedBox(height: 20),
                        TextField(
                          controller: _name,
                          focusNode: _focus,
                          maxLength: maxName,
                          textAlign: TextAlign.center,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                          cursorColor: Colors.white,
                          style: serifStyle(27),
                          onChanged: (_) => setState(() => _missing = false),
                          onSubmitted: (_) => _go(),
                          decoration: loveInput(p, _missing ? s.needName : s.nameHint,
                              hintStyle: serifStyle(27, color: p.pale.withValues(alpha: .75))),
                        ),
                        const SizedBox(height: 20),
                        LoveButton(inTelegram ? s.create : s.openBot, palette: p, onTap: _go),
                        const SizedBox(height: 18),
                        _sliding(TurnButton(_birthday ? t.tabLove : t.tab, back: _birthday, palette: p, onTap: _swap), 'turn'),
                        ValueListenableBuilder(
                          valueListenable: Server.account,
                          builder: (context, account, _) {
                            final order = account?.order;
                            if (order == null) return const SizedBox();
                            return Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: LoveChip(s.pending(order.name, order.status),
                                  palette: p, onTap: () => showOrderSheet(context, order: order, s: s, palette: p)),
                            );
                          },
                        ),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
