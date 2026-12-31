import 'dart:math';

import 'package:flutter/material.dart';

import 'flowers.dart';
import 'greeting.dart';
import 'party_strings.dart';
import 'phrases.dart';
import 'strings.dart';
import 'ui.dart';
import 'word_field.dart';

/// Here one puts a bouquet together: how many flowers, of what kind and colour.
/// A tap on a flower changes that one alone. Returns the bouquet.
class BouquetScreen extends StatefulWidget {
  const BouquetScreen({super.key, required this.stems, required this.name, required this.s, required this.palette, this.birthday = false, this.price = 0});

  /// What to start from; may be empty.
  final List<Stem> stems;
  final String name;
  final S s;
  final LovePalette palette;
  final bool birthday;

  /// What it adds to the price of the link.
  final int price;
  @override
  State<BouquetScreen> createState() => _BouquetScreenState();
}

class _BouquetScreenState extends State<BouquetScreen> {
  S get s => widget.s;
  LovePalette get p => widget.palette;
  late var _stems = widget.stems.isEmpty ? List.filled(5, (0, flowers[0].tone)) : widget.stems;
  int? _chosen;
  final _rnd = Random();

  /// The flowers a press is meant for.
  Iterable<Stem> get _meant => _chosen == null ? _stems : [_stems[_chosen!]];

  void _change(Stem Function(Stem) to) => setState(() {
        _stems = [for (final (i, stem) in _stems.indexed) _chosen == null || i == _chosen ? to(stem) : stem];
      });

  void _count(int n) => setState(() {
        _chosen = null;
        _stems = [for (var i = 0; i < n; i++) _stems[i % _stems.length]];
      });

  void _mix() => setState(() {
        _chosen = null;
        final kinds = [for (var i = 0; i < flowers.length; i++) i]..shuffle(_rnd);
        _stems = [for (var i = 0; i < _stems.length; i++) (kinds[i], flowers[kinds[i]].tone)];
      });

  /// All in sight where there is room for them, or else a row to be pushed along.
  Widget _row(List<Widget> children, {double gap = 8}) => MediaQuery.sizeOf(context).width > 700
      ? Wrap(spacing: gap, runSpacing: 8, alignment: WrapAlignment.center, children: children)
      : SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(spacing: gap, children: children),
        );

  Widget _tone(int i) {
    final on = _meant.every((stem) => stem.$2 == i), t = tones[i];
    return Semantics(
      button: true,
      selected: on,
      label: s.toneNames[i],
      child: GestureDetector(
        key: ValueKey('tone$i'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _change((stem) => (stem.$1, i)),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 40,
          height: 40,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? Colors.white : Colors.transparent, width: 2.5)),
          child: DecoratedBox(
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(t[2]), Color(t[1]), Color(t[0])])),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: p.dark,
        body: LoveBackground(
          palette: p,
          calm: true,
          center: const Alignment(0, -.35),
          child: SafeArea(
            child: Column(children: [
              Row(children: [
                const SizedBox(width: 8),
                IconButton(tooltip: s.back, onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: Colors.white)),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Text(_chosen == null ? s.tapFlower : s.thisFlower,
                        key: ValueKey(_chosen == null), textAlign: TextAlign.center, style: TextStyle(color: p.pale, fontSize: 15)),
                  ),
                ),
                const SizedBox(width: 56),
              ]),
              Expanded(
                child: WordField(
                  palette: p,
                  name: widget.name,
                  words: widget.birthday ? birthdayPhrases : phrases,
                  shape: FieldShape.bouquet,
                  bouquet: _stems,
                  chosen: _chosen,
                  // Another tap, on it or beside it, is for all of them again.
                  onPick: (i) => setState(() => _chosen = i == _chosen || _stems.length == 1 ? null : i),
                  scale: 1.28,
                ),
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _row([
                    for (final n in bouquetSizes) LoveChip(s.pieces(n), palette: p, on: n == _stems.length, onTap: () => _count(n)),
                    LoveChip(s.mixed, palette: p, onTap: _mix),
                  ]),
                  const SizedBox(height: 8),
                  _row([
                    for (final (i, f) in flowers.indexed)
                      LoveChip(s.ru ? f.ru : f.uz, palette: p, on: _meant.every((stem) => stem.$1 == i), onTap: () => _change((_) => (i, f.tone))),
                  ]),
                  const SizedBox(height: 8),
                  _row([for (var i = 0; i < tones.length; i++) _tone(i)], gap: 3),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
                    child: LoveButton(widget.price == 0 ? s.done : '${s.done} · +${s.money(widget.price)}',
                        palette: p, onTap: () => Navigator.pop(context, _stems)),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      );
}

/// "3 ta Atirgul, 2 ta Lola", the most frequent first.
String describeBouquet(List<Stem> stems, S s) {
  final counts = <int, int>{};
  for (final (f, _) in stems) {
    counts[f] = (counts[f] ?? 0) + 1;
  }
  final sorted = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return [for (final e in sorted) s.ru ? '${flowers[e.key].ru} × ${e.value}' : '${e.value} ta ${flowers[e.key].uz}'].join(', ');
}
