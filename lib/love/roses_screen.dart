import 'package:flutter/material.dart';

import 'flowers.dart';
import 'greeting.dart';
import 'party_strings.dart';
import 'phrases.dart';
import 'strings.dart';
import 'ui.dart';
import 'word_field.dart';

/// Here one chooses the colours of a hundred and one roses. Returns them as
/// [readRoses] has them.
class RosesScreen extends StatefulWidget {
  const RosesScreen({super.key, this.roses = '', required this.name, required this.s, required this.palette, this.birthday = false, this.price = 0});

  /// What to start from; may be empty.
  final String roses;
  final String name;
  final S s;
  final LovePalette palette;
  final bool birthday;

  /// What they cost, together with all else that is paid for once.
  final int price;
  @override
  State<RosesScreen> createState() => _RosesScreenState();
}

class _RosesScreenState extends State<RosesScreen> {
  S get s => widget.s;
  LovePalette get p => widget.palette;

  /// Their colour, and that of the heart among them. White on red to begin with.
  late var _rose = widget.roses.isEmpty ? 0 : tonesOfRoses(widget.roses).$1;
  late var _heart = widget.roses.isEmpty ? 2 : tonesOfRoses(widget.roses).$2;

  String get _roses => String.fromCharCodes([97 + _rose, if (_heart case final h?) 97 + h]);

  Widget _tone(int? i, {required bool on, required String label, required Key key, required VoidCallback onTap}) => Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: label,
          child: GestureDetector(
            key: key,
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(
              height: 46,
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 40,
                  height: 40,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? Colors.white : Colors.transparent, width: 2.5)),
                  child: i == null
                      ? Icon(Icons.block_rounded, color: p.pale, size: 26)
                      : DecoratedBox(
                          decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [Color(tones[i][2]), Color(tones[i][1]), Color(tones[i][0])])),
                        ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
      );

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
                Expanded(child: Text(s.roses, textAlign: TextAlign.center, style: serifStyle(26, weight: 600).copyWith(fontFeatures: const [FontFeature.liningFigures()]))),
                const SizedBox(width: 56),
              ]),
              if (widget.price > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(s.extrasOnce(widget.price), textAlign: TextAlign.center, style: TextStyle(color: p.pale, fontSize: 14, height: 1.3)),
                ),
              Expanded(
                child: WordField(
                  palette: p,
                  name: widget.name,
                  words: widget.birthday ? birthdayPhrases : phrases,
                  shape: FieldShape.roses,
                  roses: _roses,
                  scale: 1.12,
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    _label(s.roseTone),
                    Row(children: [
                      for (var i = 0; i < tones.length; i++)
                        _tone(i, key: ValueKey('rose$i'), on: _rose == i, label: s.toneNames[i], onTap: () => setState(() {
                              _rose = i;
                              if (_heart == i) _heart = null; // one would not see it
                            })),
                    ]),
                    const SizedBox(height: 8),
                    _label(s.heartTone),
                    Row(children: [
                      _tone(null, key: const ValueKey('noHeart'), on: _heart == null, label: s.noHeart, onTap: () => setState(() => _heart = null)),
                      for (var i = 0; i < tones.length; i++)
                        if (i != _rose)
                          _tone(i, key: ValueKey('heart$i'), on: _heart == i, label: s.toneNames[i], onTap: () => setState(() => _heart = i)),
                    ]),
                    const SizedBox(height: 14),
                    LoveButton(s.done, palette: p, onTap: () => Navigator.pop(context, _roses)),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      );
}

/// The colours, as indices of [tones]: of the roses, and of the heart among them
/// if there is one.
(int, int?) tonesOfRoses(String roses) => (roses.codeUnitAt(0) - 97, roses.length > 1 ? roses.codeUnitAt(1) - 97 : null);
