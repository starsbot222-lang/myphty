import 'package:flutter/material.dart';

import 'birthday_screen.dart';
import 'bill.dart';
import 'bouquet_screen.dart';
import 'flowers.dart';
import 'greeting.dart';
import 'order_sheet.dart';
import 'party_strings.dart';
import 'pick_screen.dart';
import 'portrait_screen.dart';
import 'roses.dart';
import 'roses_screen.dart';
import 'seasons_screen.dart';
import 'server.dart';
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
  var _story = 'letter';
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

  /// The story of parting, for which the form speaks otherwise.
  bool get _apart => !widget.birthday && _story == 'knight';

  /// One of those that come without any gifts.
  bool get _tale => !widget.birthday && tales.contains(_story);

  /// The story of the four seasons has room for the roses only, in a vase beside it.
  bool get _onRecord => !widget.birthday && _story == 'seasons';

  Greeting get _greeting {
    final n = _name.text.trim();
    return Greeting(
      name: n.isEmpty ? widget.name : n,
      letter: _letter.text.trim(),
      question: _question.text.trim(),
      birthday: widget.birthday,
      space: _story == 'space',
      paris: _story == 'paris',
      seasons: _onRecord,
      tale: _tale ? _story : '',
      whom: _whom,
      theme: _palette.id,
      lang: widget.lang,
      since: _since,
      bouquet: _onRecord || _tale ? const [] : _bouquet,
      roses: _tale ? '' : _roses,
      portrait: _onRecord || _tale ? '' : _sitting?.tones ?? '',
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
    setState(() => _bouquet = made);
  }

  Future<void> _chooseRoses(int price) async {
    FocusScope.of(context).unfocus();
    final made = await Navigator.push<String>(context, MaterialPageRoute(
        builder: (_) => RosesScreen(roses: _roses, name: _greeting.name, s: s, palette: _palette, birthday: widget.birthday, price: price)));
    if (made == null || !mounted) return;
    setState(() => _roses = made);
  }

  Future<void> _sit(int price) async {
    FocusScope.of(context).unfocus();
    final made = await Navigator.push<Sitting>(
        context, MaterialPageRoute(builder: (_) => PortraitScreen(before: _sitting, s: s, palette: _palette, price: price)));
    if (made != null && mounted) setState(() => _sitting = made);
  }

  /// Whether it has anything that belongs to Pro.
  bool get _pro => _bouquet.isNotEmpty || _roses.isNotEmpty || _sitting != null || !widget.birthday && _proStories.contains(_story); // on a record the others are left out, but it is a part of it itself

  /// What may be given along with the greeting. One payment of [price] opens
  /// all of it.
  Widget _giftBox(int price, Prices? customers) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _label(s.addGifts, s.optional),
        if (customers != null && customers.extras == null)
          _note(s.giftsHidden)
        else if (customers?.extras ?? price case final cost when cost > 0)
          _note(s.giftsPrice(cost)),
        GiftBox(palette: _palette, children: [
          if (!_onRecord) GiftTile(s.bouquet,
              key: const ValueKey('flowers'),
              hint: s.bouquetHint,
              icon: Icons.local_florist_outlined,
              made: _bouquet.isEmpty ? null : describeBouquet(_bouquet, s),
              s: s,
              palette: _palette,
              onTap: () => _arrange(price),
              onClear: () => setState(() => _bouquet = const [])),
          GiftTile(s.roses,
              key: const ValueKey('roses'),
              hint: s.rosesHint,
              icon: Icons.spa_outlined,
              made: _roses.isEmpty ? null : s.describeRoses(tonesOfRoses(_roses).$1, tonesOfRoses(_roses).$2),
              s: s,
              palette: _palette,
              onTap: () => _chooseRoses(price),
              onClear: () => setState(() => _roses = '')),
          if (!_onRecord) GiftTile(s.portrait,
              key: const ValueKey('portrait'),
              hint: s.portraitHint,
              icon: Icons.face_outlined,
              made: _sitting == null ? null : s.portraitReady,
              s: s,
              palette: _palette,
              onTap: () => _sit(price),
              onClear: () => setState(() => _sitting = null)),
        ]),
      ]);

  Widget _note(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(text, style: TextStyle(color: _palette.pale, fontSize: 14, height: 1.35)),
      );

  void _preview() {
    FocusScope.of(context).unfocus();
    final g = _greeting;
    Navigator.push(context, MaterialPageRoute(
        builder: (_) => g.birthday ? BirthdayScreen(greeting: g, preview: true) : storyOf(g, preview: true)));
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
                  if (!widget.birthday) ...[
                    _label(s.whichStory),
                    ValueListenableBuilder(
                      valueListenable: Server.account,
                      builder: (_, account, _) => _stories(sold: account == null || account.extras != null),
                    ),
                  ],
                  if (widget.birthday) ...[
                    _label(t.relation, s.optional),
                    Wrap(spacing: 10, runSpacing: 10, children: [
                      for (final (id, uz, ru, _) in relations)
                        LoveChip(s.ru ? ru : uz, palette: p, on: _whom == id, onTap: () => setState(() => _whom = _whom == id ? '' : id)),
                    ]),
                  ],
                  _label(widget.birthday ? t.born : _apart ? s.sinceApart : s.since, s.optional),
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
                  if (widget.birthday) Padding(padding: const EdgeInsets.only(top: 10), child: Text(t.skyNote, style: TextStyle(color: p.pale, fontSize: 14, height: 1.35))),
                  _label(widget.birthday ? t.letter : s.letter, s.letterLimit),
                  TextField(
                      controller: _letter, maxLength: maxLetter, minLines: 5, maxLines: 10, cursorColor: Colors.white, style: text, decoration: loveInput(p, widget.birthday ? t.letterHint : _apart ? s.apartHint : s.letterHint)),
                  const SizedBox(height: 12),
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    for (final (label, body) in widget.birthday ? t.letters : _apart ? s.lettersApart : s.letters) LoveChip(label, palette: p, onTap: () => _letter.text = body),
                  ]),
                  if (!widget.birthday) ...[
                    _label(s.question, s.optional),
                    TextField(controller: _question, maxLength: maxQuestion, cursorColor: Colors.white, style: text, decoration: loveInput(p, s.questionHint)),
                    const SizedBox(height: 12),
                    Wrap(spacing: 10, runSpacing: 10, children: [
                      for (final q in _apart ? s.questionsApart : s.questions) LoveChip(q, palette: p, onTap: () => _question.text = q),
                    ]),
                  ],
                  const SizedBox(height: 12),
                  Text(widget.birthday ? t.thanksNote : _apart ? s.noIsNo : s.runaway, style: TextStyle(color: p.pale, fontSize: 14)),
                  _label(s.theme),
                  LayoutBuilder(builder: (context, box) {
                    final columns = box.maxWidth < 440 ? 5 : 7;
                    return Wrap(runSpacing: 14, children: [
                      for (final t in palettes) SizedBox(width: (box.maxWidth / columns).floorToDouble(), child: _swatch(t)),
                    ]);
                  }),
                  ValueListenableBuilder(
                    valueListenable: Server.account,
                    builder: (_, account, _) {
                      final price = account == null ? 0 : account.extras;
                      return price == null || _tale ? const SizedBox() : _giftBox(price, account?.customers); // not sold for now
                    },
                  ),
                  const SizedBox(height: 28),
                  LoveButton(s.preview, palette: p, outlined: true, onTap: _preview),
                  const SizedBox(height: 24),
                  ValueListenableBuilder(
                    valueListenable: Server.account,
                    builder: (_, account, _) {
                      final price = account?.total(gifts: _pro) ?? 0;
                      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Bill(account, gifts: _pro, s: s, palette: p),
                        LoveButton(price == 0 ? s.create : '${s.create} · ${s.money(price)}', palette: p, onTap: _link),
                      ]);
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

  static const _proStories = {'space', 'paris', 'seasons', ...tales};

  /// All the stories, two in a row; those of Pro only while it is [sold].
  Widget _stories({required bool sold}) {
    final tiles = [
      for (final (title, story) in [(s.letterStory, 'letter'), (s.spaceStory, 'space'), (s.parisStory, 'paris'), (s.seasonsStory, 'seasons'), (s.sandsStory, 'sands'), (s.knightStory, 'knight'), (s.yoursStory, 'yours'), (s.threadStory, 'thread')])
        if (sold || !_proStories.contains(story)) _tile(title, story, pro: _proStories.contains(story)),
    ];
    return Column(children: [
      for (var i = 0; i < tiles.length; i += 2)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            tiles[i],
            const SizedBox(width: 12),
            i + 1 < tiles.length ? tiles[i + 1] : const Spacer(),
          ]),
        ),
    ]);
  }

  /// One of the ways to declare one's love.
  Widget _tile(String title, String story, {bool pro = false}) {
    final on = _story == story;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        child: Material(
          color: _palette.pale.withValues(alpha: on ? .2 : .07),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20), side: BorderSide(color: on ? Colors.white : _palette.pale.withValues(alpha: .16), width: on ? 3 : 1)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('story $story'),
            onTap: () => setState(() => _story = story),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(children: [
                Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: AspectRatio(aspectRatio: 4 / 3, child: ColoredBox(color: _palette.dark, child: Picture('assets/stories/$story.webp'))),
                  ),
                  if (pro)
                    Positioned(
                      right: 7,
                      top: 7,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(color: const Color(0xFFFFD27A), borderRadius: BorderRadius.circular(9)),
                        child: const Text('PRO', style: TextStyle(color: Color(0xFF3A2200), fontSize: 13, fontWeight: FontWeight.w800)),
                      ),
                    ),
                ]),
                const SizedBox(height: 9),
                // On one line, however narrow the phone.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(title, textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: on ? FontWeight.w600 : FontWeight.w400)),
                ),
                const SizedBox(height: 3),
              ]),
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
