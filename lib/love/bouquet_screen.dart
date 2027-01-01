import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'flowers.dart';
import 'greeting.dart';
import 'party_strings.dart';
import 'phrases.dart';
import 'ready.dart';
import 'strings.dart';
import 'ui.dart';
import 'word_field.dart';

/// Here one puts a bouquet together: how many flowers, of what kind and colour.
/// A tap on a flower changes that one alone. A ready-made one, which has a
/// [title], is only shown until one wants to change it. Returns the bouquet.
class BouquetScreen extends StatefulWidget {
  const BouquetScreen({super.key, required this.stems, this.title, required this.name, required this.s, required this.palette, this.birthday = false});

  /// What to start from; may be empty.
  final List<Stem> stems;
  final String? title;
  final String name;
  final S s;
  final LovePalette palette;
  final bool birthday;
  @override
  State<BouquetScreen> createState() => _BouquetScreenState();
}

class _BouquetScreenState extends State<BouquetScreen> {
  S get s => widget.s;
  LovePalette get p => widget.palette;
  late var _stems = widget.stems.isEmpty ? List.filled(5, (0, flowers[0].tone)) : widget.stems;
  int? _chosen;
  late var _editing = widget.title == null;
  final _rnd = Random();

  static const _tileWidth = 80.0;
  final _along = ScrollController();

  @override
  void initState() {
    super.initState();
    if (_editing) WidgetsBinding.instance.addPostFrameCallback((_) => _show());
  }

  @override
  void dispose() {
    _along.dispose();
    super.dispose();
  }

