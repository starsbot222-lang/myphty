import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../model/project.dart';
import '../platform/video_source.dart';

Future<Uint8List?> pickImageBytes() async {
  try {
    final f = await FilePicker.pickFile(type: FileType.image);
    return f == null ? null : await f.readAsBytes();
  } catch (_) {
    return null;
  }
}

Future<String?> pickSvgText() async {
  try {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['svg']);
    if (f == null) return null;
    return utf8.decode(await f.readAsBytes(), allowMalformed: true);
  } catch (_) {
    return null;
  }
}

/// Returns a playable URL for a picked video (blob URL on web, file URI natively).
Future<String?> pickVideoUrl() async {
  try {
    final f = await FilePicker.pickFile(type: FileType.video);
    if (f == null) return null;
    final bytes = f.path == null ? await f.readAsBytes() : Uint8List(0);
    return videoUrlFromPick(bytes, f.path);
  } catch (_) {
    return null;
  }
}

Future<void> exportProject(BuildContext context, Project p) async {
  final json = const JsonEncoder.withIndent(' ').convert(p.toJson(includeAssets: true));
  try {
    final safe = p.name.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
    await FilePicker.saveFile(
      fileName: '${safe.isEmpty ? 'greeting' : safe}.json',
      bytes: Uint8List.fromList(utf8.encode(json)),
      mimeType: 'application/json',
    );
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: json));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saving unavailable — project JSON copied to clipboard')));
    }
  }
}

Future<Project?> importProject(BuildContext context) async {
  try {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['json']);
    if (f == null) return null;
    final m = jsonDecode(utf8.decode(await f.readAsBytes())) as Map;
    return Project.fromJson(m);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not import project: $e')));
    }
    return null;
  }
}

Future<String?> askText(BuildContext context, String title, {String initial = '', bool multiline = false, String? hint}) {
  final ctl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 460,
        child: TextField(
          controller: ctl,
          autofocus: true,
          minLines: multiline ? 4 : 1,
          maxLines: multiline ? 12 : 1,
          decoration: InputDecoration(hintText: hint),
          onSubmitted: multiline ? null : (v) => Navigator.pop(ctx, v),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('OK')),
      ],
    ),
  );
}
