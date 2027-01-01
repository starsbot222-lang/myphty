import 'dart:async';
import 'dart:math';

import 'package:flutter/painting.dart';

/// Tells when the font for some script has arrived over the network, so that what
/// has been drawn without it is drawn again.
///
/// The engine gives the same news when a font could not be had, and asks for it
/// again as soon as its letters are laid out. On a poor connection that would go
/// round and round and leave time for nothing else, so the more often there is
/// news, the longer it has to wait.
class FontNews {
  FontNews(this._tell) {
    PaintingBinding.instance.systemFonts.addListener(_heard);
  }

  final VoidCallback _tell;
  int _times = 0;
  Timer? _later;

  void _heard() {
    if (_later != null) return;
    if (++_times <= 2) return _tell();
    _later = Timer(Duration(seconds: min(60, 1 << min(_times - 2, 6))), () {
      _later = null;
      _tell();
    });
  }

  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_heard);
    _later?.cancel();
  }
}
