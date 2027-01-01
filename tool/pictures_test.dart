import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sayt/love/flowers.dart';
import 'package:sayt/love/greeting.dart';
import 'package:sayt/love/ready.dart';
import 'package:sayt/love/word_field.dart';

/// Takes the pictures that the pages with flowers show. Run tool/pictures.py,
/// which calls this, whenever flowers.dart or ready.dart change.
void main() => testWidgets('pictures', (t) async {
      await t.runAsync(() async {
        final font = File('assets/fonts/CormorantGaramond-Italic.ttf').readAsBytesSync();
        await (FontLoader('Cormorant')..addFont(Future.value(ByteData.sublistView(font)))).load();
      });
      t.view.physicalSize = const Size(780, 1560);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      final part = int.parse(Platform.environment['PART'] ?? '0'), parts = int.parse(Platform.environment['PARTS'] ?? '1');
      final all = [
        for (final (i, r) in readyBouquets.indexed) ('${i + 1}', r.stems),
        for (final (i, f) in flowers.indexed) ('kind$i', [(i, f.tone)]),
      ];
      for (final (i, (name, stems)) in all.indexed) {
        if (i % parts != part) continue;
        final key = GlobalKey();
        Widget app(FieldShape shape) => MaterialApp(
            debugShowCheckedModeBanner: false,
            home: RepaintBoundary(
                key: key, child: WordField(key: ValueKey(name), palette: palettes[0], shape: shape, bouquet: stems, center: const Alignment(0, -.2))));
        await t.pumpWidget(app(FieldShape.heart));
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 40));
        }
        await t.pumpWidget(app(FieldShape.bouquet));
        for (var i = 0; i < 160; i++) {
          await t.pump(const Duration(milliseconds: 40));
        }
        await t.runAsync(() async {
          final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 3);
          final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
          File('build/pictures/$name.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(png.buffer.asUint8List());
        });
        await t.pumpWidget(const SizedBox());
      }
    }, timeout: const Timeout(Duration(minutes: 5)));
