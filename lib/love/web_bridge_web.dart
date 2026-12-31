import 'dart:js_interop';

/// These functions live in web/index.html.
@JS('loveSongLoad')
external void _load();
@JS('loveSongStart')
external void _start();
@JS('loveSongPlay')
external void _play(bool on);
@JS('loveShare')
external void _share(String url, String text);
@JS('loveInTelegram')
external bool _inTelegram();
@JS('loveOpenBot')
external void _openBot();
@JS('lovePickReceipt')
external JSPromise<JSBoolean> _pickReceipt();
@JS('loveRequest')
external JSPromise<JSString> _request(String method, String path, String? body);

/// Fetches the song ahead of time.
void loadSong() => _load();

/// Plays from the beginning, in step with the envelope opening.
void startSong() => _start();
void playSong(bool on) => _play(on);
void shareTelegram(String url, String text) => _share(url, text);

/// Whether Telegram vouches for the user; the server serves only those.
bool get inTelegram => _inTelegram();
void openBot() => _openBot();

/// Lets the user choose a picture or a PDF. Must be called during a tap, and
/// never completes if they change their mind.
Future<bool> pickReceipt() async => (await _pickReceipt().toDart).toDart;

/// Answers with the status code, a line break and the body. Without a [body]
/// a POST carries the chosen receipt.
Future<String> request(String method, String path, String? body) async => (await _request(method, path, body).toDart).toDart;
