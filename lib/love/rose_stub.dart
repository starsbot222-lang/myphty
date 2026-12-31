import 'dart:async';

import 'package:flutter/widgets.dart';

import 'greeting.dart';

void prepareRose(LovePalette palette, String name) {}

/// The scene is drawn by the browser, so anywhere else it is over at once.
class Rose extends StatefulWidget {
  const Rose({super.key, required this.onDone});
  final VoidCallback onDone;
  @override
  State<Rose> createState() => _RoseState();
}

class _RoseState extends State<Rose> {
  late final _timer = Timer(const Duration(milliseconds: 300), () => widget.onDone());

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
