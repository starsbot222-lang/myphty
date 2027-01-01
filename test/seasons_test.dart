import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sayt/love/book.dart';
import 'package:sayt/love/compose_screen.dart';
import 'package:sayt/love/greeting.dart';
import 'package:sayt/love/live.dart';
import 'package:sayt/love/rose.dart';
import 'package:sayt/love/seasons_screen.dart';
import 'package:sayt/love/server.dart';
import 'package:sayt/love/story_screen.dart';
import 'package:sayt/love/word_field.dart';

/// The fourth love story: a record, and the four seasons on it.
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
    const g = Greeting(name: 'Madina', seasons: true, roses: 'ac');
    final back = Greeting.fromJson(jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>);
    expect((back.seasons, back.paris, back.space, back.birthday, back.roses), (true, false, false, false, 'ac'));
    expect(File('assets/stories/seasons.webp').existsSync(), isTrue);
  });

  test('the browser and the app agree on when what happens', () {
    final js = File('web/seasons.js').readAsStringSync();
    double at(String name) => double.parse(RegExp('\\b$name = ([0-9.]+)').firstMatch(js)!.group(1)!);
    final (:parts, :over) = livePlaces['seasons']!;
    for (var i = 1; i < 5; i++) {
      expect(parts[i], closeTo(at('YEAR0') + (i - 1) * at('LONG'), 1e-9));
    }
    expect(over, at('STAY'));
    expect(at('CHORUS') * 1000, revealTime.inMilliseconds + gatherTime.inMilliseconds);
    final page = File('web/index.html').readAsStringSync();
    expect(page.indexOf('src="seasons.js"'), greaterThan(page.indexOf('src="paris.js"')));
  });

  testWidgets('the year goes by, then all that was written comes in front of it', (t) async {
    phone(t);
    var yes = 0;
    await t.pumpWidget(MaterialApp(
        home: storyOf(Greeting(name: 'Madina', seasons: true, letter: 'Salom', question: 'Meni sevasanmi?', since: DateTime(2025)), onYes: () => yes++)));
    await run(t, 2500);
    expect(find.text('Boshlash uchun plastinkani bosing'), findsOneWidget);
    expect(find.byType(WordField), findsNothing);
    await t.tap(find.byKey(const ValueKey('record')));
    await run(t, 6500);
    expect(find.text('Sen bilan har fasl go‘zal'), findsOneWidget);
    expect(said('Я тебя люблю'), findsNothing);
    await run(t, 6000); // the chorus
    expect(said('Я тебя люблю'), findsOneWidget);
    await run(t, 1500);
    expect(said('Men seni sevaman'), findsOneWidget);
    await run(t, 16500);
    expect(find.text('kun birgamiz'), findsOneWidget);
    expect(guide(t).mood.text, '${daysBetween(DateTime(2025), DateTime.now())}');
    await run(t, 10000);
    expect((guide(t).mood.text, guide(t).mood.dim < .5), ('', true));
    await run(t, 10000);
    expect(find.text('Meni sevasanmi?'), findsOneWidget);
    await t.tap(find.text('Ha'));
    await run(t, 4000);
    // There is no book, no rose and nothing else, only the same scene.
    expect((yes, guide(t).mood.show, guide(t).mood.dim), (1, true, 1));
    expect(find.text('Men seni sevaman'), findsOneWidget);
    expect([find.byType(Rose), find.byType(WordField)], everyElement(findsNothing));
    await t.tap(find.text('Qayta ko‘rish'));
    await run(t, 1000);
    expect(find.text('Boshlash uchun plastinkani bosing'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a tap leads from season to season, and back from the letter', (t) async {
    phone(t);
    await t.pumpWidget(MaterialApp(home: storyOf(const Greeting(name: 'Madina', seasons: true, letter: 'Salom'))));
    await run(t, 500);
    await t.tap(find.byKey(const ValueKey('record')));
    await run(t, 500);
    for (var i = 0; i < 5; i++) {
      await t.tapAt(right); // four seasons, and then the letter
      await run(t, 700);
    }
    expect(guide(t).mood.dim, lessThan(.5));
    await t.tapAt(left);
    await run(t, 700);
    expect(guide(t).mood.dim, 1);
    await run(t, 6500); // the winter goes by once more
    expect(guide(t).mood.dim, lessThan(.5));
    await run(t, 14000); // without a question it ends by itself
    expect(find.text('Men seni sevaman'), findsOneWidget);
    expect(find.text('Yopish'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('where it cannot be drawn the letter takes its place', (t) async {
    phone(t);
    LiveScene.there = false;
    await t.pumpWidget(MaterialApp(home: storyOf(const Greeting(name: 'Madina', seasons: true))));
    await run(t, 500);
    expect(find.byType(StoryScreen), findsOneWidget);
    expect(t.widget<WordField>(find.byType(WordField)).shape, FieldShape.envelope);
    expect(t.takeException(), isNull);
  });

  testWidgets('it takes the roses, but neither the bouquet nor the portrait', (t) async {
    phone(t);
    final send = Server.send;
    addTearDown(() => Server.send = send);
    Server.send = (method, path, body) async => '200\n${jsonEncode({'free': false, 'price': 15000, 'bouquet': 10000, 'order': null})}';
    await Server.loadAccount();
    await t.pumpWidget(const MaterialApp(home: ComposeScreen(name: 'Madina', lang: 'uz')));
    await run(t, 300);
    Finder gift(String name) => find.byKey(ValueKey(name));
    expect([gift('flowers'), gift('roses'), gift('portrait')], everyElement(findsOneWidget));
    await t.ensureVisible(find.byKey(const ValueKey('story seasons')));
    await run(t, 100);
    await t.tap(find.byKey(const ValueKey('story seasons')));
    await run(t, 300);
    expect(gift('roses'), findsOneWidget);
    expect([gift('flowers'), gift('portrait')], everyElement(findsNothing));
    expect(find.text('Havola yaratish · 25\u00A0000\u00A0so‘m'), findsOneWidget);
    Server.account.value = null;
    expect(t.takeException(), isNull);
  });
}
