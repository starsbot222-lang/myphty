import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sayt/love/compose_screen.dart';
import 'package:sayt/love/greeting.dart';
import 'package:sayt/love/live.dart';
import 'package:sayt/love/seasons_screen.dart';
import 'package:sayt/love/server.dart';
import 'package:sayt/love/story_screen.dart';
import 'package:sayt/love/strings.dart';
import 'package:sayt/love/sung.dart';

/// The stories that are told to the end only after the answer.
void main() {
  tearDown(() => LiveScene.there = true);

  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(390, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  Future<void> run(WidgetTester t, int ms) async {
    for (var i = 0; i < ms; i += 50) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  LiveGuide guide(WidgetTester t) => t.widget<LiveScene>(find.byType(LiveScene)).guide;

  test('the stories survive the server, and the browser agrees with the app on the times', () {
    final page = File('web/index.html').readAsStringSync();
    for (final tale in tales) {
      final back = Greeting.fromJson(jsonDecode(jsonEncode(Greeting(name: 'Madina', tale: tale).toJson())) as Map<String, dynamic>);
      expect((back.tale, back.seasons, back.birthday), (tale, false, false));
      expect(File('assets/stories/$tale.webp').existsSync(), isTrue);
      expect(page.indexOf('src="$tale.js"'), greaterThan(page.indexOf('src="paris.js"')));
      final js = File('web/$tale.js').readAsStringSync();
      double at(String name) => double.tryParse(name) ?? double.parse(RegExp('\\b$name = ([0-9.e]+)').firstMatch(js)!.group(1)!);
      final parts = [for (final p in RegExp(r'PARTS = \[([^\]]+)\]').firstMatch(js)!.group(1)!.split(',')) at(p.trim())];
      final (parts: ours, :over) = livePlaces[tale]!;
      expect(parts.sublist(0, parts.length - 1), ours);
      expect(parts.last, at('YES'));
      expect(over, at('STAY'));
      expect(ours, contains(11.8)); // the chorus
      // The thread goes with the song that all the others share.
      expect(File('web/music/$tale.m4a').existsSync(), tale != 'thread');
    }
  });

  test('what is written in the heart keeps to the song', () {
    final js = File('web/yours.js').readAsStringSync();
    final lit = [for (final n in RegExp(r'SUNG = \[([^\]]+)\]').firstMatch(js)!.group(1)!.split(',')) double.parse(n)];
    expect(lit, [for (final line in sungAt.skip(1)) line.first]); // the light runs over the words as they are sung
    expect(sungAt.first.last, 11.8); // the halves meet on "yours"
    for (final ru in [false, true]) {
      final lines = sungLines(S(ru));
      for (final (i, line) in lines.indexed) {
        final times = [for (final (at, _) in [...line.small, ...line.large]) at];
        expect(times, [...times]..sort());
        expect(line.to, greaterThan(times.last));
        if (i > 0) expect(times.first, greaterThanOrEqualTo(lines[i - 1].to)); // one at a time
      }
    }
  });

  testWidgets('the heart: the name stays below, and the words come as they are sung', (t) async {
    phone(t);
    await t.pumpWidget(MaterialApp(home: storyOf(const Greeting(name: 'Madina', tale: 'yours'))));
    await run(t, 1000);
    expect([find.text('Madina'), find.text('Boshlash uchun yurakni bosing')], everyElement(findsOneWidget));
    await t.tap(find.byKey(const ValueKey('record')));
    await run(t, 4200);
    expect([find.text('Madina'), find.text('Yuragimning yarmi'), find.text('menda')], everyElement(findsOneWidget));
    await run(t, 7900); // the chorus
    expect([find.text('Madina'), find.text('I wanna'), find.text('be yours')], everyElement(findsOneWidget));
    await run(t, 21000);
    expect(find.text('Endi bitta yurakmiz'), findsOneWidget);
    expect(guide(t).part, livePlaces['yours']!.parts.length);
    expect(t.takeException(), isNull);
  });

  for (final (tale, hint, lines, end) in [
    ('sands', 'Boshlash uchun qum soatini bosing', [(5000, 'Seni uzoq izladim'), (4000, 'Har yo‘l senga olib keldi'), (12500, 'Va nihoyat seni topdim')], 'Endi vaqt bizniki'),
    ('thread', 'Boshlash uchun qizil ipni bosing', [(2000, 'Har bir qalbning qizil ipi bor'), (3600, 'U adashadi, chigallashadi…'), (4000, 'lekin hech qachon uzilmaydi'), (12600, 'Meniki senga olib keldi')], 'Endi bir umrga birgamiz'),
    ('knight', 'Boshlash uchun ritsarni bosing', [(4200, 'Malikasi o‘zga bilan ketdi'), (3500, 'Ikki tomchi yosh…'), (13800, 'Sen ketding, xotirang qoldi')], 'Seni kutgan edim'),
  ]) {
    testWidgets('$tale: what is told, and what comes of the answer', (t) async {
      phone(t);
      var yes = 0;
      await t.pumpWidget(MaterialApp(
          home: storyOf(Greeting(name: 'Madina', tale: tale, letter: 'Salom', question: 'Meni sevasanmi?', since: DateTime(2025)), onYes: () => yes++)));
      await run(t, 1000);
      expect(find.text(hint), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('record')));
      for (final (after, line) in lines) {
        await run(t, after);
        expect(find.text(line), findsOneWidget, reason: line);
      }
      await run(t, 9500);
      expect(find.text(tale == 'knight' ? 'kun sensiz' : 'kun birgamiz'), findsOneWidget);
      await run(t, 20000);
      expect(find.text('Meni sevasanmi?'), findsOneWidget);
      expect(guide(t).part, lessThan(livePlaces[tale]!.parts.length));
      await t.tap(find.text('Ha'));
      await run(t, 4000);
      expect((yes, guide(t).part, guide(t).mood.show, guide(t).mood.dim), (1, livePlaces[tale]!.parts.length, true, 1));
      expect(find.text(end), findsOneWidget);
      await t.tap(find.text('Qayta ko‘rish'));
      await run(t, 1000);
      expect(find.text(hint), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('a tap leads from part to part, and the story ends without a question too', (t) async {
    phone(t);
    await t.pumpWidget(MaterialApp(home: storyOf(const Greeting(name: 'Madina', tale: 'knight', lang: 'ru'))));
    await run(t, 500);
    await t.tap(find.byKey(const ValueKey('record')));
    await run(t, 500);
    for (var i = 0; i < 6; i++) {
      await t.tapAt(const Offset(300, 400));
      await run(t, 700);
    }
    await run(t, 3500);
    expect(find.text('Прощай…'), findsOneWidget); // and nobody comes
    expect(guide(t).part, 5);
    expect(find.text('Закрыть'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('where it cannot be drawn the letter takes its place', (t) async {
    phone(t);
    LiveScene.there = false;
    await t.pumpWidget(MaterialApp(home: storyOf(const Greeting(name: 'Madina', tale: 'sands'))));
    await run(t, 500);
    expect(find.byType(StoryScreen), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a story of parting: "no" can be pressed, and nothing speaks of love', (t) async {
    phone(t);
    for (final ru in [false, true]) {
      final s = S(ru);
      for (final text in [s.aKnight, s.sheLeft, s.twoTears, s.youLeft, s.beHappy, s.waited, s.farewell, s.apartHint, ...s.questionsApart, for (final (a, b) in s.lettersApart) '$a $b']) {
        expect(text.toLowerCase(), isNot(matches(RegExp('sev|люб'))));
      }
    }
    var yes = 0;
    await t.pumpWidget(MaterialApp(home: storyOf(const Greeting(name: 'Madina', tale: 'knight', question: 'Qaytasanmi?'), onYes: () => yes++)));
    await run(t, 500);
    await t.tap(find.byKey(const ValueKey('record')));
    await run(t, 500);
    for (var i = 0; i < 6; i++) {
      await t.tapAt(const Offset(300, 400));
      await run(t, 700);
    }
    expect(find.text('Qaytasanmi?'), findsOneWidget);
    await t.tap(find.text('Yo‘q'));
    await run(t, 4000);
    expect(find.text('Alvido…'), findsOneWidget);
    expect((yes, guide(t).part), (0, 5));
    expect(t.takeException(), isNull);
  });

  testWidgets('where the knight cannot be drawn nobody says "I love you" instead', (t) async {
    phone(t);
    LiveScene.there = false;
    await t.pumpWidget(MaterialApp(home: storyOf(const Greeting(name: 'Madina', tale: 'knight', letter: 'Salom'))));
    await run(t, 1000);
    expect([find.byType(StoryScreen), find.byType(LiveScene)], everyElement(findsNothing));
    await t.tap(find.byKey(const ValueKey('record')));
    await run(t, 4000);
    expect(find.textContaining('Salom', findRichText: true), findsWidgets);
    expect(t.takeException(), isNull);
  });

  testWidgets('they belong to Pro and take no gifts', (t) async {
    phone(t);
    final send = Server.send;
    addTearDown(() => Server.send = send);
    Server.send = (method, path, body) async => '200\n${jsonEncode({'free': false, 'price': 15000, 'bouquet': 10000, 'order': null})}';
    await Server.loadAccount();
    await t.pumpWidget(const MaterialApp(home: ComposeScreen(name: 'Madina', lang: 'uz')));
    await run(t, 300);
    expect(find.byKey(const ValueKey('roses')), findsOneWidget);
    for (final tale in [...tales.difference({'knight'}), 'knight']) {
      await t.ensureVisible(find.byKey(ValueKey('story $tale')));
      await run(t, 100);
      await t.tap(find.byKey(ValueKey('story $tale')));
      await run(t, 300);
      expect([for (final gift in ['flowers', 'roses', 'portrait']) find.byKey(ValueKey(gift))], everyElement(findsNothing));
      expect(find.text('Havola yaratish · 25\u00A0000\u00A0so‘m'), findsOneWidget);
    }
    // The form speaks of parting only where the story does.
    expect([find.text('Qaytasanmi?'), find.textContaining('Qachondan beri ayrisiz?', findRichText: true)], everyElement(findsOneWidget));
    expect(find.text('Meni sevasanmi?'), findsNothing);
    Server.account.value = null;
    expect(t.takeException(), isNull);
  });
}
