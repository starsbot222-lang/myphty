// Microphone level meter used for "blow out the candles".
// Web uses the Web Audio API; other platforms fall back to tap.
export 'mic_stub.dart' if (dart.library.js_interop) 'mic_web.dart';
