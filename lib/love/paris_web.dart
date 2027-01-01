import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'greeting.dart';
import 'paris.dart';

/// These functions live in web/paris.js.
@JS('loveParisShow')
external void _show(web.HTMLElement host, String options, JSFunction tell);
@JS('loveParisGo')
external void _go(int part);
@JS('loveParisMood')
external void _mood(String mood);
@JS('loveParisStop')
external void _stop();

/// Without the scene the story still has to go on, so nothing here may throw,
/// not even if the file with these functions has not been loaded.
bool _try(void Function() call) {
  try {
    call();
    return true;
  } catch (e) {
    debugPrint('Paris cannot be shown: $e');
    return false;
  }
}

/// Leads through the scene, wherever it is shown.
class ParisGuide {
  /// Back to the globe.
  void home() => _try(() => _go(-1));
  void go(ParisPart part) => _try(() => _go(part.index));

  /// To where all of it is over and the balloon floats above the city.
  void end() => _try(() => _go(9));

  /// How it looks behind whatever follows; [text] gathers in front of it.
  void look({bool show = true, double dim = 1, double raise = 0, String text = ''}) =>
      _try(() => _mood(jsonEncode({'show': show, 'dim': dim, 'raise': raise, 'text': text})));
}

/// A snow globe with Paris in it, and the story behind its glass.
class ParisScene extends StatefulWidget {
  const ParisScene({super.key, required this.greeting, required this.guide, required this.news});
  final Greeting greeting;
  final ParisGuide guide;
  final ParisNews news;
  @override
  State<ParisScene> createState() => _ParisSceneState();
}

class _ParisSceneState extends State<ParisScene> {
  @override
  void dispose() {
    _try(() => _stop());
    super.dispose();
  }

  String get _options {
    List<double> channels(Color c) => [c.r, c.g, c.b];
    final g = widget.greeting, p = g.palette;
    return jsonEncode({
      'name': g.name,
      'glow': channels(p.glow),
      'deep': channels(p.mid),
      'dark': channels(p.dark),
      'word': channels(p.word),
      'pale': channels(p.pale),
      'font': 'assets/assets/fonts/CormorantGaramond-Italic.ttf',
    });
  }

  void _tell(int what) {
    if (!mounted) return;
    if (what < 0) return widget.news.onMissing?.call();
    if (what == 9) return widget.news.onOver?.call();
    if (what > 0) widget.news.onPart?.call(ParisPart.values[what]);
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
