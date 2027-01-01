import 'dart:typed_data';

import 'portrait.dart';

void loadSong([String? name]) {}
void startSong() {}
void playSong(bool on) {}
double songTime() => -1;
void shareTelegram(String url, String text) {}
bool get inTelegram => true;
void openBot() {}
void closePage() {}
Future<bool> pickReceipt({bool pdf = false}) async => !pdf; // a PDF that cannot be read

/// Something light in front of something dark.
Future<Photo?> pickPhoto() async {
  const wide = 120, high = 160;
  final rgba = Uint8List(wide * high * 4);
  for (var i = 0; i < wide * high; i++) {
    final x = i % wide - 60, y = i ~/ wide - 75, near = x * x + y * y < 1600;
    rgba.setAll(i * 4, near ? [230, 190 - x, 160 + y, 255] : const [20, 40, 30, 255]);
  }
  return Photo(wide, high, rgba);
}
Future<String> request(String method, String path, String? body) async => throw UnimplementedError();
