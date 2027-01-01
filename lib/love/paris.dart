import 'paris_stub.dart' if (dart.library.js_interop) 'paris_web.dart';
export 'paris_stub.dart' if (dart.library.js_interop) 'paris_web.dart';

/// What happens in Paris, in order. The first is on the way there, from the
/// moment the name on the globe has been pressed.
enum ParisPart { flight, couple, ring, name, balloon }

/// When each of them begins, in seconds after the press, and when all is over:
/// the same as in web/paris.js. The name comes with the chorus of the song.
const parisTimes = [0.0, 5.4, 8.7, 11.8, 19.2], parisEnd = 30.0;

/// What a [ParisScene] tells of itself.
class ParisNews {
  const ParisNews({this.onPart, this.onOver, this.onMissing});

  /// Another part has begun by itself.
  final void Function(ParisPart)? onPart;
  final void Function()? onOver;

  /// This device cannot show it.
  final void Function()? onMissing;
}
