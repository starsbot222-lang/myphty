import 'dart:js_interop';

/// These functions live in web/party.js.
@JS('partyLoad')
external void _load();
@JS('partyPlay')
external void _play(bool on);
@JS('partyCheer')
external void _cheer(bool on);
@JS('partyListen')
external JSPromise<JSBoolean> _listen();
@JS('partyBreath')
external double _breath();
@JS('partyDeafen')
external void _deafen();

/// Fetches the music ahead of time.
void loadParty() => _load();

/// Must first be called during a tap, so that browsers allow sound.
void playParty(bool on) => _play(on);

/// Whether the merry music for after the candles plays, or the quiet one for before.
void cheerParty(bool on) => _cheer(on);

/// Opens the microphone; the music pauses meanwhile. False if that is not allowed.
/// Must be called during a tap.
Future<bool> listen() async => (await _listen().toDart).toDart;

/// How hard someone blows into it now, 0..1.
double breath() => _breath();
void stopListening() => _deafen();
