import 'dart:async';

import 'package:flutter/widgets.dart';

import 'greeting.dart';
import 'live.dart';

/// Leads through the scene, wherever it is shown.
class LiveGuide {
  void Function(int? part)? _go;

  /// What was asked for last, for tests to see.
  ({bool show, double dim, double raise, String text}) mood = (show: true, dim: 1, raise: 0, text: '');

  /// The same for the part that was gone to last.
  int? part;

  /// Back to the cover.
  void home() {
    mood = (show: true, dim: 1, raise: 0, text: '');
    _go?.call(null);
  }

  void go(int part) {
    this.part = part;
    _go?.call(part);
  }

  /// To where all of it is over.
  void end() => _go?.call(9);

  /// How it looks behind whatever follows; [text] gathers in front of it.
  void look({bool show = true, double dim = 1, double raise = 0, String text = ''}) => mood = (show: show, dim: dim, raise: raise, text: text);
}

/// The scene is drawn by the browser; anywhere else there is nothing to be seen,
/// but all happens at its time.
class LiveScene extends StatefulWidget {
  const LiveScene(this.place, {super.key, required this.greeting, required this.guide, required this.news});
  /// One of [livePlaces].
  final String place;
  final Greeting greeting;
  final LiveGuide guide;
  final LiveNews news;

  /// For tests: whether this device can show it.
  static bool there = true;

  @override
  State<LiveScene> createState() => _LiveSceneState();
}

class _LiveSceneState extends State<LiveScene> {
  final _timers = <Timer>[];

  @override
  void initState() {
    super.initState();
    widget.guide._go = _go;
    if (!LiveScene.there) _timers.add(Timer(Duration.zero, () => widget.news.onMissing?.call()));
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
    final (:parts, :over) = livePlaces[widget.place]!;
    if (part == null || part >= parts.length) return;
    void at(double time, void Function() call) => _timers.add(Timer(Duration(milliseconds: ((time - parts[part]) * 1000).round()), call));
    for (var i = part + 1; i < parts.length; i++) {
      at(parts[i], () => widget.news.onPart?.call(i));
    }
    at(over, () => widget.news.onOver?.call());
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
