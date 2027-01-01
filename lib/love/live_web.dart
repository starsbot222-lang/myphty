import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'greeting.dart';
import 'live.dart';
import 'flowers.dart';
import 'roses.dart';

/// These functions live in web/paris.js.
@JS('loveSceneShow')
external void _show(web.HTMLElement host, String options, JSFunction tell);
@JS('loveSceneGo')
external void _go(int part);
@JS('loveSceneMood')
external void _mood(String mood);
@JS('loveSceneStop')
external void _stop();

/// Without the scene the story still has to go on, so nothing here may throw,
/// not even if the file with these functions has not been loaded.
bool _try(void Function() call) {
  try {
    call();
    return true;
  } catch (e) {
    debugPrint('The scene cannot be shown: $e');
    return false;
  }
}

/// Leads through the scene, wherever it is shown.
class LiveGuide {
  /// Back to the cover.
  void home() => _try(() => _go(-1));
  void go(int part) => _try(() => _go(part));

  /// To where all of it is over.
  void end() => _try(() => _go(9));

  /// How it looks behind whatever follows; [text] gathers in front of it.
  void look({bool show = true, double dim = 1, double raise = 0, String text = ''}) =>
      _try(() => _mood(jsonEncode({'show': show, 'dim': dim, 'raise': raise, 'text': text})));
}

/// A story that the browser draws out of tiny particles.
class LiveScene extends StatefulWidget {
  const LiveScene(this.place, {super.key, required this.greeting, required this.guide, required this.news});

  /// One of [livePlaces].
  final String place;
  final Greeting greeting;
  final LiveGuide guide;
  final LiveNews news;
  @override
  State<LiveScene> createState() => _LiveSceneState();
}

class _LiveSceneState extends State<LiveScene> {
  @override
  void dispose() {
    _try(() => _stop());
    super.dispose();
  }

  String get _options {
    List<double> channels(Color c) => [c.r, c.g, c.b];
    final g = widget.greeting, p = g.palette;
    final (rose, heart) = g.roses.isEmpty ? (null, null) : tonesOfRoses(g.roses);
    return jsonEncode({
      'scene': widget.place,
      'name': g.name,
      'glow': channels(p.glow),
      'deep': channels(p.mid),
      'dark': channels(p.dark),
      'word': channels(p.word),
      'pale': channels(p.pale),
      if (rose != null) 'roses': [for (final i in [rose, ?heart]) channels(Color(tones[i][1]))],
      'font': 'assets/assets/fonts/CormorantGaramond-Italic.ttf',
    });
  }

  void _tell(int what) {
    if (!mounted) return;
    if (what < 0) return widget.news.onMissing?.call();
    if (what == 9) return widget.news.onOver?.call();
    if (what > 0) widget.news.onPart?.call(what);
  }

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
        tagName: 'div',
        onElementCreated: (element) {
          final host = element as web.HTMLElement;
          host.style.pointerEvents = 'none';
          if (!_try(() => _show(host, _options, _tell.toJS))) Timer.run(() => _tell(-1));
        },
      );
}
