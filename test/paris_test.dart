import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sayt/love/book.dart';
import 'package:sayt/love/compose_screen.dart';
import 'package:sayt/love/greeting.dart';
import 'package:sayt/love/live.dart';
import 'package:sayt/love/rose.dart';
import 'package:sayt/love/server.dart';
import 'package:sayt/love/story_screen.dart';
import 'package:sayt/love/word_field.dart';

/// The third love story, which leads into a snow globe with Paris in it.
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

  Finder said(String text) => find.byWidgetPredicate((w) => w is Semantics && w.properties.label == text);
  LiveGuide guide(WidgetTester t) => t.widget<LiveScene>(find.byType(LiveScene)).guide;
  const right = Offset(300, 400), left = Offset(40, 400);

  test('the story survives the server', () {
    const g = Greeting(name: 'Madina', paris: true);
    final back = Greeting.fromJson(jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>);
    expect((back.paris, back.space, back.birthday), (true, false, false));
    expect(Greeting.fromJson(const Greeting(name: 'Madina', space: true).toJson()).paris, isFalse);
    expect(File('assets/stories/paris.webp').existsSync(), isTrue);
  });

  test('the browser and the app agree on when what happens', () {
    final js = File('web/paris.js').readAsStringSync();
    double at(String name) => double.parse(RegExp('\\b$name = ([0-9.]+)').firstMatch(js)!.group(1)!);
    final (:parts, :over) = livePlaces['paris']!;
    expect(parts, [0, at('MEET'), at('RING'), at('CHORUS'), closeTo(at('LIFT') + 1.6, 1e-9)]);
    expect(over, at('STAY'));
    expect(js, contains('var PARTS = [0, MEET, RING, CHORUS, LIFT + 1.6];'));
    expect(parts.length, ParisPart.values.length);
    // The chorus is where it is in the other stories.
    expect(at('CHORUS') * 1000, revealTime.inMilliseconds + gatherTime.inMilliseconds);
    expect(File('web/index.html').readAsStringSync(), contains('<script src="paris.js" defer></script>'));
  });

  testWidgets('from the globe to the ring, the name and the balloon, then on to the letter', (t) async {
    phone(t);
    await t.pumpWidget(MaterialApp(home: StoryScreen(greeting: Greeting(name: 'Madina', paris: true, letter: 'Salom', question: 'Meni sevasanmi?', since: DateTime(2025)))));
    await run(t, 3000);
    expect(find.text('Parijga borish uchun ismni bosing'), findsOneWidget);
    expect(find.byType(WordField), findsNothing); // no work for what is not seen
    await t.tapAt(const Offset(195, 540)); // the name on the globe
    await run(t, 3500);
    expect(find.text('Parij. Faqat sen va men'), findsOneWidget);
    await run(t, 4000); // the two of them, and nothing is said
    expect(find.text('Parij. Faqat sen va men'), findsNothing);
    expect([for (final p in ['Я тебя люблю', 'Men seni sevaman']) said(p)], everyElement(findsNothing));
    await run(t, 5500); // the chorus
    expect(said('Я тебя люблю'), findsOneWidget);
    await run(t, 1700);
    expect(said('Men seni sevaman'), findsOneWidget);
    await run(t, 3500);
    expect(said('Seni seviyorum'), findsOneWidget);
    await run(t, 5000); // the balloon
    expect(said('Je t’aime'), findsOneWidget);
    await run(t, 7800);
    expect(find.text('kun birgamiz'), findsOneWidget);
    expect(guide(t).mood.text, '${daysBetween(DateTime(2025), DateTime.now())}');
    expect(find.text('mening sevgim'), findsNothing); // the name has been told
    await run(t, 10000);
    expect((guide(t).mood.text, guide(t).mood.dim < .5), ('', true)); // the letter can be read
    await run(t, 10000);
    expect(find.text('Meni sevasanmi?'), findsOneWidget);
    await t.tap(find.text('Ha'));
    await run(t, 4500);
    expect([find.byType(Rose), find.text('Men seni sevaman')], everyElement(findsOneWidget));
    expect(find.byType(LiveScene), findsNothing);
    await t.tap(find.text('Qayta ko‘rish'));
    await run(t, 1000);
    expect(find.text('Parijga borish uchun ismni bosing'), findsOneWidget);
    expect(find.byType(LiveScene), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a tap leads on, or back, and the flowers have their own picture', (t) async {
    phone(t);
    await t.pumpWidget(const MaterialApp(home: StoryScreen(greeting: Greeting(name: 'Madina', paris: true, lang: 'ru', letter: 'Привет', bouquet: [(0, 0)]))));
    await run(t, 500);
    await t.tap(find.byKey(const ValueKey('seal')));
    await run(t, 500);
    for (var i = 0; i < 3; i++) {
      await t.tapAt(right); // the couple, the ring, the name
      await run(t, 600);
    }
    expect(said('Я тебя люблю'), findsOneWidget);
    await t.tapAt(left);
    await run(t, 600);
    expect(said('Я тебя люблю'), findsNothing);
    await run(t, 3100); // from the ring the name comes by itself
    expect(said('Я тебя люблю'), findsOneWidget);
    await t.tapAt(right);
    await run(t, 600);
    await t.tapAt(right); // past the balloon
    await run(t, 800);
    expect(guide(t).mood.show, isTrue);
    expect(find.byType(WordField), findsNothing);
    await t.tapAt(right);
    await run(t, 800);
    expect(find.text('Этот цветок для тебя'), findsOneWidget);
    expect(guide(t).mood.show, isFalse);
    expect(t.widget<WordField>(find.byType(WordField)).shape, FieldShape.bouquet);
    await t.tapAt(left);
    await run(t, 800);
    await t.tapAt(left); // back from the letter one is at the balloon
    await run(t, 800);
    expect(guide(t).mood.show, isTrue);
    await run(t, 11000);
    expect(guide(t).mood.dim, lessThan(.5)); // and from there it goes on to the letter
    expect(t.takeException(), isNull);
  });

  testWidgets('where Paris cannot be shown the letter takes its place', (t) async {
    phone(t);
    LiveScene.there = false;
    await t.pumpWidget(const MaterialApp(home: StoryScreen(greeting: Greeting(name: 'Madina', paris: true, question: 'Meni sevasanmi?'))));
    await run(t, 1000);
    expect(t.widget<WordField>(find.byType(WordField)).shape, FieldShape.envelope);
    await t.tap(find.byKey(const ValueKey('seal')));
    await run(t, revealTime.inMilliseconds + 2000);
    expect(said('Я тебя люблю'), findsOneWidget);
    await run(t, 15000);
    expect(find.text('mening sevgim'), findsOneWidget); // with the name after the heart, as always
    expect(t.takeException(), isNull);
  });

  testWidgets('it belongs to Pro: it costs what the gifts cost, and is not offered where they are not sold', (t) async {
    phone(t);
    var extras = 10000 as int?;
    final asked = <String>[];
    Server.send = (method, path, body) async {
      asked.add('$method $path ${body ?? ''}');
      final answer = path == 'api/me'
          ? {'free': false, 'price': 15000, 'bouquet': extras, 'order': null}
          : {'id': 1, 'name': 'Madina', 'status': 'unpaid', 'price': 25000, 'card': '8600', 'holder': 'A', 'link': '', 'invitation': '', 'sent': false};
      return '200\n${jsonEncode(answer)}';
    };
    await Server.loadAccount();
    await t.pumpWidget(const MaterialApp(home: ComposeScreen(name: 'Madina', lang: 'uz')));
    await run(t, 300);
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await run(t, 100);
      await t.tap(f);
      await run(t, 700);
    }

    expect([find.text('Parijdagi “Ha”'), find.text('Koinotdagi yagonam'), find.text('To‘rt fasl sen bilan'), find.text('Oltin qumlar'), find.text('Ritsar va ayriliq')], everyElement(findsOneWidget));
    expect(find.text('PRO'), findsNWidgets(7));
    expect(find.textContaining('25\u00A0000'), findsNothing);
    await tap(find.byKey(const ValueKey('story paris')));
    expect(find.text('Havola yaratish · 25\u00A0000\u00A0so‘m'), findsOneWidget);
    await tap(find.text('Ko‘rib chiqish')); // looking is free
    expect(find.byType(LiveScene), findsOneWidget);
    Navigator.pop(t.element(find.byType(StoryScreen)));
    await run(t, 700);
    await tap(find.textContaining('Havola yaratish'));
    final sent = asked.lastWhere((a) => a.startsWith('POST api/orders '));
    expect((jsonDecode(sent.substring('POST api/orders '.length)) as Map)['kind'], 'paris');

    extras = null;
    await Server.loadAccount();
    await t.pumpWidget(const MaterialApp(home: ComposeScreen(key: ValueKey(1), name: 'Madina', lang: 'uz')));
    await run(t, 300);
    expect(find.text('Parijdagi “Ha”'), findsNothing);
    expect(find.text('Koinotdagi yagonam'), findsNothing);
    expect([find.text('Oltin qumlar'), find.text('Ritsar va ayriliq')], everyElement(findsNothing));
    expect(find.text('Yurak maktubi'), findsOneWidget);
    Server.account.value = null;
    expect(t.takeException(), isNull);
  });
}
