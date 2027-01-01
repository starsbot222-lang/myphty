import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sayt/love/book.dart';
import 'package:sayt/love/compose_screen.dart';
import 'package:sayt/love/fonts.dart';
import 'package:sayt/love/greeting.dart';
import 'package:sayt/love/rose.dart';
import 'package:sayt/love/server.dart';
import 'package:sayt/love/space.dart';
import 'package:sayt/love/story_screen.dart';
import 'package:sayt/love/voyage.dart';
import 'package:sayt/love/word_field.dart';

/// The second love story, which flies through space.
void main() {
  const phoneSize = Size(390, 780);

  void phone(WidgetTester t) {
    t.view.physicalSize = phoneSize;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  Future<void> run(WidgetTester t, int ms) async {
    for (var i = 0; i < ms; i += 50) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Finder said(String text) => find.byWidgetPredicate((w) => w is Semantics && w.properties.label == text);
  final inside = revealTime.inMilliseconds + 50;

  test('the story survives the server, and old links have the first one', () {
    const g = Greeting(name: 'Madina', space: true, question: 'Meni sevasanmi?');
    final back = Greeting.fromJson(jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>);
    expect((back.space, back.birthday), (true, false));
    expect(back.toJson(), g.toJson());
    final old = Greeting.fromJson(const Greeting(name: 'Madina').toJson());
    expect((old.space, old.birthday), (false, false));
    expect(Greeting.fromJson(const Greeting(name: 'Madina').toJson()..remove('kind')).space, isFalse);
    expect([for (final n in ['letter', 'space']) File('assets/stories/$n.webp').existsSync()], [true, true]);
  });

  test('one passes every planet once, from the sun outwards, and lands on the Earth', () {
    expect(voyageWorlds.toSet(), World.values.toSet());
    expect(voyageWorlds.length, World.values.length);
    expect((voyageWorlds.first, voyageWorlds.last), (World.sun, World.earth));
    for (var i = 0; i < voyageWorlds.length; i++) {
      expect(worldAt(reachedAt(i) + .01), i);
    }
    final end = voyageTime.inMilliseconds / 1000;
    expect(worldAt(end), voyageWorlds.length - 1);
    expect(end - reachedAt(voyageWorlds.length - 1), greaterThan(5)); // time to read what is said there
    for (var t = 0.0; t < end; t += .1) {
      expect(Voyage.flown(t + .1), greaterThan(Voyage.flown(t)), reason: '$t'); // never backwards
    }
  });

  test('every world has colours of its own, and one’s home faces the viewer', () {
    final globes = [for (final w in World.values) Globe(w, 100)];
    for (final g in globes) {
      for (final _ in g.colour()) {}
      expect(g.coloured, isTrue, reason: g.world.name);
    }
    final earth = globes.firstWhere((g) => g.world == World.earth);
    for (var t = 0.0; t < 6; t++) {
      expect(earth.spot(41.5, 64.5, t).distance, lessThan(.75), reason: '$t');
    }
  });

  test('the galaxy has two arms full of words, none on top of another', () {
    final galaxy = Galaxy.of([for (final (i, l) in [2.6, 3.4, 4.5, 6.0, 7.5].indexed) (i, l)], 200);
    while (galaxy.step()) {}
    final words = galaxy.words;
    expect(words.length, inInclusiveRange(200, 900));
    expect({for (final w in words) w.phrase}.length, 5);
    for (final (i, a) in words.indexed) {
      expect(a.far, lessThan(1.15));
      for (final b in words) {
        if (identical(a, b)) continue;
        // No letter of the one lies under the other.
        for (var k = 0; k < 27; k++) {
          final x = a.long * .95 * (k % 9 / 8 - .5), y = a.high * .6 * (k ~/ 9 / 2 - .5);
          final dx = a.u + x * cos(a.turn) - y * sin(a.turn) - b.u, dy = a.v + x * sin(a.turn) + y * cos(a.turn) - b.v;
          final along = dx * cos(b.turn) + dy * sin(b.turn), over = dy * cos(b.turn) - dx * sin(b.turn);
          expect(along.abs() < b.long * .48 && over.abs() < b.high * .3, isFalse, reason: '$i');
        }
      }
    }
    // Unwound, the bright ones lie in two opposite places.
    var x = 0.0, y = 0.0, all = 0.0;
    for (final w in words.where((w) => w.far > .25 && w.alpha > .6)) {
      final a = 2 * (atan2(w.v, w.u) - log(w.far) / tan(.33));
      x += cos(a);
      y += sin(a);
      all++;
    }
    expect(sqrt(x * x + y * y) / all, greaterThan(.6));
  });

  test('the words round the galaxy and in the tunnel do not run into each other', () {
    for (final size in const [phoneSize, Size(1280, 720)]) {
      for (final (long, time, press) in [for (final l in [3.0, 6.0, 11.0]) ...[(l, 3.0, 0.0), (l, 61.7, 1.2), (l, 9.0, 5.0), (l, 9.0, 7.7), (l, 9.0, 10.0)]]) {
        final seats = [
          for (var i = 0; i < 950; i++)
            if (press < Voyage.tunnel ? Voyage.adrift(i, long, time, press, size) : Voyage.wall(i, long, press, size) case final s
                when s.alpha > .1 && s.x.abs() < size.width && s.y.abs() < size.height)
              s,
        ];
        expect(seats.length, greaterThan(60));
        for (final (i, a) in seats.indexed) {
          for (final b in seats.skip(i + 1)) {
            final dx = b.x - a.x, dy = b.y - a.y, along = dx * cos(a.turn) + dy * sin(a.turn), over = dy * cos(a.turn) - dx * sin(a.turn);
            final clash = along.abs() < (a.size + b.size) / 2 * long * .8 && over.abs() < (a.size + b.size) / 2 * .55;
            expect(clash, isFalse, reason: '$size $press long $long: ${a.x}, ${a.y} and ${b.x}, ${b.y}');
          }
        }
      }
    }
  });

  testWidgets('one enters the galaxy and comes out at the sun in time with the song', (t) async {
    phone(t);
    await t.pumpWidget(const MaterialApp(home: StoryScreen(greeting: Greeting(name: 'Madina', space: true))));
    await run(t, 1500);
    expect([find.text('Madina'), find.text('Kirish uchun galaktikani bosing')], everyElement(findsOneWidget));
    await t.tap(find.byKey(const ValueKey('seal')));
    await run(t, 3000);
    expect(find.text('Seni butun koinotdan izladim'), findsOneWidget);
    await run(t, inside - 3200);
    expect(find.byKey(const ValueKey('seal')), findsOneWidget);
    await run(t, 300);
    expect(find.byKey(const ValueKey('seal')), findsNothing);
    expect(said('Я тебя люблю'), findsNothing);
    await run(t, 1400); // as the chorus starts
    expect(said('Я тебя люблю'), findsOneWidget);
    await run(t, 2700);
    expect(said('Men seni sevaman'), findsOneWidget);
    expect(said('Я тебя люблю'), findsNothing);
    await run(t, 19700);
    expect(find.text('Va Yerda topdim'), findsOneWidget);
    await run(t, 4700);
    expect(find.text('mening sevgim'), findsOneWidget);
    expect(find.text('Va Yerda topdim'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a tap leads to the next planet, or back, and at last to the name', (t) async {
    phone(t);
    final g = Greeting(name: 'Madina', space: true, lang: 'ru', question: 'Ты меня любишь?', since: DateTime(2025));
    await t.pumpWidget(MaterialApp(home: StoryScreen(greeting: g)));
    await run(t, 500);
    await t.tap(find.byKey(const ValueKey('seal')));
    await run(t, inside + 1500);
    // Mercury, Venus, Mars and Jupiter, each with a language of its own.
    for (final phrase in ['Men seni sevaman', 'I love you', 'Seni seviyorum', '사랑해']) {
      await t.tapAt(const Offset(300, 400));
      await run(t, 1500);
      expect(said(phrase), findsOneWidget, reason: phrase);
    }
    await t.tapAt(const Offset(40, 400));
    await run(t, 1500);
    expect(said('Seni seviyorum'), findsOneWidget);
    // Quick ones count too.
    for (var i = 0; i < 5; i++) {
      await t.tapAt(const Offset(300, 400));
      await run(t, 150);
    }
    await run(t, 1400);
    expect(find.text('И вот ты, на Земле'), findsOneWidget);
    await t.tapAt(const Offset(300, 400));
    await run(t, 1200);
    expect(find.text('моя любовь'), findsOneWidget);
    // Back from there one is on the Earth still.
    await t.tapAt(const Offset(40, 400));
    await run(t, 1500);
    expect(find.text('И вот ты, на Земле'), findsOneWidget);
    await t.tapAt(const Offset(300, 400));
    await run(t, 1000);
    await t.tapAt(const Offset(300, 400));
    await run(t, 1000);
    expect(find.textContaining('вместе'), findsOneWidget);
    await t.tapAt(const Offset(300, 400));
    await run(t, 1500);
    await t.tap(find.text('Да'));
    await run(t, 4500);
    expect(find.byType(Rose), findsOneWidget);
    await t.tap(find.text('Ещё раз'));
    await run(t, 1500);
    // The galaxy is there again, and can be entered again.
    expect(find.text('Нажмите на галактику, чтобы войти'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('seal')));
    await run(t, inside + 1500);
    expect(said('Я тебя люблю'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a font that cannot be had does not keep the story busy', (t) async {
    // As the engine does: the letters are laid out, the font fails, and that is news again.
    Future<void> news() => t.binding.defaultBinaryMessenger.handlePlatformMessage('flutter/system', const JSONMessageCodec().encodeMessage({'type': 'fontsChange'}), (_) {});
    var times = 0;
    late final FontNews fonts;
    fonts = FontNews(() {
      times++;
      news();
    });
    await news();
    await run(t, 1000);
    expect(times, 2); // at once, as they mostly arrive
    await run(t, 60000);
    expect(times, inInclusiveRange(5, 8)); // and then ever more seldom, but it does not give up
    await run(t, 120000);
    expect(times, inInclusiveRange(7, 10));
    fonts.dispose();
    await news();
    await run(t, 70000);
    expect(times, lessThan(11));
  });

  testWidgets('the sender chooses between the two stories', (t) async {
    phone(t);
    final asked = <String>[];
    Server.send = (method, path, body) async {
      asked.add('$method $path ${body ?? ''}');
      final answer = path == 'api/me'
          ? {'free': true, 'price': 0, 'bouquet': 0, 'order': null}
          : {'id': 1, 'name': 'Madina', 'status': 'done', 'price': 0, 'card': '', 'holder': '', 'link': 'https://x/?g=a', 'invitation': 'Salom', 'sent': true};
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

    Future<FieldShape> previewed() async {
      await tap(find.text('Ko‘rib chiqish'));
      final shape = t.widget<WordField>(find.byType(WordField).last).shape;
      Navigator.pop(t.element(find.byType(StoryScreen)));
      await run(t, 700);
      return shape;
    }

    expect([find.text('Yurak maktubi'), find.text('Koinotdagi yagonam')], everyElement(findsOneWidget));
    expect(await previewed(), FieldShape.envelope);
    await tap(find.byKey(const ValueKey('story space')));
    expect(await previewed(), FieldShape.space);
    await tap(find.text('Havola yaratish'));
    final sent = asked.lastWhere((a) => a.startsWith('POST api/orders '));
    expect((jsonDecode(sent.substring('POST api/orders '.length)) as Map)['kind'], 'space');
    expect(t.takeException(), isNull);

    // A birthday has but one.
    await t.pumpWidget(const MaterialApp(home: ComposeScreen(key: ValueKey(1), name: 'Madina', lang: 'uz', birthday: true)));
    await run(t, 300);
    expect(find.text('Koinotdagi yagonam'), findsNothing);
  });
}
