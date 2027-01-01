import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sayt/love/greeting.dart';
import 'package:sayt/love/phrases.dart';
import 'package:sayt/love/word_field.dart';

/// Takes the two pictures by which one chooses a love story. Run
/// `python tool/pictures.py stories`, which calls this, when those look different.
void main() => testWidgets('stories', (t) async {
      await t.runAsync(() async {
        final font = File('assets/fonts/CormorantGaramond-Italic.ttf').readAsBytesSync();
        await (FontLoader('Cormorant')..addFont(Future.value(ByteData.sublistView(font)))).load();
      });
      t.view.physicalSize = const Size(780, 1560);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      // Only the letters that this font has.
      final words = [for (final p in phrases) if (RegExp(r'^[\u0000-\u024F\u0400-\u052F\u2018\u2019]+$').hasMatch(p.$1)) p];
      for (final (name, shape, wait) in [('letter', FieldShape.envelope, 7000), ('space', FieldShape.space, 0)]) {
        final key = GlobalKey();
        await t.pumpWidget(MaterialApp(
            debugShowCheckedModeBanner: false,
            home: RepaintBoundary(key: key, child: WordField(key: ValueKey(name), palette: palettes[0], shape: shape, words: words, center: const Alignment(0, -.16)))));
        for (var i = 0; i < 60; i++) {
          await t.pump(const Duration(milliseconds: 50));
        }
        if (wait > 0) {
          await t.tap(find.byKey(const ValueKey('seal')));
          for (var i = 0; i < wait; i += 50) {
            await t.pump(const Duration(milliseconds: 50));
          }
        }
        await t.runAsync(() async {
          final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 3);
          final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
          File('build/pictures/story-$name.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(png.buffer.asUint8List());
        });
        await t.pumpWidget(const SizedBox());
      }
    }, timeout: const Timeout(Duration(minutes: 2)));
