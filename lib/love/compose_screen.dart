import 'package:flutter/material.dart';

import 'birthday_screen.dart';
import 'bouquet_screen.dart';
import 'flowers.dart';
import 'greeting.dart';
import 'order_sheet.dart';
import 'party_strings.dart';
import 'pick_screen.dart';
import 'portrait_screen.dart';
import 'roses_screen.dart';
import 'server.dart';
import 'story_screen.dart';
import 'strings.dart';
import 'ui.dart';
import 'word_field.dart';

/// Letter, closing question and colour, then the finished link.
class ComposeScreen extends StatefulWidget {
  const ComposeScreen({super.key, required this.name, required this.lang, this.birthday = false});
  final String name, lang;
  final bool birthday;
  @override
  State<ComposeScreen> createState() => _ComposeScreenState();
}

class _ComposeScreenState extends State<ComposeScreen> {
  late final _name = TextEditingController(text: widget.name);
  final _letter = TextEditingController();
  final _question = TextEditingController();
  late var _palette = widget.birthday ? birthdayPalette : palettes.first;
  DateTime? _since;
  var _whom = '';
  var _bouquet = const <Stem>[];
  var _roses = '';
  Sitting? _sitting;
  late final s = S(widget.lang == 'ru');
  PartyS get t => PartyS(s.ru, _whom);

  @override
  void dispose() {
    _name.dispose();
    _letter.dispose();
    _question.dispose();
    super.dispose();
  }

