import 'dart:js_interop';
import 'dart:typed_data';

import 'package:video_player/video_player.dart';
import 'package:web/web.dart' as web;

VideoPlayerController createVideoController(String url) => VideoPlayerController.networkUrl(Uri.parse(url));

/// Web: wrap the bytes in a Blob URL (valid for this session).
String? videoUrlFromPick(Uint8List bytes, String? path) {
  final blob = web.Blob(<JSAny>[bytes.toJS].toJS, web.BlobPropertyBag(type: 'video/mp4'));
  return web.URL.createObjectURL(blob);
}
