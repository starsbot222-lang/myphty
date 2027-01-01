import 'dart:js_interop';

import 'portrait.dart';

/// These functions live in web/index.html.
@JS('loveSongLoad')
external void _load(String? name);
@JS('loveSongStart')
external void _start();
@JS('loveSongPlay')
external void _play(bool on);
@JS('loveSongTime')
external double _songTime();
@JS('loveShare')
external void _share(String url, String text);
@JS('loveInTelegram')
external bool _inTelegram();
@JS('loveOpenBot')
external void _openBot();
@JS('loveClosePage')
external void _closePage();
@JS('lovePickReceipt')
external JSPromise<JSBoolean> _pickReceipt(bool pdf);
@JS('loveRequest')
external JSPromise<JSString> _request(String method, String path, String? body);

/// This one in web/photo.js.
@JS('lovePickPhoto')
external JSPromise<_Pixels?> _pickPhoto(int most);

extension type _Pixels(JSObject _) implements JSObject {
  external int get width;
  external int get height;
  external JSUint8Array get rgba;
}

/// Fetches the song ahead of time: the one all stories share, or web/music/[name].m4a.
void loadSong([String? name]) => _load(name);

/// Plays from the beginning, in step with the envelope opening.
void startSong() => _start();
void playSong(bool on) => _play(on);

/// How many seconds of the song have been played, or -1 while it cannot be heard.
double songTime() => _songTime();
void shareTelegram(String url, String text) => _share(url, text);

/// Whether Telegram vouches for the user; the server serves only those.
bool get inTelegram => _inTelegram();
void openBot() => _openBot();

/// Not every browser lets a page do this, so it may still be there afterwards.
void closePage() => _closePage();

/// Lets the user choose a picture or a [pdf], and tells whether it could be read.
/// Must be called during a tap, and never completes if they change their mind.
Future<bool> pickReceipt({bool pdf = false}) async => (await _pickReceipt(pdf).toDart).toDart;

/// Lets the user choose a photo and reads it, null if that is no picture. It
/// stays on the phone. Like [pickReceipt] in all else.
Future<Photo?> pickPhoto() async {
  final read = await _pickPhoto(480).toDart;
  return read == null ? null : Photo(read.width, read.height, read.rgba.toDart);
}

/// Answers with the status code, a line break and the body. Without a [body]
/// a POST carries the chosen receipt.
Future<String> request(String method, String path, String? body) async => (await _request(method, path, body).toDart).toDart;
