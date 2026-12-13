import 'dart:io';
import 'dart:typed_data';

import 'package:video_player/video_player.dart';

VideoPlayerController createVideoController(String url) {
  if (url.startsWith('file://')) {
    return VideoPlayerController.file(File(Uri.parse(url).toFilePath()));
  }
  return VideoPlayerController.networkUrl(Uri.parse(url));
}

/// Native: prefer the picked file's path.
String? videoUrlFromPick(Uint8List bytes, String? path) => path == null ? null : Uri.file(path).toString();
