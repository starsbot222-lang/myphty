import 'package:flutter/material.dart';

import 'birthday_screen.dart';
import 'bouquet_screen.dart';
import 'flowers.dart';
import 'greeting.dart';
import 'order_sheet.dart';
import 'party_strings.dart';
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
        builder: (_) => BouquetScreen(stems: _bouquet, name: _greeting.name, s: s, palette: _palette, birthday: widget.birthday, price: price)));
    if (made != null && mounted) setState(() => _bouquet = made);
  }

  /// Leads to where a bouquet is made. [price] is what it costs. It stands near
  /// the top and is brighter than the fields, or nobody would find it.
  Widget _flowers(int price) {
    final p = _palette, none = _bouquet.isEmpty;
    return Semantics(
      button: true,
      child: GestureDetector(
        key: const ValueKey('flowers'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _arrange(price),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: p.pale.withValues(alpha: .55), width: 1.5),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [p.glow.withValues(alpha: .85), p.mid.withValues(alpha: .85)]),
            boxShadow: [BoxShadow(color: p.glow.withValues(alpha: .35), blurRadius: 24)],
          ),
          child: Row(children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .16)),
              child: const Icon(Icons.local_florist_rounded, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(none ? s.makeBouquet : describeBouquet(_bouquet, s), style: const TextStyle(color: Colors.white, fontSize: 18, height: 1.25, fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                Text([if (none) s.someFlowers, if (price > 0) '+${s.money(price)}', if (!none && price == 0) s.bouquet].join(' · '),
                    style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.3)),
              ]),
            ),
            none
                ? const SizedBox(width: 44, height: 44, child: Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 24))
                : IconButton(tooltip: s.clear, color: Colors.white, icon: const Icon(Icons.close), onPressed: () => setState(() => _bouquet = const [])),
          ]),
        ),
      ),
    );
  }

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
                      final price = account == null ? 0 : account.bouquet;
                      if (price == null) return const SizedBox(); // not sold for now
                      return Padding(padding: const EdgeInsets.only(top: 18), child: _flowers(price));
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
                      final price = (account?.price ?? 0) + (_bouquet.isEmpty ? 0 : account?.bouquet ?? 0);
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
