import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sayt/love/birthday_screen.dart';
import 'package:sayt/love/book.dart';
import 'package:sayt/love/cake.dart';
import 'package:sayt/love/emblems.dart';
import 'package:sayt/love/flowers.dart';
import 'package:sayt/love/greeting.dart';
import 'package:sayt/love/link_screen.dart';
import 'package:sayt/love/party_strings.dart';
import 'package:sayt/love/phrases.dart';
import 'package:sayt/love/ready.dart';
import 'package:sayt/love/rose.dart';
import 'package:sayt/love/server.dart';
import 'package:sayt/love/sky.dart';
import 'package:sayt/love/story_parts.dart';
import 'package:sayt/love/story_screen.dart';
import 'package:sayt/love/typesetter.dart';
import 'package:sayt/love/ui.dart';
import 'package:sayt/love/word_field.dart';
import 'package:sayt/main.dart';

void main() {
  test('there really are 40 languages', () {
    expect(phrases.map((p) => p.$2).toSet().length, 40);
    expect(birthdayPhrases.map((p) => p.$2), phrases.map((p) => p.$2));
    expect(birthdayPhrases.map((p) => p.$1).toSet().length, 40);
  });

  test('every colour is distinct, readable and survives the server', () {
    expect(palettes.length, 14);
    for (final f in [(LovePalette p) => p.id, (LovePalette p) => p.uz, (LovePalette p) => p.ru, (LovePalette p) => p.accent]) {
      expect(palettes.map(f).toSet().length, 14);
    }
    double contrast(Color a, Color b) {
      final l = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (l[1] + .05) / (l[0] + .05);
    }

    for (final p in palettes) {
      expect(contrast(Colors.white, p.accent), greaterThan(4), reason: p.id);
      expect(contrast(p.pale, p.mid), greaterThan(4.5), reason: p.id);
      expect(contrast(p.word, p.dark), greaterThan(4.5), reason: p.id);
      expect(Greeting.fromJson(Greeting(name: 'A', theme: p.id).toJson()).palette, p);
    }
  });

  test('strewn words draw every emblem', () {
    final widths = {0: 2.4, 1: 3.1, 2: 5.5};
    for (final e in Emblem.values) {
      final slots = typesetEmblem(e, Typesetter(widths, Random(1)));
      expect(slots.length, inInclusiveRange(80, 950), reason: e.name);
      expect(slots.every((s) => s.x.abs() < 115 && s.y.abs() < 105), isTrue, reason: e.name);
    }
  });

  test('strewn words crowd inside the shape and leave no straight edge', () {
    final widths = {0: 2.4, 1: 3.1, 2: 5.5};
    bool inside(double x, double y) => x > 40 && x < 160;
    final all = Typesetter(widths, Random(1)).strew(const Rect.fromLTWH(0, 0, 200, 200), 8, inside);
    // Leave out the top and the bottom, to look at the left and right edges only.
    final slots = all.where((s) => s.y > 8 && s.y < 192).toList();
    double right(Slot s) => s.x + (widths[s.phrase]! - .3) * s.size / 2;
    // No two words next to each other at the edge end at the same place.
    final ends = slots.where((s) => right(s) > 150).map(right).toList();
    expect(ends.length, greaterThan(8));
    expect(ends.reduce(max) - ends.reduce(min), greaterThan(12));
    // At least 62% of every word lies inside (give or take the grid it is
    // measured on), and the more of it sticks out, the fainter it is.
    for (final s in slots) {
      final wide = (widths[s.phrase]! - .3) * s.size;
      final out = max(0.0, max(right(s) - 160, 40 - (right(s) - wide))) / wide;
      expect(out, lessThan(.38 + 1.3 / wide * 2));
      expect(s.tone, closeTo(1 - out / .38, .2));
    }
    // And there are no rows.
    expect(slots.map((s) => s.y.round()).toSet().length, greaterThan(60));
  });

  test('a greeting survives the server', () {
    final g = Greeting(
        name: 'Bobur', letter: 'Сени севаман ❤️\nHa & yo‘q?', question: 'Meni sevasanmi?', theme: 'tun', lang: 'ru', since: DateTime(2025, 2, 3));
    final d = Greeting.fromJson(jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>);
    expect(d.toJson(), g.toJson());
    expect(Greeting.fromJson(const Greeting(name: 'A').toJson()).since, isNull);
    final b = Greeting(name: 'Onam', birthday: true, whom: 'ona', since: DateTime(1970, 5, 6));
    expect(Greeting.fromJson(b.toJson()).toJson(), b.toJson());
    // Links given out before there were birthdays and bouquets.
    final old = Greeting.fromJson(g.toJson()..remove('kind')..remove('whom')..remove('bouquet'));
    expect((old.birthday, old.whom, old.bouquet), (false, '', const <Stem>[]));
    final f = Greeting(name: 'A', bouquet: [for (var i = 0; i < 7; i++) (i + 3, i)]);
    expect(f.toJson()['bouquet'], 'daebfcgdheifjg');
    expect(Greeting.fromJson(f.toJson()).bouquet, f.bouquet);
    for (final wrong in ['aa1', 'Ea', 'ai', 'aA', '-a', 'aaaa', 'aa' * 9]) {
      expect(readBouquet(wrong), isEmpty, reason: wrong);
    }
    // No two kinds share a letter.
    expect({for (var i = 0; i < flowers.length; i++) writeBouquet([(i, 0)])}.length, flowers.length);
    for (var i = 0; i < flowers.length; i++) {
      expect(readBouquet(writeBouquet([(i, 7)])), [(i, 7)]);
    }
  });

  test('ready-made bouquets are as good as those of one’s own', () {
    expect(readyBouquets.length, greaterThan(20));
    for (final r in readyBouquets) {
      expect(readBouquet(writeBouquet(r.stems)), r.stems, reason: r.uz);
      expect(readyOf(r.stems), r, reason: r.uz); // no two are the same
      expect(File(r.picture).existsSync(), isTrue, reason: r.picture);
    }
    expect(File('assets/flowers/kinds.webp').existsSync(), isTrue);
  });

  test('the age is the one turned on this birthday', () {
    final born = DateTime(2005, 1, 3);
    expect(ageTurned(born, DateTime(2027, 1, 3)), 22);
    expect(ageTurned(born, DateTime(2026, 12, 30)), 22); // opened a few days early
    expect(ageTurned(born, DateTime(2026, 12, 1)), 21);
    expect(ageTurned(born, DateTime(2027, 12, 1)), 22);
    expect(ageTurned(DateTime(2026, 6, 1), DateTime(2027, 1, 1)), 0);
    expect(PartyS(false).daysOld(7670), 'Dunyo sen bilan 7\u00A0670 kundan beri go‘zal');
    expect(PartyS(true).age(22), startsWith('года'));
  });

  test('the moon is where it was', () {
    double days(DateTime utc) => utc.difference(DateTime.utc(2000, 1, 1, 12)).inMinutes / 1440;
    double apart(DateTime utc) {
      final (sun, moon, above) = sunAndMoon(days(utc));
      expect(above.abs(), lessThan(5.4));
      return (moon - sun) % 360;
    }

    // Eclipses: of the sun when it is new, of the moon when it is full.
    for (final t in [DateTime.utc(1961, 2, 15, 8, 11), DateTime.utc(1999, 8, 11, 11, 8), DateTime.utc(2024, 4, 8, 18, 21)]) {
      expect((apart(t) + 180) % 360, closeTo(180, 1), reason: '$t');
    }
    for (final t in [DateTime.utc(1982, 7, 6, 7, 30), DateTime.utc(2000, 1, 21, 4, 41), DateTime.utc(2018, 7, 27, 20, 21)]) {
      expect(apart(t), closeTo(180, 1), reason: '$t');
    }
  });

  test('the night of any birthday has a sky, and the brightest star in it takes the name', () {
    final type = Typesetter({0: 2.4, 1: 3.1, 2: 5.5}, Random(1));
    var moons = 0, skies = 0;
    for (final screen in const [Size(360, 640), Size(390, 844), Size(1280, 720)]) {
      for (var day = DateTime(1958, 1, 3); day.year < 2027; day = day.add(const Duration(days: 211))) {
        final sky = Sky(day, screen, Offset(screen.width / 2, screen.height * .42))..lay(type, 'Muhammadyusuf', serifStyle(27));
        final reason = '$day on $screen';
        expect(sky.inSight.first.$1, sky.star, reason: reason);
        expect(sky.inSight.length, greaterThan(40), reason: reason);
        final lines = sky.words!.where((w) => w.drawn).length;
        expect(lines, inInclusiveRange(25, 900), reason: reason);
        expect(sky.words!.length, lessThanOrEqualTo(1700), reason: reason);
        skies++;
        for (final t in const [5.0, 10.0]) {
          sky.pose(t);
          final (moon, name) = sky.places;
          final at = name.shift(sky.centre);
          expect(at.left >= 0 && at.right <= screen.width && at.top > 40 && at.bottom < screen.height - 190, isTrue, reason: '$reason: $at');
          if (moon == null) continue;
          if ((Offset.zero & screen).contains(moon + sky.centre)) moons++;
          expect(name.inflate(sky.moonSize * .8).contains(moon), isFalse, reason: '$reason covers the moon');
        }
      }
    }
    expect(moons / 2 / skies, greaterThan(.4), reason: '$moons of ${skies * 2}'); // up at some hour, and in sight
  });

  test('elders are spoken to politely', () {
    for (final (id, _, _, siz) in relations) {
      expect(PartyS(false, id).makeWish.contains('tilang'), siz, reason: id);
      expect(PartyS(false, id).dear, isNot(PartyS(false).dear), reason: id);
      expect(PartyS(true, id).dear, isNot(PartyS(true).dear), reason: id);
    }
    expect(PartyS(false).makeWish, startsWith('Tilak tila '));
  });

  test('every candle of the cake can be put out, however it has turned', () {
    final cake = Cake.on(const Size(390, 780));
    for (var t = 0.0; t < 14; t += .5) {
      final yaw = Cake.yaw(t);
      for (var i = 0; i < Cake.candles; i++) {
        expect(cake.hit(cake.wick(i, yaw) - Offset(0, cake.flameHigh * .5), yaw), i);
        for (var j = 0; j < i; j++) {
          expect((cake.foot(i, yaw).dx - cake.foot(j, yaw).dx).abs(), greaterThan(cake.candleWide), reason: '$i hides $j');
        }
      }
      expect(cake.hit(const Offset(0, 90), yaw), isNull);
    }
  });

  List<Floret> laid(Bouquet b, [double size = 6]) {
    for (final _ in b.lay({0: 2.4, 1: 3.1, 2: 5.5}, least: size)) {}
    return b.words!;
  }

  test('every flower blooms in every bouquet', () {
    for (final n in bouquetSizes) {
      for (var i = 0; i < flowers.length; i++) {
        final b = Bouquet.on(List.filled(n, (i, flowers[i].tone)), const Size(390, 780), 1), words = laid(b);
        expect(words.length, inInclusiveRange(150, 1700), reason: '$n ${flowers[i].uz}');
        expect(words.every((w) => w.x.abs() < 195 && w.y.abs() < 250), isTrue, reason: '$n ${flowers[i].uz}');
        for (var place = 0; place < n; place++) {
          final own = words.where((w) => w.place == place).toList();
          expect(own.length, greaterThan(12), reason: '$n ${flowers[i].uz} $place');
          // Where its words are is where one taps.
          final x = own.map((w) => w.x).reduce((a, b) => a + b) / own.length, y = own.map((w) => w.y).reduce((a, b) => a + b) / own.length;
          expect(b.hit(Offset(x, y)), place, reason: '$n ${flowers[i].uz}');
        }
        // In full bloom each word is where it was laid.
        b.pose(60);
        for (final w in words.take(50)) {
          b.move(w, 60);
          expect((Offset(w.nowX, w.nowY) - Offset(w.x, w.y)).distance, lessThan(22));
          expect((w.nowSize, w.seen), (w.size, 1));
        }
      }
    }
  });

  test('flowers come to be in many ways, and all in time', () {
    for (var i = 0; i < flowers.length; i++) {
      final f = flowers[i], b = Bouquet.on(List.filled(7, (i, f.tone)), const Size(390, 780), 1), words = laid(b).where((w) => w.place >= 0).toList();
      var most = 0.0;
      for (var t = 0.0; t < Bouquet.bloomed; t += .1) {
        b.pose(t);
        for (final w in words) {
          b.move(w, t);
          expect(w.nowX.isFinite && w.nowY.isFinite && w.nowTurn.isFinite && w.nowSize >= 0 && w.seen >= 0 && w.seen <= 1, isTrue, reason: '${f.uz} $t');
          most = max(most, (Offset(w.nowX, w.nowY) - Offset(w.x, w.y)).distance);
        }
      }
      expect(most, greaterThan(5), reason: f.uz);
      // By then nothing is missing any more, and nothing jumps into its place.
      b.pose(Bouquet.bloomed);
      for (final w in words) {
        b.move(w, Bouquet.bloomed);
        expect((w.seen, w.led), (1, false), reason: f.uz);
        expect((Offset(w.nowX, w.nowY) - Offset(w.x, w.y)).distance, lessThan(24), reason: f.uz);
      }
    }
    expect({for (final f in flowers) f.way}, Way.values.toSet());
  });

  test('changing one flower leaves those far from it as they are', () {
    Set<(int, int, int)> left(List<Stem> stems) => {
          for (final w in laid(Bouquet.on(stems, const Size(390, 780), 1), 7.5))
            if (w.place == 1) (w.phrase, w.x.round(), w.y.round()),
        };
    expect(left(const [(0, 0), (2, 2), (9, 6)]), left(const [(0, 0), (2, 2), (3, 3)]));
  });

  /// Until the envelope, and the book in it, have opened into the heart.
  final inside = revealTime.inMilliseconds + 50;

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

  /// Stands in for the server: answers by `METHOD path` and notes what was asked.
  List<String> serve(Map<String, Object> answers) {
    final asked = <String>[];
    Server.account.value = null;
    Server.send = (method, path, body) async {
      asked.add('$method $path${body == null ? '' : ' $body'}');
      final a = answers['$method $path'];
      if (a == null) throw Exception('offline');
      return a is (int, Object) ? '${a.$1}\n${jsonEncode(a.$2)}' : '200\n${jsonEncode(a)}';
    };
    return asked;
  }

  Map<String, Object?> order(String status, {bool sent = true}) => {
        'id': 12, 'name': 'Bobur', 'status': status, 'price': 15000, 'card': '8600 1234 5678 9012', 'holder': 'Aliyev Vali', //
        'link': status == 'done' ? 'https://morphy.example/?g=abc' : '', 'invitation': '', 'sent': status == 'done' && sent, //
      };

  Future<void> fill(WidgetTester t, String create) async {
    phone(t);
    await t.pumpWidget(const LoveApp());
    await run(t, 300);
    await t.enterText(find.byType(TextField), 'Bobur');
    await t.ensureVisible(find.text('Havola yaratish'));
    await run(t, 100);
    await t.tap(find.text('Havola yaratish'));
    await run(t, 800);
    await t.ensureVisible(find.text('Izhor'));
    await run(t, 100);
    await t.tap(find.text('Izhor'));
    await t.ensureVisible(find.text(create));
    await run(t, 100);
    await t.tap(find.text(create));
    await run(t, 600);
  }

  testWidgets('those who need not pay get the link at once', (t) async {
    final asked = serve({'GET api/me': {'free': true, 'price': 15000, 'order': null}, 'POST api/orders': order('done')});
    await fill(t, 'Havola yaratish');
    expect(find.text('Havola tayyor'), findsOneWidget);
    expect(find.text('https://morphy.example/?g=abc'), findsOneWidget);
    expect(find.text('Havola bot chatiga yuborildi'), findsOneWidget);
    expect(asked.singleWhere((a) => a.startsWith('POST')), contains('eng aziz insonsan'));
    expect(t.takeException(), isNull);
  });

  testWidgets('a link the bot could not send is not said to be in the chat', (t) async {
    serve({'GET api/me': {'free': true, 'price': 15000, 'order': null}, 'POST api/orders': order('done', sent: false)});
    await fill(t, 'Havola yaratish');
    expect(find.text('Havola tayyor'), findsOneWidget);
    expect(find.text('Havola bot chatiga yuborildi'), findsNothing);
  });

  testWidgets('others pay, send the receipt and wait for approval', (t) async {
    final answers = <String, Object>{
      'GET api/me': {'free': false, 'price': 15000, 'order': null},
      'POST api/orders': order('unpaid'),
      'GET api/orders/12': order('unpaid'),
      'POST api/orders/12/receipt': (409, {'error': 'bad_file'}),
    };
    serve(answers);
    await fill(t, 'Havola yaratish · 15\u00A0000\u00A0so‘m');
    expect(find.text('8600 1234 5678 9012'), findsOneWidget);
    expect(find.text('Aliyev Vali'), findsOneWidget);
    expect(find.text('Havola tayyor'), findsNothing);
    final button = find.text('Chek rasmini yuklash');
    /// What went wrong has to be in sight of whoever has just pressed the button.
    void near(Finder problem) => expect(t.getRect(button).top - t.getRect(problem).bottom, inInclusiveRange(0, 60));
    await t.tap(button);
    await run(t, 300);
    near(find.textContaining('rasm yoki PDF'));
    await t.ensureVisible(find.text('PDF chekni yuklash'));
    await t.tap(find.text('PDF chekni yuklash')); // which the phone cannot read
    await run(t, 300);
    near(find.textContaining('o‘qib bo‘lmadi'));
    answers['GET api/orders/12'] = order('review'); // it got through, only the answer did not
    answers.remove('POST api/orders/12/receipt');
    await t.ensureVisible(button);
    await t.tap(button);
    await run(t, 300);
    near(find.textContaining('Server javob bermadi'));
    await run(t, 4500);
    expect(find.text('Chek tekshirilmoqda'), findsOneWidget);
    expect(find.textContaining('Server javob bermadi'), findsNothing);
    answers['GET api/orders/12'] = order('rejected');
    await run(t, 4500);
    expect(find.textContaining('Chek tasdiqlanmadi'), findsOneWidget);
    answers['GET api/orders/12'] = order('done');
    await run(t, 4500);
    expect(find.text('Havola tayyor'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('one makes a bouquet and pays for it with the link', (t) async {
    phone(t);
    final asked = serve({'GET api/me': {'free': false, 'price': 15000, 'bouquet': 10000, 'order': null}, 'POST api/orders': order('unpaid')});
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await run(t, 100);
      await t.tap(f);
      await run(t, 600);
    }

    await t.pumpWidget(const LoveApp());
    await run(t, 300);
    await t.enterText(find.byType(TextField), 'Madina');
    await tap(find.text('Havola yaratish'));
    expect(find.text('Havola yaratish · 15\u00A0000\u00A0so‘m'), findsOneWidget);
    // First a ready-made one, which is shown before it is taken.
    await tap(find.byKey(const ValueKey('flowers')));
    expect(find.text('Pro: ikkala guldasta, portret va Parij hikoyasi, hammasiga bitta narx, 10\u00A0000\u00A0so‘m'), findsOneWidget);
    await tap(find.text('Birgina atirgul'));
    expect(find.text('3 ta').hitTestable(), findsNothing);
    await tap(find.text('Shuni olaman'));
    expect(find.text('Birgina atirgul'), findsOneWidget);
    expect(find.text('Havola yaratish · 25\u00A0000\u00A0so‘m'), findsOneWidget);
    await tap(find.descendant(of: find.byKey(const ValueKey('flowers')), matching: find.byIcon(Icons.close)));
    // Then one's own.
    await tap(find.byKey(const ValueKey('flowers')));
    await tap(find.text('O‘zim yasayman'));
    List<Stem> stems() => t.widget<WordField>(find.byType(WordField).last).bouquet;
    expect(stems(), List.filled(5, (0, 0)));
    await tap(find.text('3 ta'));
    await tap(find.text('Lola'));
    expect(stems(), List.filled(3, (1, 4)));
    // Only the flower on the left, and then all of them again.
    final field = t.getRect(find.byKey(const ValueKey('bouquet')));
    final left = field.center + const Offset(-50, 12) * (field.height * .29 * 1.28 / 100);
    await t.tapAt(left);
    await run(t, 400);
    await tap(find.text('Atirgul'));
    await tap(find.byKey(const ValueKey('tone2')));
    expect(stems(), [(1, 4), (0, 2), (1, 4)]);
    await t.tapAt(left);
    await run(t, 400);
    await tap(find.byKey(const ValueKey('tone3')));
    expect(stems(), [(1, 3), (0, 3), (1, 3)]);
    await tap(find.text('Tayyor'));
    expect(find.text('2 ta Lola, 1 ta Atirgul'), findsOneWidget);
    await tap(find.text('Havola yaratish · 25\u00A0000\u00A0so‘m'));
    expect(asked.singleWhere((a) => a.startsWith('POST')), contains('"bouquet":"bdadbd"'));
    Navigator.pop(t.element(find.text('To‘lov')));
    await run(t, 600);
    await tap(find.descendant(of: find.byKey(const ValueKey('flowers')), matching: find.byIcon(Icons.close)));
    expect(find.text('Havola yaratish · 15\u00A0000\u00A0so‘m'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('bouquets are not offered before they have a price', (t) async {
    phone(t);
    serve({'GET api/me': {'free': false, 'price': 15000, 'bouquet': null, 'order': null}});
    await t.pumpWidget(const LoveApp());
    await run(t, 300);
    await t.enterText(find.byType(TextField), 'Madina');
    await t.ensureVisible(find.text('Havola yaratish'));
    await run(t, 100);
    await t.tap(find.text('Havola yaratish'));
    await run(t, 800);
    expect(find.text('Rang'), findsOneWidget);
    expect(find.text('Guldasta'), findsNothing);
  });

  testWidgets('an unfinished order waits on the first page', (t) async {
    phone(t);
    serve({'GET api/me': {'free': false, 'price': 15000, 'order': order('unpaid')}, 'GET api/orders/12': order('unpaid')});
    await t.pumpWidget(const LoveApp());
    await run(t, 300);
    await t.ensureVisible(find.text('Bobur: to‘lov kutilmoqda'));
    await run(t, 100);
    await t.tap(find.text('Bobur: to‘lov kutilmoqda'));
    await run(t, 600);
    expect(find.text('Chek rasmini yuklash'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('without a connection the order can be tried again', (t) async {
    final answers = <String, Object>{};
    serve(answers);
    await fill(t, 'Havola yaratish');
    expect(find.textContaining('Server javob bermadi'), findsOneWidget);
    answers['POST api/orders'] = order('done');
    await t.tap(find.text('Qayta urinish'));
    await run(t, 300);
    expect(find.text('Havola tayyor'), findsOneWidget);
  });

  test('time together is counted by calendar', () {
    expect(calendarDiff(DateTime(2025, 11, 14), DateTime(2026, 12, 31)), (1, 1, 17));
    expect(calendarDiff(DateTime(2026, 1, 31), DateTime(2026, 3, 1)), (0, 1, 1));
    expect(calendarDiff(DateTime(2026, 5, 5), DateTime(2026, 5, 5)), (0, 0, 0));
    expect(daysBetween(DateTime(2025, 11, 14), DateTime(2026, 12, 31)), 412);
  });

  testWidgets('a link that cannot be opened says why', (t) async {
    phone(t);
    final answers = <String, Object>{'GET api/greetings/abc': (410, {'error': 'expired', 'theme': 'tun', 'lang': 'uz'})};
    serve(answers);
    await t.pumpWidget(const MaterialApp(home: LinkScreen(key: ValueKey(1), token: 'abc')));
    await run(t, 300);
    expect(find.text('Havola muddati tugagan'), findsOneWidget);
    expect(find.text('O‘zim ham yarataman'), findsOneWidget);
    answers['GET api/greetings/abc'] = (404, {'error': 'no_link'});
    await t.pumpWidget(const MaterialApp(home: LinkScreen(key: ValueKey(2), token: 'abc')));
    await run(t, 300);
    expect(find.text('Bunday havola yo‘q'), findsOneWidget);
    answers.clear();
    await t.pumpWidget(const MaterialApp(home: LinkScreen(key: ValueKey(3), token: 'abc')));
    await run(t, 300);
    answers['GET api/greetings/abc'] = const Greeting(name: 'Otabek').toJson();
    await t.tap(find.text('Qayta urinish'));
    await run(t, 300);
    expect(find.byType(StoryScreen), findsOneWidget);
    expect(find.text('Otabek'), findsOneWidget);
  });

  testWidgets('the envelope and the book open into the heart in time with the song', (t) async {
    phone(t);
    await t.pumpWidget(const MaterialApp(home: StoryScreen(greeting: Greeting(name: 'Otabek'))));
    await run(t, 1500);
    expect(find.text('Otabek'), findsOneWidget);
    expect(find.textContaining('gapim bor'), findsNothing);
    await t.tap(find.byKey(const ValueKey('seal')));
    await run(t, inside - 200);
    expect(find.byKey(const ValueKey('seal')), findsOneWidget);
    expect(t.takeException(), isNull);
    await run(t, 300);
    expect(find.byKey(const ValueKey('seal')), findsNothing);
    final caption = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Я тебя люблю');
    expect(caption, findsNothing);
    await run(t, 1400); // as the chorus starts
    expect(caption, findsOneWidget);
  });

  test('typeset words stay inside the shape and end at its edges', () {
    final t = Typesetter({0: 2.4, 1: 3.1, 2: 5.5}, Random(1));
    final slots = t.fill(const Rect.fromLTWH(0, 0, 200, 60), 10, (x, y) => x > 20 && x < 180);
    expect(slots, isNotEmpty);
    for (final row in {for (final s in slots) s.y}) {
      final line = slots.where((s) => s.y == row);
      final left = line.map((s) => s.x - t.widths[s.phrase]! * s.size / 2).reduce(min);
      final right = line.map((s) => s.x + t.widths[s.phrase]! * s.size / 2).reduce(max);
      expect(left, closeTo(20, 3));
      expect(right, closeTo(180, 3));
    }
  });

  test('a scene takes ten seconds, a long letter as long as it needs', () {
    expect((sceneTime, heartTime), (const Duration(seconds: 10), const Duration(seconds: 15)));
    expect(letterTime('Madina,\nSalom'), sceneTime);
    for (final n in [150, maxLetter]) {
      // Written out, and then left alone for a while.
      expect(letterTime('a' * n) - Typed.duration('a' * n), greaterThan(const Duration(seconds: 7)));
    }
  });

  test('the heart burns in the colours of the theme, a candle like a candle', () {
    double hue(Color c) => HSVColor.fromColor(c).hue;
    for (final p in palettes) {
      expect(Book.fire(.5, p), p.word);
      for (var k = 0.0; k < 1; k += .05) {
        final c = Book.fire(k, p), away = (hue(c) - hue(p.word)).abs();
        expect(min(away, 360 - away), lessThan(45), reason: '${p.id} at $k');
      }
      // It cools down as it rises.
      expect(Book.fire(0, p).computeLuminance(), greaterThan(Book.fire(.5, p).computeLuminance()));
      expect(Book.fire(1, p).computeLuminance(), lessThan(Book.fire(.5, p).computeLuminance()));
    }
    expect(hue(Book.fire(.5)), inInclusiveRange(20, 40));
  });

  testWidgets('looking at a word pauses the story', (t) async {
    phone(t);
    await t.pumpWidget(const MaterialApp(home: StoryScreen(greeting: Greeting(name: 'Otabek'))));
    await run(t, 200);
    await t.tap(find.byKey(const ValueKey('seal')));
    await run(t, inside);
    await run(t, 3000);
    await t.tapAt(const Offset(195, 330));
    await run(t, 20000); // far longer than the scene
    expect(find.text('Qaytish uchun yana bosing'), findsOneWidget);
    await t.tapAt(const Offset(195, 330));
    await run(t, 16500);
    expect(find.text('mening sevgim'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('without a date the story skips the day counter', (t) async {
    phone(t);
    const g = Greeting(name: 'Otabek', question: 'Meni sevasanmi?');
    await t.pumpWidget(const MaterialApp(home: StoryScreen(greeting: g)));
    await run(t, 200);
    await t.tap(find.byKey(const ValueKey('seal')));
    await run(t, inside);
    await run(t, 16400);
    expect(find.text('mening sevgim'), findsOneWidget);
    await run(t, 10000);
    expect(find.text('kun birgamiz'), findsNothing);
    expect(find.text('Meni sevasanmi?'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('story plays to the question, "No" always escapes, "Yes" ends it', (t) async {
    phone(t);
    final g = Greeting(name: 'Madina', letter: 'Salom', question: 'Meni sevasanmi?', since: DateTime(2025, 1, 1), bouquet: const [(0, 0), (1, 4), (7, 1)]);
    final asked = serve({'GET api/greetings/abc': g.toJson(), 'POST api/greetings/abc/yes': <String, Object>{}});
    await t.pumpWidget(const MaterialApp(home: LinkScreen(token: 'abc')));
    await run(t, 200);
    await t.tap(find.byKey(const ValueKey('seal')));
    await run(t, inside);
    await run(t, 14000);
    expect(find.text('mening sevgim'), findsNothing); // the heart stays for fifteen seconds
    await run(t, 2400); // ten for each of the others, and some for one to make way for the next
    expect(find.text('mening sevgim'), findsOneWidget);
    await run(t, 10000);
    expect(find.text('kun birgamiz'), findsOneWidget);
    await run(t, 10000);
    expect(find.byType(Typed), findsOneWidget);
    expect(find.text('Davom etish'), findsNothing);
    await run(t, 10000);
    expect(find.byType(Typed), findsNothing);
    expect(find.text('Bu gullar senga'), findsOneWidget);
    expect(t.widget<WordField>(find.byType(WordField)).shape, FieldShape.bouquet);
    await run(t, 10000);
    expect(find.text('Bu gullar senga'), findsNothing);
    for (var i = 0; i < 12; i++) {
      final before = t.getCenter(find.text('Yo‘q'));
      await t.tap(find.text('Yo‘q'), warnIfMissed: false);
      await run(t, 400);
      expect((t.getCenter(find.text('Yo‘q')) - before).distance, greaterThan(60));
      expect(find.text('Meni sevasanmi?'), findsOneWidget);
    }
    expect(asked, ['GET api/greetings/abc']);
    Future<void> yes() async {
      await t.tap(find.text('Ha'));
      await run(t, 1500);
      // The words are gone, the petals stay, and the buttons come three seconds later.
      expect(find.text('Men seni sevaman'), findsOneWidget);
      expect(find.byType(WordField), findsNothing);
      expect(find.byType(Rose), findsOneWidget);
      expect(find.text('Yopish'), findsNothing);
      await run(t, 3000);
    }

    await yes();
    expect(asked, ['GET api/greetings/abc', 'POST api/greetings/abc/yes {}']); // the sender is told
    await t.tapAt(const Offset(195, 200));
    await run(t, 60000); // for as long as one likes
    expect(find.text('Men seni sevaman'), findsOneWidget);
    expect(find.byType(Rose), findsOneWidget);
    final corner = t.getRect(find.text('Men ham yasamoqchiman'));
    expect(corner.right, greaterThan(300));
    expect(corner.top, greaterThan(t.getRect(find.text('Yopish')).bottom));
    await t.tap(find.text('Qayta ko‘rish'));
    await run(t, 1000);
    expect(find.byType(Rose), findsNothing);
    await t.tap(find.byKey(const ValueKey('seal')));
    await run(t, inside);
    await run(t, 56400);
    await yes();
    expect(asked, hasLength(2)); // but only once
    await t.tap(find.text('Yopish'));
    await run(t, 2000);
    expect(find.byType(Rose), findsNothing);
    expect(find.text('Men seni sevaman'), findsNothing);
    expect(find.text('Endi sahifani yopsangiz bo‘ladi'), findsOneWidget); // had the browser closed it, nobody would see this
    await t.tap(find.text('Qayta ko‘rish'));
    await run(t, 1000);
    expect(find.byKey(const ValueKey('seal')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a preview closes back into the form', (t) async {
    phone(t);
    const g = Greeting(name: 'Madina', question: 'Meni sevasanmi?');
    for (final way in ['Yopish', 'Men ham yasamoqchiman']) {
      await t.pumpWidget(MaterialApp(
        key: ValueKey(way),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const StoryScreen(greeting: g, preview: true))),
            child: const Text('shakl'),
          ),
        ),
      ));
      await t.tap(find.text('shakl'));
      await run(t, 800);
      await t.tap(find.byKey(const ValueKey('seal')));
      await run(t, inside);
      await run(t, 26400);
      await t.tap(find.text('Ha'));
      await run(t, 4500);
      await t.tap(find.text(way));
      await run(t, 1500);
      expect(find.text('shakl'), findsOneWidget);
      expect(find.byType(StoryScreen), findsNothing);
    }
    expect(t.takeException(), isNull);
  });

  /// Opens the present and waits until the candles burn.
  Future<void> light(WidgetTester t) async {
    await run(t, 1500);
    await t.tap(find.byKey(const ValueKey('gift')));
    await run(t, Gift.openTime.inMilliseconds + 3900);
    expect(find.text('Puflash'), findsOneWidget);
  }

  Future<void> pinch(WidgetTester t) async {
    const screen = Size(390, 780);
    final cake = Cake.on(screen), middle = const Alignment(0, -.1).alongSize(screen);
    for (var i = 0; i < Cake.candles; i++) {
      await t.tapAt(middle + cake.wick(i, 0) - Offset(0, cake.flameHigh * .5));
    }
    await run(t, 2000);
  }

  testWidgets('a birthday: present, candles, name, age, letter, and the thanks go to the sender', (t) async {
    phone(t);
    final born = DateTime.now().subtract(const Duration(days: 9000));
    final asked = serve({
      'GET api/greetings/abc': Greeting(name: 'Madina', letter: 'Doim kul', birthday: true, whom: 'dost', since: born).toJson(),
      'POST api/greetings/abc/yes': <String, Object>{},
    });
    await t.pumpWidget(const MaterialApp(home: LinkScreen(token: 'abc')));
    await t.pump();
    await light(t);
    expect(find.text('Tilak tila va shamlarni pufla'), findsOneWidget);
    // This browser has no microphone.
    await t.tap(find.text('Puflash'));
    await run(t, 300);
    expect(find.text('Puflash'), findsNothing);
    await pinch(t);
    expect(find.text('yoshing muborak!'), findsNothing);
    await t.tapAt(const Offset(300, 300));
    await run(t, 800);
    expect(find.text('Sen tug‘ilgan kecha\nosmon shunday edi'), findsOneWidget);
    expect(find.textContaining('${born.year}-yil ${born.day}-'), findsOneWidget);
    await t.tapAt(const Offset(300, 300));
    await run(t, 800);
    expect(find.text('yoshing muborak!'), findsOneWidget);
    expect(find.textContaining('9\u00A0000 kun'), findsOneWidget);
    await t.tapAt(const Offset(300, 300));
    await run(t, 800);
    expect(find.byType(Typed), findsOneWidget);
    await t.tapAt(const Offset(300, 300)); // the letter, too, makes way for whoever is done with it
    await run(t, 800);
    expect(find.text('Tug‘ilgan kuning bilan!'), findsOneWidget);
    expect(find.byType(TextField), findsNothing); // nothing to write for the one celebrated
    expect(asked.length, 1);
    await t.tap(find.text('Rahmat aytish'));
    await run(t, 300);
    expect(asked.last, 'POST api/greetings/abc/yes {}');
    await t.tap(find.text('Rahmating yetkazildi'));

    // Again from the start, with the candles lit anew; the sender hears of it once.
    await t.tap(find.text('Qayta ko‘rish'));
    await light(t);
    await pinch(t);
    await run(t, 3 * 10000 + 11000);
    expect(find.text('Rahmating yetkazildi'), findsOneWidget);
    expect(asked.length, 2);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a light breath puts the candles out, noise does not', (t) async {
    phone(t);
    final wind = ValueNotifier(0.0);
    var blown = 0;
    Widget field(FieldShape shape) =>
        MaterialApp(home: WordField(palette: palettes.first, shape: shape, words: birthdayPhrases, wind: wind, onBlown: () => blown++));
    await t.pumpWidget(field(FieldShape.gift));
    await t.pumpWidget(field(FieldShape.cake));
    wind.value = 1; // too early: they are not even lit
    await run(t, 1500);
    wind.value = 0;
    await run(t, 3000);
    wind.value = .08;
    await run(t, 4000);
    expect(blown, 0);
    // Two short, light puffs.
    for (var i = 0; i < 2; i++) {
      expect(blown, 0);
      wind.value = .45;
      await run(t, 500);
      wind.value = 0;
      await run(t, 700);
    }
    await run(t, 1500);
    expect(blown, 1);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a birthday greeting is made from the same page', (t) async {
    phone(t);
    final asked = serve({
      'GET api/me': {'free': true, 'price': null, 'order': null},
      'POST api/orders': order('done'),
      'GET api/orders/12': order('done'),
    });
    await t.pumpWidget(const LoveApp());
    await run(t, 300);
    final turn = find.byType(TurnButton);
    await t.ensureVisible(turn);
    await run(t, 100);
    // There, back to love, and there again; pressing twice is no more than once.
    for (final (title, arrow) in [
      ('tabriklang', Icons.arrow_back_rounded),
      ('izhor', Icons.arrow_forward_rounded),
      ('tabriklang', Icons.arrow_back_rounded),
    ]) {
      await t.tap(turn);
      await run(t, 100);
      await t.tap(turn);
      await run(t, 1500);
      expect(find.textContaining(title), findsOneWidget);
      expect(find.descendant(of: turn, matching: find.byIcon(arrow)), findsOneWidget);
      expect(find.descendant(of: turn, matching: find.byType(Text)), findsNothing); // nothing but the arrow
    }
    await t.enterText(find.byType(TextField), 'Onajon');
    await t.ensureVisible(find.text('Havola yaratish'));
    await run(t, 100);
    await t.tap(find.text('Havola yaratish'));
    await run(t, 800);
    expect(find.text('Yakundagi savol'), findsNothing);
    await t.tap(find.text('Onam'));
    await run(t, 100);
    await t.ensureVisible(find.text('Duo')); // a letter for elders
    await run(t, 100);
    await t.tap(find.text('Duo'));
    await t.ensureVisible(find.text('Ko‘rib chiqish'));
    await run(t, 100);
    await t.tap(find.text('Ko‘rib chiqish'));
    await run(t, 800);
    expect(find.byType(BirthdayScreen), findsOneWidget);
    await t.tap(find.byTooltip('Orqaga'));
    await run(t, 800);
    await t.ensureVisible(find.text('Havola yaratish'));
    await run(t, 100);
    await t.tap(find.text('Havola yaratish'));
    await run(t, 600);
    final sent = jsonDecode(asked.firstWhere((a) => a.startsWith('POST api/orders ')).substring('POST api/orders '.length)) as Map;
    expect((sent['kind'], sent['whom'], sent['question'], sent['theme']), ('birthday', 'ona', '', 'binafsha'));
    expect(sent['letter'], contains('Umringiz'));
    await t.pumpWidget(const SizedBox());
  });
}
