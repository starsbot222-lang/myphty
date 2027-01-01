import 'dart:async';

import 'package:flutter/widgets.dart';

import 'greeting.dart';
import 'paris.dart';

/// Leads through the scene, wherever it is shown.
class ParisGuide {
  void Function(int? part)? _go;

  /// What was asked for last, for tests to see.
  ({bool show, double dim, double raise, String text}) mood = (show: true, dim: 1, raise: 0, text: '');

  /// Back to the globe.
  void home() {
    mood = (show: true, dim: 1, raise: 0, text: '');
    _go?.call(null);
  }

  void go(ParisPart part) => _go?.call(part.index);

  /// To where all of it is over and the balloon floats above the city.
  void end() => _go?.call(ParisPart.values.length);

  /// How it looks behind whatever follows; [text] gathers in front of it.
  void look({bool show = true, double dim = 1, double raise = 0, String text = ''}) => mood = (show: show, dim: dim, raise: raise, text: text);
}

/// The scene is drawn by the browser; anywhere else there is nothing to be seen,
/// but all happens at its time.
class ParisScene extends StatefulWidget {
  const ParisScene({super.key, required this.greeting, required this.guide, required this.news});
  final Greeting greeting;
  final ParisGuide guide;
  final ParisNews news;

  /// For tests: whether this device can show it.
  static bool there = true;

  @override
  State<ParisScene> createState() => _ParisSceneState();
}

class _ParisSceneState extends State<ParisScene> {
  final _timers = <Timer>[];

  @override
  void initState() {
    super.initState();
    widget.guide._go = _go;
    if (!ParisScene.there) _timers.add(Timer(Duration.zero, () => widget.news.onMissing?.call()));
  }

  @override
  void dispose() {
    widget.guide._go = null;
    _clear();
    super.dispose();
  }

  void _clear() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  void _go(int? part) {
    _clear();
    if (part == null || part >= parisTimes.length) return;
    void at(double time, void Function() call) => _timers.add(Timer(Duration(milliseconds: ((time - parisTimes[part]) * 1000).round()), call));
    for (var i = part + 1; i < parisTimes.length; i++) {
      at(parisTimes[i], () => widget.news.onPart?.call(ParisPart.values[i]));
    }
    at(parisEnd, () => widget.news.onOver?.call());
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
