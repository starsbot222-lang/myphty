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
    expect({...voyageWorlds, World.hole}, World.values.toSet());
    expect(voyageWorlds.length, World.values.length - 1);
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

  test('the words round the hole and in the tunnel do not run into each other', () {
    for (final size in const [phoneSize, Size(1280, 720)]) {
      for (final (long, time, press) in [for (final l in [3.0, 6.0, 11.0]) ...[(l, 3.0, 0.0), (l, 61.7, 1.2), (l, 9.0, 5.0), (l, 9.0, 7.7), (l, 9.0, 10.0)]]) {
        final seats = [
          for (var i = 0; i < 950; i++)
            if (press < Voyage.tunnel ? Voyage.orbit(i, long, time, press, size) : Voyage.wall(i, long, press, size) case final s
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

  testWidgets('one enters the black hole and comes out at the sun in time with the song', (t) async {
    phone(t);
    await t.pumpWidget(const MaterialApp(home: StoryScreen(greeting: Greeting(name: 'Madina', space: true))));
    await run(t, 1500);
    expect([find.text('Madina'), find.text('Kirish uchun qora tuynukni bosing')], everyElement(findsOneWidget));
    await t.tap(find.byKey(const ValueKey('seal')));
    await run(t, 3000);
    expect(find.text('Seni butun koinotdan izladim'), findsOneWidget);
    await run(t, inside - 3200);
    expect(find.byKey(const ValueKey('seal')), findsOneWidget);
    await run(t, 300);
    expect(find.byKey(const ValueKey('seal')), findsNothing);
    expect(said('Я тебя люблю'), findsNothing);
    await run(t, 1400); // as the chorus starts
    expect([said('Я тебя люблю'), find.text('Quyosh')], everyElement(findsOneWidget));
    await run(t, 2700);
    expect([said('Men seni sevaman'), find.text('Merkuriy')], everyElement(findsOneWidget));
    expect([said('Я тебя люблю'), find.text('Quyosh')], everyElement(findsNothing));
    await run(t, 19700);
    expect([find.text('Va Yerda topdim'), find.text('Yer')], everyElement(findsOneWidget));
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
    for (final name in ['Меркурий', 'Венера', 'Марс', 'Юпитер']) {
      await t.tapAt(const Offset(300, 400));
      await run(t, 1500);
      expect(find.text(name), findsOneWidget, reason: name);
    }
    await t.tapAt(const Offset(40, 400));
    await run(t, 1500);
    expect(find.text('Марс'), findsOneWidget);
    // Quick ones count too.
    for (var i = 0; i < 5; i++) {
      await t.tapAt(const Offset(300, 400));
      await run(t, 150);
    }
    await run(t, 1400);
    expect([find.text('Земля'), find.text('И вот ты, на Земле')], everyElement(findsOneWidget));
    await t.tapAt(const Offset(300, 400));
    await run(t, 1200);
    expect(find.text('моя любовь'), findsOneWidget);
    // Back from there one is on the Earth still.
    await t.tapAt(const Offset(40, 400));
    await run(t, 1500);
    expect(find.text('Земля'), findsOneWidget);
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
    // The hole is there again, and can be entered again.
    expect(find.text('Нажмите на чёрную дыру, чтобы войти'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('seal')));
    await run(t, inside + 1500);
    expect(find.text('Солнце'), findsOneWidget);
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
          ? {'free': true, 'price': 0, 'bouquet': null, 'order': null}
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

    expect([find.text('Maktub va yurak'), find.text('Koinot bo‘ylab')], everyElement(findsOneWidget));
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
    expect(find.text('Koinot bo‘ylab'), findsNothing);
  });
}
