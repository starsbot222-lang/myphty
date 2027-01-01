import 'live_stub.dart' if (dart.library.js_interop) 'live_web.dart';
export 'live_stub.dart' if (dart.library.js_interop) 'live_web.dart';

/// When the parts of a live scene begin, in seconds after the press, and when
/// all is over: the same as in the file that draws it.
typedef LivePlace = ({List<double> parts, double over});

/// The stories that are drawn by web/paris.js and the files that build on it,
/// by what they are called there. The chorus of the song is at 11.8.
const livePlaces = <String, LivePlace>{
  'paris': (parts: [0.0, 5.4, 8.7, 11.8, 19.2], over: 30.0),
  'seasons': (parts: [0.0, 3.8, 10.3, 16.8, 23.3], over: 30.0),
  // After these comes one more part, which only begins with the answer.
  'sands': (parts: [0.0, 3.5, 7.4, 11.8, 18.0], over: 30.0),
  'knight': (parts: [0.0, 2.9, 6.1, 9.5, 11.8, 18.0], over: 30.0),
  'yours': (parts: [0.0, 6.0, 11.8, 22.0], over: 30.0),
  'thread': (parts: [0.0, 3.4, 7.4, 11.8, 18.0], over: 30.0),
};

/// What happens in Paris, in order. The first is on the way there, from the
/// moment the name on the globe has been pressed.
enum ParisPart { flight, couple, ring, name, balloon }

/// What a [LiveScene] tells of itself.
class LiveNews {
  const LiveNews({this.onPart, this.onOver, this.onMissing});

  /// Another part has begun by itself.
  final void Function(int)? onPart;
  final void Function()? onOver;

  /// This device cannot show it.
  final void Function()? onMissing;
}