  /// Brings the kind that the chosen flower has into sight.
  void _show() {
    if (!mounted || !_along.hasClients) return;
    final at = _along.position, kind = _meant.first.$1;
    at.animateTo((20 + _tileWidth * (kind + .5) - at.viewportDimension / 2).clamp(0, at.maxScrollExtent),
        duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
  }

  void _pick(int? i) {
    setState(() {
      _editing = true;
      // Another tap, on it or beside it, is for all of them again.
      _chosen = i == _chosen || _stems.length == 1 ? null : i;
    });
    _show();
  }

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

  /// Everything here fits the screen; only the flowers go on beyond its edge.
  Widget _fitted(Widget child) => ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: child));

  /// How many flowers: one bar with a light that slides to the number chosen.
  Widget _counts() {
    const high = 46.0, gap = 4.0;
    final at = bouquetSizes.indexOf(_stems.length);
    return Row(children: [
      Expanded(
        child: Container(
          height: high,
          padding: const EdgeInsets.all(gap),
          decoration: BoxDecoration(color: p.pale.withValues(alpha: .12), borderRadius: BorderRadius.circular(high / 2)),
          child: Stack(children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment(-1 + 2 * at / (bouquetSizes.length - 1), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / bouquetSizes.length,
                heightFactor: 1,
                child: DecoratedBox(decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(high / 2 - gap))),
              ),
            ),
            Row(children: [
              for (final n in bouquetSizes)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: n == _stems.length,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _count(n),
                      child: Center(
                          child: Text(s.pieces(n),
                              style: TextStyle(color: n == _stems.length ? Colors.white : p.pale, fontSize: 15, fontWeight: FontWeight.w600))),
                    ),
                  ),
                ),
            ]),
          ]),
        ),
      ),
      const SizedBox(width: 10),
      Tooltip(
        message: s.mixed,
        child: Material(
          color: p.pale.withValues(alpha: .12),
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: _mix, child: const SizedBox(width: high, height: high, child: Icon(Icons.shuffle_rounded, color: Colors.white, size: 22))),
        ),
      ),
    ]);
  }

  /// All kinds of flowers, each with its picture.
  Widget _kinds() => SizedBox(
        height: 88,
        child: Listener(
          // A wheel turns up and down, but this row goes from side to side.
          onPointerSignal: (e) {
            if (e is PointerScrollEvent && e.scrollDelta.dx == 0) _along.jumpTo((_along.offset + e.scrollDelta.dy).clamp(0, _along.position.maxScrollExtent));
          },
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(dragDevices: PointerDeviceKind.values.toSet(), scrollbars: false),
            // Towards the edges they fade, instead of being cut off.
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => LinearGradient(
                colors: const [Color(0x00FFFFFF), Colors.white, Colors.white, Color(0x00FFFFFF)],
                stops: [0, min(.5, 26 / r.width), max(.5, 1 - 26 / r.width), 1],
              ).createShader(r),
              child: SingleChildScrollView(
                controller: _along,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(children: [for (var i = 0; i < flowers.length; i++) _kind(i)]),
              ),
            ),
          ),
        ),
      );

  Widget _kind(int i) {
    final on = _meant.every((stem) => stem.$1 == i), f = flowers[i];
    const columns = 6, rows = 5, size = 56.0;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _change((_) => (i, f.tone)),
        child: SizedBox(
          width: _tileWidth,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: size + 8,
              height: size + 8,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: p.pale.withValues(alpha: on ? .26 : .1),
                border: Border.all(color: on ? Colors.white : Colors.transparent, width: 2),
              ),
              // One picture holds them all.
              child: ClipRect(
                child: OverflowBox(
                  maxWidth: size * columns,
                  maxHeight: size * rows,
                  alignment: Alignment(-1 + 2 * (i % columns) / (columns - 1), -1 + 2 * (i ~/ columns) / (rows - 1)),
                  child: const Picture('assets/flowers/kinds.webp', width: size * columns, height: size * rows),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(s.ru ? f.ru : f.uz,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: on ? Colors.white : p.pale, fontSize: 12, height: 1.2)),
          ]),
        ),
      ),
    );
  }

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

  Widget _bottom(Widget child) => ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620), child: Padding(padding: const EdgeInsets.fromLTRB(24, 12, 24, 20), child: child));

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
                    child: Text(!_editing || _stems.length == 1 ? '' : _chosen == null ? s.tapFlower : s.thisFlower,
                        key: ValueKey((_editing && _stems.length > 1, _chosen == null)), textAlign: TextAlign.center, style: TextStyle(color: p.pale, fontSize: 15)),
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
                  onPick: _pick,
                  scale: 1.28,
                ),
              ),
              const SizedBox(height: 6),
              // The same height either way, so that the bouquet stays where it is.
              Stack(alignment: Alignment.bottomCenter, children: [
                Visibility(
                  visible: _editing,
                  maintainSize: true,
                  maintainState: true,
                  maintainAnimation: true,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _fitted(_counts()),
                  const SizedBox(height: 10),
                  _kinds(),
                  const SizedBox(height: 4),
                  _fitted(Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (var i = 0; i < tones.length; i++) Flexible(child: _tone(i))])),
                  _bottom(LoveButton(s.done, palette: p, onTap: () => Navigator.pop(context, _stems))),
                  ]),
                ),
                if (!_editing)
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(widget.title!, textAlign: TextAlign.center, style: serifStyle(34, weight: 600)),
                    const SizedBox(height: 18),
                    _bottom(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      LoveButton(s.takeBouquet, palette: p, onTap: () => Navigator.pop(context, _stems)),
                      const SizedBox(height: 12),
                      LoveButton(s.changeBouquet, palette: p, outlined: true, onTap: () => _pick(null)),
                    ])),
                  ]),
              ]),
            ]),
          ),
        ),
      );
}

/// The name of a ready-made one, or else "3 ta Atirgul, 2 ta Lola", the most
/// frequent first.
String describeBouquet(List<Stem> stems, S s) {
  if (readyOf(stems) case final ready?) return s.ru ? ready.ru : ready.uz;
  final counts = <int, int>{};
  for (final (f, _) in stems) {
    counts[f] = (counts[f] ?? 0) + 1;
  }
  final sorted = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return [for (final e in sorted) s.ru ? '${flowers[e.key].ru} × ${e.value}' : '${e.value} ta ${flowers[e.key].uz}'].join(', ');
}
