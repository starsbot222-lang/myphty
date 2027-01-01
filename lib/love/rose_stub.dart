import 'dart:async';

import 'package:flutter/widgets.dart';

import 'greeting.dart';

void prepareRose(LovePalette palette, String name) {}

/// The scene is drawn by the browser, so anywhere else it is over, and closes, at once.
class Rose extends StatefulWidget {
  const Rose({super.key, required this.onDone, required this.onClosed, this.closing = false});
  final VoidCallback onDone, onClosed;
  final bool closing;
  @override
  State<Rose> createState() => _RoseState();
}

class _RoseState extends State<Rose> {
  late Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 300), () => widget.onDone());
  }

  @override
  void didUpdateWidget(Rose old) {
    super.didUpdateWidget(old);
    if (widget.closing && !old.closing) _timer = Timer(const Duration(milliseconds: 300), () => widget.onClosed());
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