  Greeting get _greeting {
    final n = _name.text.trim();
    return Greeting(
      name: n.isEmpty ? widget.name : n,
      letter: _letter.text.trim(),
      question: _question.text.trim(),
      birthday: widget.birthday,
      whom: _whom,
      theme: _palette.id,
      lang: widget.lang,
      since: _since,
      bouquet: _bouquet,
      roses: _roses,
      portrait: _sitting?.tones ?? '',
    );
  }

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      locale: Locale(widget.lang),
      initialDate: _since ?? (widget.birthday ? DateTime(2000) : now),
      firstDate: DateTime(widget.birthday ? 1920 : 1950),
      lastDate: now,
      // A birth is years back, too far to turn page after page.
      initialDatePickerMode: widget.birthday ? DatePickerMode.year : DatePickerMode.day,
    );
    if (d != null && mounted) setState(() => _since = d);
  }

  Future<void> _arrange(int price) async {
    FocusScope.of(context).unfocus();
    final made = await Navigator.push<List<Stem>>(context, MaterialPageRoute(
        builder: (_) => PickScreen(stems: _bouquet, name: _greeting.name, s: s, palette: _palette, birthday: widget.birthday, price: price)));
    if (made == null || !mounted) return;
    setState(() {
      _bouquet = made;
      _roses = ''; // one or the other
    });
  }

  Future<void> _chooseRoses(int price) async {
    FocusScope.of(context).unfocus();
    final made = await Navigator.push<String>(context, MaterialPageRoute(
        builder: (_) => RosesScreen(roses: _roses, name: _greeting.name, s: s, palette: _palette, birthday: widget.birthday, price: price)));
    if (made == null || !mounted) return;
    setState(() {
      _roses = made;
      _bouquet = const []; // one or the other
    });
  }

  Future<void> _sit(int price) async {
    FocusScope.of(context).unfocus();
    final made = await Navigator.push<Sitting>(
        context, MaterialPageRoute(builder: (_) => PortraitScreen(before: _sitting, s: s, palette: _palette, price: price)));
    if (made != null && mounted) setState(() => _sitting = made);
  }

  /// Leads to where something more for the greeting is chosen, and looks like the
  /// field for the date. [made] says what there is.
  Widget _extra(String key, String label, String hint, IconData icon, String? made, VoidCallback onTap, VoidCallback onClear) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _label(label, s.optional),
        GestureDetector(
          key: ValueKey(key),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: InputDecorator(
            isEmpty: made == null,
            decoration: loveInput(_palette, hint).copyWith(
              suffixIcon: made == null
                  ? Icon(icon, color: _palette.pale, size: 22)
                  : IconButton(tooltip: s.clear, color: _palette.pale, icon: const Icon(Icons.close), onPressed: () => setState(onClear)),
            ),
            child: made == null ? null : Text(made, style: const TextStyle(color: Colors.white, fontSize: 17, height: 1.4)),
          ),
        ),
      ]);

  /// Flowers and the portrait. One payment of [price] opens all of them.
  Widget _extras(int price) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (price > 0)
          Padding(
            padding: const EdgeInsets.only(top: 22),
            child: Text(s.extrasOnce(price), style: TextStyle(color: _palette.pale, fontSize: 14, height: 1.35)),
          ),
        _extra('flowers', s.bouquet, s.bouquetHint, Icons.local_florist_outlined, _bouquet.isEmpty ? null : describeBouquet(_bouquet, s),
            () => _arrange(price), () => _bouquet = const []),
        _extra('roses', s.roses, s.rosesHint, Icons.spa_outlined, _roses.isEmpty ? null : s.describeRoses(tonesOfRoses(_roses).$1, tonesOfRoses(_roses).$2),
            () => _chooseRoses(price), () => _roses = ''),
        _extra('portrait', s.portrait, s.portraitHint, Icons.face_outlined, _sitting == null ? null : s.portraitReady, () => _sit(price), () => _sitting = null),
      ]);

  /// What the link costs with all that has been added to it.
  int _total(Account? a) => (a?.price ?? 0) + (_bouquet.isEmpty && _roses.isEmpty && _sitting == null ? 0 : a?.extras ?? 0);

  void _preview() {
    FocusScope.of(context).unfocus();
    final g = _greeting;
    Navigator.push(context, MaterialPageRoute(
        builder: (_) => g.birthday ? BirthdayScreen(greeting: g, preview: true) : StoryScreen(greeting: g, preview: true)));
  }

  void _link() {
    FocusScope.of(context).unfocus();
    showOrderSheet(context, greeting: _greeting, s: s, palette: _palette);
  }

  Widget _label(String text, [String? note]) => Padding(
        padding: const EdgeInsets.only(top: 28, bottom: 10),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: text, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
          if (note != null) TextSpan(text: '  $note', style: TextStyle(color: _palette.pale, fontSize: 14)),
        ])),
      );

  @override
  Widget build(BuildContext context) {
    final p = _palette;
    const text = TextStyle(color: Colors.white, fontSize: 17, height: 1.4);
    return Scaffold(
      backgroundColor: p.dark,
      body: LoveBackground(
        palette: p,
        calm: true,
        center: const Alignment(0, -.6),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                        tooltip: s.back, onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: Colors.white)),
                  ),
                  _label(s.forWhom),
                  TextField(controller: _name, maxLength: maxName, cursorColor: Colors.white, style: serifStyle(24), decoration: loveInput(p, s.nameHint)),
                  ValueListenableBuilder(
                    valueListenable: Server.account,
                    builder: (_, account, _) {
                      final price = account == null ? 0 : account.extras;
                      return price == null ? const SizedBox() : _extras(price); // not sold for now
                    },
                  ),
                  if (widget.birthday) ...[
                    _label(t.relation, s.optional),
                    Wrap(spacing: 10, runSpacing: 10, children: [
                      for (final (id, uz, ru, _) in relations)
                        LoveChip(s.ru ? ru : uz, palette: p, on: _whom == id, onTap: () => setState(() => _whom = _whom == id ? '' : id)),
                    ]),
                  ],
                  _label(widget.birthday ? t.born : s.since, s.optional),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _pickDate,
                    child: InputDecorator(
                      isEmpty: _since == null,
                      decoration: loveInput(p, s.sinceHint).copyWith(
                        suffixIcon: _since == null
                            ? Icon(Icons.calendar_today_outlined, color: p.pale, size: 20)
                            : IconButton(
                                tooltip: s.clear, color: p.pale, icon: const Icon(Icons.close), onPressed: () => setState(() => _since = null)),
                      ),
                      child: _since == null
                          ? null
                          : Text(Greeting.isoDay(_since!).split('-').reversed.join('.'), style: text),
                    ),
                  ),
                  _label(widget.birthday ? t.letter : s.letter, s.letterLimit),
                  TextField(
                      controller: _letter, maxLength: maxLetter, minLines: 5, maxLines: 10, cursorColor: Colors.white, style: text, decoration: loveInput(p, widget.birthday ? t.letterHint : s.letterHint)),
                  const SizedBox(height: 12),
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    for (final (label, body) in widget.birthday ? t.letters : s.letters) LoveChip(label, palette: p, onTap: () => _letter.text = body),
                  ]),
                  if (!widget.birthday) ...[
                    _label(s.question, s.optional),
                    TextField(controller: _question, maxLength: maxQuestion, cursorColor: Colors.white, style: text, decoration: loveInput(p, s.questionHint)),
                    const SizedBox(height: 12),
                    Wrap(spacing: 10, runSpacing: 10, children: [
                      for (final q in s.questions) LoveChip(q, palette: p, onTap: () => _question.text = q),
                    ]),
                  ],
                  const SizedBox(height: 12),
                  Text(widget.birthday ? t.thanksNote : s.runaway, style: TextStyle(color: p.pale, fontSize: 14)),
                  _label(s.theme),
                  LayoutBuilder(builder: (context, box) {
                    final columns = box.maxWidth < 440 ? 5 : 7;
                    return Wrap(runSpacing: 14, children: [
                      for (final t in palettes) SizedBox(width: (box.maxWidth / columns).floorToDouble(), child: _swatch(t)),
                    ]);
                  }),
                  const SizedBox(height: 32),
                  LoveButton(s.preview, palette: p, outlined: true, onTap: _preview),
                  const SizedBox(height: 14),
                  ValueListenableBuilder(
                    valueListenable: Server.account,
                    builder: (_, account, _) {
                      final price = _total(account);
                      return LoveButton(price == 0 ? s.create : '${s.create} · ${s.money(price)}', palette: p, onTap: _link);
                    },
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _swatch(LovePalette t) {
    final on = t.id == _palette.id;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _palette = t),
        child: Column(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 58,
            padding: const EdgeInsets.all(4),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18), border: Border.all(color: on ? Colors.white : Colors.transparent, width: 3)),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: Colors.white.withValues(alpha: .22)),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.glow, t.mid]),
              ),
              child: const SizedBox.expand(),
            ),
          ),
          const SizedBox(height: 6),
          Text(s.ru ? t.ru : t.uz, maxLines: 1, softWrap: false, style: const TextStyle(color: Colors.white, fontSize: 13)),
        ]),
      ),
    );
  }
}
