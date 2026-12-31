import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'greeting.dart';
import 'phrases.dart';

/// These functions live in web/rose.js.
@JS('loveRosePrepare')
external void _prepare(String options);
@JS('loveRosePlay')
external void _play(web.HTMLElement host, JSFunction done);
@JS('loveRoseStop')
external void _stop();

/// Without the scene the story still has to go on, so nothing here may throw,
/// not even if the file with these functions has not been loaded.
bool _try(void Function() call) {
  try {
    call();
    return true;
  } catch (e) {
    debugPrint('The rose cannot be shown: $e');
    return false;
  }
}

/// Gets the closing scene ready, which takes a phone a second or two.
void prepareRose(LovePalette palette, String name) {
  List<double> channels(Color c) => [c.r, c.g, c.b];
  final options = jsonEncode({
    'words': [for (final (phrase, _) in phrases) phrase, name],
    'glow': channels(palette.glow),
    'deep': channels(palette.mid),
    'font': 'assets/assets/fonts/CormorantGaramond-Italic.ttf',
  });
  _try(() => _prepare(options));
}

/// The closing scene: a rose under glass grows out of a book, loses a petal, and
/// the camera runs into it. Then the screen has closed, and [onDone] is called.
class Rose extends StatefulWidget {
  const Rose({super.key, required this.onDone});
  final VoidCallback onDone;
  @override
  State<Rose> createState() => _RoseState();
}

class _RoseState extends State<Rose> {
  @override
  void dispose() {
    _try(() => _stop());
    super.dispose();
  }

  void _done() {
    if (mounted) widget.onDone();
  }

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
        tagName: 'div',
        onElementCreated: (element) {
          final host = element as web.HTMLElement;
          host.style.pointerEvents = 'none';
          if (!_try(() => _play(host, _done.toJS))) Timer.run(_done);
        },
      );
}
