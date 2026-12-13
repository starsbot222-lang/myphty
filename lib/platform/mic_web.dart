import 'dart:js_interop';
import 'dart:math' as math;

import 'package:web/web.dart' as web;

class MicLevel {
  web.AudioContext? _ctx;
  web.AnalyserNode? _an;
  web.MediaStream? _stream;
  JSUint8Array? _buf;

  bool get supported => true;

  Future<bool> start() async {
    if (_an != null) return true;
    try {
      final stream = await web.window.navigator.mediaDevices
          .getUserMedia(web.MediaStreamConstraints(audio: true.toJS))
          .toDart;
      _stream = stream;
      final ctx = web.AudioContext();
      final src = ctx.createMediaStreamSource(stream);
      final an = ctx.createAnalyser();
      an.fftSize = 512;
      src.connect(an);
      _ctx = ctx;
      _an = an;
      _buf = JSUint8Array.withLength(512);
      return true;
    } catch (_) {
      return false;
    }
  }

  double level() {
    final an = _an, buf = _buf;
    if (an == null || buf == null) return 0;
    an.getByteTimeDomainData(buf);
    final d = buf.toDart;
    var sum = 0.0;
    for (var i = 0; i < d.length; i++) {
      final v = (d[i] - 128) / 128;
      sum += v * v;
    }
    return math.sqrt(sum / d.length);
  }

  void stop() {
    final tracks = _stream?.getTracks().toDart ?? const [];
    for (final t in tracks) {
      t.stop();
    }
    _ctx?.close();
    _ctx = null;
    _an = null;
    _stream = null;
  }
}
