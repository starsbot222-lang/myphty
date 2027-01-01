import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sayt/love/birthday_screen.dart';
import 'package:sayt/love/book.dart';
import 'package:sayt/love/compose_screen.dart';
import 'package:sayt/love/greeting.dart';
import 'package:sayt/love/portrait.dart';
import 'package:sayt/love/portrait_screen.dart';
import 'package:sayt/love/roses.dart';
import 'package:sayt/love/sample_face.dart';
import 'package:sayt/love/server.dart';
import 'package:sayt/love/story_screen.dart';
import 'package:sayt/love/strings.dart';
import 'package:sayt/love/web_bridge.dart';
import 'package:sayt/love/word_field.dart';

/// The portrait and the hundred and one roses, for which one pays extra.
void main() {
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

  List<String> serve(Map<String, Object> answers) {
    final asked = <String>[];
    Server.account.value = null;
    Server.send = (method, path, body) async {
      asked.add('$method $path${body == null ? '' : ' $body'}');
      return '200\n${jsonEncode(answers['$method $path'])}';
    };
    return asked;
  }

  const bill = {'id': 12, 'name': 'Madina', 'status': 'unpaid', 'price': 1, 'card': '8600', 'holder': 'Vali', 'link': '', 'invitation': ''};

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await run(t, 100);
    await t.tap(f);
    await run(t, 700);
  }

  Future<List<String>> compose(WidgetTester t, {int? price = 10000}) async {
    phone(t);
    final asked = serve({
      'GET api/me': {'free': false, 'price': 15000, 'bouquet': price, 'order': null},
      'POST api/orders': bill,
    });
    await Server.loadAccount();
    await t.pumpWidget(const MaterialApp(home: ComposeScreen(name: 'Madina', lang: 'uz')));
    await run(t, 500);
    return asked;
  }

  Finder field(String label) => find.byKey(ValueKey(label));
  Finder clear(String label) => find.descendant(of: field(label), matching: find.byIcon(Icons.close));
  String create(int price) => 'Havola yaratish · ${const S(false).money(price)}';
  WordField last(WidgetTester t) => t.widget<WordField>(find.byType(WordField).last);

  test('roses and a portrait survive the server, and old links have neither', () {
    const g = Greeting(name: 'A', roses: 'ac', portrait: sampleFace);
    final back = Greeting.fromJson(jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>);
    expect((back.roses, back.portrait), ('ac', sampleFace));
    final old = Greeting.fromJson(g.toJson()..remove('roses')..remove('portrait'));
    expect((old.roses, old.portrait), ('', ''));
    for (final wrong in ['i', 'abc', '1', 'A']) {
      expect(readRoses(wrong), '', reason: wrong);
    }
    for (final wrong in [sampleFace.substring(1), '${sampleFace}A', sampleFace.replaceRange(5, 6, '!')]) {
      expect(readPortrait(wrong), '');
    }
  });

  test('a photo becomes a portrait, without what is behind the person', () async {
    final photo = (await pickPhoto())!; // something light in front of something dark
    String develop({bool alone = true, double light = 0}) => developPortrait(photo, photo.whole, alone: alone, light: light);
    final tones = develop();
    expect(readPortrait(tones), tones);
    int dark(String s, int x, int y) => 'A'.allMatches(s.substring(y * portraitWide + x - 4, y * portraitWide + x + 4)).length;
    expect(dark(tones, portraitWide ~/ 2, (portraitHigh * .47).round()), 0); // the face
    expect(dark(tones, 10, portraitHigh ~/ 2), 8); // beside it
    expect(dark(develop(alone: false), 10, portraitHigh ~/ 2), 0);
    int shine(String s) => Particles(s, palettes.first, const Size(390, 520)).length;
    expect(shine(develop(light: 1)), greaterThan(shine(develop(light: -1))));
    expect(Particles(sampleFace, palettes.first, const Size(390, 520)).length, inInclusiveRange(8000, 15000));
  });

  test('a crop never leaves the photo', () async {
    final photo = (await pickPhoto())!, rnd = Random(1);
    for (var i = 0; i < 300; i++) {
      final c = Crop(rnd.nextDouble() * 400 - 100, rnd.nextDouble() * 400 - 100, rnd.nextDouble() * 400).within(photo);
      expect(c.x - c.wide / 2, greaterThanOrEqualTo(-.001));
      expect(c.x + c.wide / 2, lessThanOrEqualTo(photo.width + .001));
      expect(c.y - c.high / 2, greaterThanOrEqualTo(-.001));
      expect(c.y + c.high / 2, lessThanOrEqualTo(photo.height + .001));
    }
  });

  test('the roses are given politely, and without a number', () {
    const uz = S(false), ru = S(true);
    expect([uz.rosesFor(), uz.rosesFor(formal: true)], ['Bu katta guldasta senga', 'Bu katta guldasta sizga']);
    expect([ru.rosesFor(), ru.rosesFor(formal: true)], ['Этот большой букет для тебя', 'Этот большой букет для вас']);
  });

  testWidgets('roses are chosen, go along with a bouquet and are paid for once', (t) async {
    final asked = await compose(t);
    await tap(t, field('roses'));
    expect(last(t).roses, 'ac');
    await tap(t, field('rose2')); // white ones, in which a white heart would not be seen
    expect(last(t).roses, 'c');
    await tap(t, field('rose0'));
    await tap(t, field('heart3'));
    await tap(t, find.text('Tayyor'));
    expect(find.text('Qizil, yurakchasi sariq'), findsOneWidget);
    expect(find.text(create(25000)), findsOneWidget);
    String sum(int price) => const S(false).money(price);
    Finder billed(int price) => find.text(sum(price));
    expect([billed(15000), billed(10000), billed(25000)], everyElement(findsOneWidget));
    expect(find.text('Bitta to‘lov bilan 5 ta havola yaratasiz, Pro esa doim ochiq qoladi.'), findsOneWidget);
    // Both may be given, for the price of one.
    await tap(t, field('flowers'));
    await tap(t, find.text('Birgina atirgul'));
    await tap(t, find.text('Shuni olaman'));
    expect(find.text('Qizil, yurakchasi sariq'), findsOneWidget);
    expect(clear('flowers'), findsOneWidget);
    expect(find.text(create(25000)), findsOneWidget);
    await tap(t, field('roses'));
    await tap(t, field('noHeart'));
    await tap(t, find.text('Tayyor'));
    await tap(t, find.text(create(25000)));
    final sent = jsonDecode(asked.last.substring('POST api/orders '.length)) as Map;
    expect((sent['roses'], sent['bouquet'], sent['portrait']), ('a', 'aa', ''));
    Navigator.pop(t.element(find.text('To‘lov')));
    await run(t, 600);
    await tap(t, clear('roses'));
    expect(clear('flowers'), findsOneWidget);
    await tap(t, clear('flowers'));
    expect(find.text(create(15000)), findsOneWidget);
    expect([billed(15000), find.text('5 ta havola'), find.text('Bitta to‘lov bilan 5 ta havola yaratasiz.')], everyElement(findsOneWidget));
    expect([billed(10000), find.text('Jami')], everyElement(findsNothing));
    expect(t.takeException(), isNull);
  });

  testWidgets('who has links left is told how many, and pays for Pro alone', (t) async {
    phone(t);
    serve({
      'GET api/me': {'free': true, 'left': 3, 'links': 5, 'price': 5000, 'bouquet': 10000, 'order': null},
      'POST api/orders': {...bill, 'status': 'done', 'price': 0, 'link': 'https://x/?g=a', 'left': 2},
    });
    await Server.loadAccount();
    await t.pumpWidget(const MaterialApp(home: ComposeScreen(name: 'Madina', lang: 'uz')));
    await run(t, 500);
    expect(find.text('Yana 3 ta havola yaratishingiz mumkin.'), findsOneWidget);
    await tap(t, field('roses'));
    await tap(t, find.text('Tayyor'));
    expect([find.text('to‘langan'), find.text(create(10000))], everyElement(findsOneWidget));
    expect(find.text('Pro uchun bir marta to‘laysiz, keyin u doim ochiq. Yana 3 ta havola yaratishingiz mumkin.'), findsOneWidget);
    await tap(t, clear('roses'));
    await tap(t, find.text('Havola yaratish'));
    expect([find.text('Havola tayyor'), find.text('Yana 2 ta havola yaratishingiz mumkin.')], everyElement(findsOneWidget));
    expect(t.takeException(), isNull);
  });

  testWidgets('the admin, who pays nothing, is told what customers pay', (t) async {
    phone(t);
    Future<void> open(int? link, int? extras) async {
      serve({
        'GET api/me': {'free': true, 'price': link, 'bouquet': 0, 'order': null, 'customers': {'price': link, 'bouquet': extras}},
      });
      await Server.loadAccount();
      await t.pumpWidget(MaterialApp(key: UniqueKey(), home: const ComposeScreen(name: 'Madina', lang: 'uz')));
      await run(t, 500);
      expect(find.text('Havola yaratish'), findsOneWidget);
      expect(field('roses'), findsOneWidget);
      expect(find.textContaining('Bitta to‘lov'), findsNothing);
      await tap(t, field('roses'));
      await tap(t, find.text('Tayyor'));
      expect(find.text('Havola yaratish'), findsOneWidget); // as it costs them nothing
    }

    String sum(int price) => const S(false).money(price);
    await open(5000, 10000);
    expect(find.text('Pro: uchala sovg‘a va PRO hikoyalar, hammasiga bitta narx: ${sum(10000)}'), findsOneWidget);
    for (final price in [5000, 10000, 15000]) {
      expect(find.text(sum(price)), findsOneWidget);
    }
    expect(find.text('Mijoz shuni 5 ta havola uchun to‘laydi. Siz adminsiz, sizga bepul.'), findsOneWidget);
    await open(5000, null);
    expect(find.textContaining('Mijozlarga hozir ko‘rinmaydi'), findsOneWidget);
    await open(null, 0);
    expect(find.textContaining('Mijoz hozir havola ololmaydi'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a photo is chosen, moved and sent as a portrait', (t) async {
    final asked = await compose(t);
    await tap(t, field('portrait'));
    expect(last(t).portrait, sampleFace);
    expect(find.byType(Slider), findsNothing);
    await t.tap(find.text('Rasm tanlash'));
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 80))); // for the picture to be read
    await run(t, 300);
    expect(last(t).shape, FieldShape.flight); // first as it is
    await run(t, 1500);
    expect(last(t).shape, FieldShape.portrait);
    final first = last(t).portrait;
    expect(first, isNot(sampleFace));
    await tap(t, find.text('Fonsiz'));
    final whole = last(t).portrait;
    expect(whole, isNot(first));
    await t.drag(find.byType(Slider), const Offset(120, 0));
    await run(t, 400);
    final light = last(t).portrait;
    expect(light, isNot(whole));
    final middle = t.getCenter(find.byType(WordField).last);
    final a = await t.startGesture(middle - const Offset(20, 0)), b = await t.startGesture(middle + const Offset(20, 0));
    for (var i = 0; i < 8; i++) {
      await a.moveBy(const Offset(-10, 0));
      await b.moveBy(const Offset(10, 0));
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(last(t).shape, FieldShape.flight);
    await a.up();
    await b.up();
    await run(t, 600);
    expect(last(t).shape, FieldShape.portrait);
    final near = last(t).portrait;
    expect(near, isNot(light));
    await tap(t, find.text('Tayyor'));
    expect(find.text('Portret tayyor'), findsOneWidget);
    expect(find.text(create(25000)), findsOneWidget);
    // Roses with it cost nothing more.
    await tap(t, field('roses'));
    await tap(t, find.text('Tayyor'));
    expect(find.text(create(25000)), findsOneWidget);
    await tap(t, clear('roses'));
    // One may go on with it.
    await tap(t, field('portrait'));
    expect(last(t).portrait, near);
    expect(find.byType(Slider), findsOneWidget);
    await tap(t, find.byTooltip('Orqaga').last);
    await tap(t, find.text(create(25000)));
    expect((jsonDecode(asked.last.substring('POST api/orders '.length)) as Map)['portrait'], near);
    Navigator.pop(t.element(find.text('To‘lov')));
    await run(t, 600);
    await tap(t, clear('portrait'));
    expect(find.text(create(15000)), findsOneWidget);
    expect(find.byType(PortraitScreen), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('none of them is offered before they have a price', (t) async {
    await compose(t, price: null);
    expect(field('roses'), findsNothing);
    expect(field('portrait'), findsNothing);
    expect(field('flowers'), findsNothing);
    expect(find.textContaining('Sovg‘a'), findsNothing);
    expect(find.text('Bitta to‘lov bilan 5 ta havola yaratasiz.'), findsOneWidget);
  });

  testWidgets('the story shows the portrait after the name and gives the roses', (t) async {
    phone(t);
    const g = Greeting(name: 'Madina', roses: 'ac', portrait: sampleFace);
    await t.pumpWidget(const MaterialApp(home: StoryScreen(greeting: g)));
    await run(t, 200);
    await t.tap(find.byKey(const ValueKey('seal')));
    await run(t, revealTime.inMilliseconds + 50 + 16400);
    expect(find.text('mening sevgim'), findsOneWidget);
    await run(t, 10000);
    expect(find.text('Yuragimda faqat sen'), findsOneWidget);
    expect(last(t).shape, FieldShape.portrait);
    await run(t, 10000);
    expect(last(t).shape, FieldShape.roses);
    expect(find.text('Bu katta guldasta senga'), findsOneWidget);
    await run(t, 7000);
    expect(last(t).shape, FieldShape.roses);
    await t.tapAt(const Offset(300, 300));
    await run(t, 300);
    expect(find.byType(WordField), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a bouquet comes before the roses, in both stories', (t) async {
    phone(t);
    const love = Greeting(name: 'Madina', bouquet: [(0, 0)], roses: 'ac');
    await t.pumpWidget(const MaterialApp(home: StoryScreen(greeting: love)));
    await run(t, 200);
    await t.tap(find.byKey(const ValueKey('seal')));
    await run(t, revealTime.inMilliseconds + 50 + 16400 + 10000);
    expect(last(t).shape, FieldShape.bouquet);
    expect(find.text('Bu gul senga'), findsOneWidget);
    await run(t, 10000);
    expect(last(t).shape, FieldShape.roses);
    await run(t, 1000); // for the words to fade
    expect(find.text('Bu gul senga'), findsNothing);
    expect(find.text('Bu katta guldasta senga'), findsOneWidget);
    await t.tapAt(const Offset(40, 300)); // back
    await run(t, 800);
    expect(last(t).shape, FieldShape.bouquet);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());

    const party = Greeting(name: 'Onam', birthday: true, whom: 'ona', bouquet: [(0, 0)], roses: 'b');
    await t.pumpWidget(const MaterialApp(home: BirthdayScreen(greeting: party)));
    await run(t, 1500);
    await t.tap(find.byKey(const ValueKey('gift')));
    await run(t, 9000);
    last(t).onBlown!();
    await run(t, 1000);
    for (final shape in [FieldShape.bouquet, FieldShape.roses]) {
      await t.tapAt(const Offset(300, 300));
      await run(t, 800);
      expect(last(t).shape, shape);
    }
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('so does a birthday, politely', (t) async {
    phone(t);
    const g = Greeting(name: 'Onam', birthday: true, whom: 'ona', roses: 'b', portrait: sampleFace);
    await t.pumpWidget(const MaterialApp(home: BirthdayScreen(greeting: g)));
    await run(t, 1500);
    await t.tap(find.byKey(const ValueKey('gift')));
    await run(t, 9000);
    last(t).onBlown!();
    await run(t, 1000);
    await t.tapAt(const Offset(300, 300));
    await run(t, 800);
    expect(find.text('Eng aziz insonim'), findsOneWidget);
    expect(last(t).shape, FieldShape.portrait);
    await t.tapAt(const Offset(300, 300));
    await run(t, 8000);
    expect(find.text('Bu katta guldasta sizga'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
