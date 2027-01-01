import 'package:flutter/material.dart';

import 'bouquet_screen.dart';
import 'flowers.dart';
import 'greeting.dart';
import 'ready.dart';
import 'strings.dart';
import 'ui.dart';
import 'word_field.dart';

/// Ready-made bouquets to choose from, and below them the way to make one's
/// own. Returns the bouquet.
class PickScreen extends StatelessWidget {
  const PickScreen({super.key, required this.stems, required this.name, required this.s, required this.palette, this.birthday = false, this.price = 0});

  /// The one chosen before; may be empty.
  final List<Stem> stems;
  final String name;
  final S s;
  final LovePalette palette;
  final bool birthday;

  /// What all flowers together cost, if they still have to be paid for. Until
  /// then one may look at them and try them out, but gets no link with any.
  final int price;

  Future<void> _open(BuildContext context, List<Stem> stems, {String? title}) async {
    final made = await Navigator.push<List<Stem>>(context, MaterialPageRoute(
        builder: (_) => BouquetScreen(stems: stems, title: title, name: name, s: s, palette: palette, birthday: birthday)));
    if (made != null && context.mounted) Navigator.pop(context, made);
  }

  Widget _tile(BuildContext context, Ready ready) {
    final on = readyOf(stems) == ready, title = s.ru ? ready.ru : ready.uz;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: palette.pale.withValues(alpha: on ? .2 : .07),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22), side: BorderSide(color: on ? Colors.white : palette.pale.withValues(alpha: .16), width: on ? 2 : 1)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(context, ready.stems, title: title),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
            child: Column(children: [
              Expanded(
                child: Picture(ready.picture, missing: Icon(Icons.local_florist_rounded, color: palette.pale.withValues(alpha: .6), size: 56)),
              ),
              const SizedBox(height: 8),
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 15)),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: palette.dark,
        body: LoveBackground(
          palette: palette,
          calm: true,
          center: const Alignment(0, -.5),
          child: SafeArea(
            child: Column(children: [
              Row(children: [
                const SizedBox(width: 8),
                IconButton(tooltip: s.back, onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: Colors.white)),
                Expanded(
                    child: Text(s.pickBouquet, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600))),
                const SizedBox(width: 56),
              ]),
              if (price > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
                  child: Text(s.flowersOnce(price), textAlign: TextAlign.center, style: TextStyle(color: palette.pale, fontSize: 14, height: 1.3)),
                ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1080),
                    child: GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 220, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .8),
                      itemCount: readyBouquets.length,
                      itemBuilder: (context, i) => _tile(context, readyBouquets[i]),
                    ),
                  ),
                ),
              ),
              // Always in sight, however far one has scrolled.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
                  child: LoveButton(s.makeBouquet, palette: palette, icon: Icons.local_florist_rounded, onTap: () => _open(context, stems)),
                ),
              ),
            ]),
          ),
        ),
      );
}
