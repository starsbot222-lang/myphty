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
@JS('loveRoseClose')
external void _close(JSFunction done);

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
/// the camera runs into it. Then [onDone] is called, and its petals float about until
/// it is [closing]: a heart closes the screen, and [onClosed] is called.
class Rose extends StatefulWidget {
  const Rose({super.key, required this.onDone, required this.onClosed, this.closing = false});
  final VoidCallback onDone, onClosed;
  final bool closing;
  @override
  State<Rose> createState() => _RoseState();
}

class _RoseState extends State<Rose> {
  @override
  void dispose() {
    _try(() => _stop());
    super.dispose();
  }

  @override
  void didUpdateWidget(Rose old) {
    super.didUpdateWidget(old);
    if (widget.closing && !old.closing && !_try(() => _close(_closed.toJS))) Timer.run(_closed);
  }

  void _done() {
    if (mounted) widget.onDone();
  }

  void _closed() {
    if (mounted) widget.onClosed();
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
