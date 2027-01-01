import 'package:flutter/material.dart';

import 'flowers.dart';
import 'portrait.dart';
import 'roses.dart';

class LovePalette {
  const LovePalette(this.id, this.uz, this.ru, this.glow, this.mid, this.dark, this.accent, this.word, this.pale);
  final String id, uz, ru;

  /// Background gradient from the centre outwards.
  final Color glow, mid, dark;
  final Color accent, word, pale;
}

const palettes = [
  LovePalette('malina', 'Malina', 'Малина', Color(0xFFC4095F), Color(0xFF6A0238), Color(0xFF1E000F), Color(0xFFDB1A58), Color(0xFFFF2D5E), Color(0xFFFFC2D6)),
  LovePalette('shafaq', 'Shafaq', 'Закат', Color(0xFFD2521A), Color(0xFF7A2208), Color(0xFF1E0700), Color(0xFFDD4F14), Color(0xFFFF6A2B), Color(0xFFFFDDBE)),
  LovePalette('tun', 'Tun', 'Ночь', Color(0xFF3A43CF), Color(0xFF1A1C74), Color(0xFF05061F), Color(0xFF4A55EA), Color(0xFF6C7BFF), Color(0xFFD5DBFF)),
  LovePalette('oltin', 'Oltin', 'Золото', Color(0xFFB07F22), Color(0xFF5E4010), Color(0xFF170E02), Color(0xFF9C6D12), Color(0xFFF0B63C), Color(0xFFFFF0C4)),
  LovePalette('atirgul', 'Atirgul', 'Роза', Color(0xFFC75B86), Color(0xFF6B2643), Color(0xFF1D0710), Color(0xFFC23C72), Color(0xFFFF7FAE), Color(0xFFFFDCE9)),
  LovePalette('anor', 'Anor', 'Гранат', Color(0xFFB80F1C), Color(0xFF60040D), Color(0xFF1A0003), Color(0xFFCB1626), Color(0xFFFF3B45), Color(0xFFFFC9C7)),
  LovePalette('shaftoli', 'Shaftoli', 'Персик', Color(0xFFD67F62), Color(0xFF74372A), Color(0xFF1D0B07), Color(0xFFB9553A), Color(0xFFFF9E7D), Color(0xFFFFE4D8)),
  LovePalette('binafsha', 'Binafsha', 'Фиалка', Color(0xFF8A2FC4), Color(0xFF43136A), Color(0xFF11031E), Color(0xFF9036D6), Color(0xFFB566FF), Color(0xFFEBD6FF)),
  LovePalette('osmon', 'Osmon', 'Небо', Color(0xFF1C82CC), Color(0xFF0C3F6E), Color(0xFF020F1D), Color(0xFF1B74BC), Color(0xFF4DB4FF), Color(0xFFD0ECFF)),
  LovePalette('dengiz', 'Dengiz', 'Море', Color(0xFF0E9396), Color(0xFF064A50), Color(0xFF011315), Color(0xFF0B7C80), Color(0xFF2FD3CF), Color(0xFFC8F8F4)),
  LovePalette('zumrad', 'Zumrad', 'Изумруд', Color(0xFF159A55), Color(0xFF074D2A), Color(0xFF01140A), Color(0xFF108046), Color(0xFF37D67F), Color(0xFFCDF9DD)),
  LovePalette('shokolad', 'Shokolad', 'Шоколад', Color(0xFF87563A), Color(0xFF45281A), Color(0xFF130904), Color(0xFF8F5735), Color(0xFFD9936A), Color(0xFFF8E2D2)),
  LovePalette('kumush', 'Kumush', 'Серебро', Color(0xFF7D8796), Color(0xFF3B424E), Color(0xFF0D0F13), Color(0xFF657184), Color(0xFFB4C0D2), Color(0xFFF1F5FB)),
  LovePalette('qora', 'Qora', 'Чёрный', Color(0xFF3A1016), Color(0xFF16080A), Color(0xFF040203), Color(0xFFC01529), Color(0xFFF0283C), Color(0xFFFFD0D2)),
];

/// An hourglass and a caravan; a knight among the poppies; two halves of a heart
/// made of words; the red thread that ties two together.
const tales = {'sands', 'knight', 'yours', 'thread'};

const maxName = 20, maxLetter = 400, maxQuestion = 80;

/// Everything a greeting contains. The server keeps it and hands out links.
class Greeting {
  const Greeting({required this.name, this.letter = '', this.question = '', this.theme = 'malina', this.lang = 'uz', this.since, this.birthday = false, this.space = false, this.paris = false, this.seasons = false, this.tale = '', this.whom = '', this.bouquet = const [], this.roses = '', this.portrait = ''});
  final String name, letter, question, theme, lang;

  /// For a birthday rather than a declaration of love.
  final bool birthday;

  /// A declaration of love that flies through space rather than out of an envelope.
  final bool space;

  /// One that leads into a snow globe with Paris in it. It is opened by the same
  /// payment as the gifts.
  final bool paris;

  /// One on a record, out of which a land grows that lives through the four
  /// seasons. It is a part of Pro too.
  final bool seasons;

  /// One of [tales], which are told to the end only after the answer. They are a
  /// part of Pro too, and come without any gifts.
  final String tale;

  /// Who the birthday is of: an id from `relations`, or nothing.
  final String whom;

  /// Flowers, if any come with it.
  final List<Stem> bouquet;

  /// A hundred and one roses, with or without the bouquet: their colours, as [readRoses] has them.
  final String roses;

  /// A portrait of whoever it is for, as [readPortrait] has it.
  final String portrait;

  /// The day the couple got together, or the day of birth, if given.
  final DateTime? since;

  LovePalette get palette => paletteOf(theme);

  Map<String, String> toJson() => {
        'name': name, 'letter': letter, 'question': question, 'theme': theme, 'lang': lang, //
        'since': since == null ? '' : isoDay(since!), 'kind': birthday ? 'birthday' : space ? 'space' : paris ? 'paris' : seasons ? 'seasons' : tale, 'whom': whom, 'bouquet': writeBouquet(bouquet),
        'roses': roses, 'portrait': portrait,
      };

  factory Greeting.fromJson(Map<String, dynamic> json) => Greeting(
        name: _cut(json['name'] as String, maxName),
        letter: _cut(json['letter'] as String, maxLetter),
        question: _cut(json['question'] as String, maxQuestion),
        theme: json['theme'] as String,
        lang: json['lang'] as String,
        since: _day(json['since'] as String),
        // Greetings made before there were birthdays and bouquets have none of these.
        birthday: json['kind'] == 'birthday',
        space: json['kind'] == 'space',
        paris: json['kind'] == 'paris',
        seasons: json['kind'] == 'seasons',
        tale: tales.contains(json['kind']) ? json['kind'] as String : '',
        whom: json['whom'] as String? ?? '',
        bouquet: readBouquet(json['bouquet'] as String? ?? ''),
        roses: readRoses(json['roses'] as String? ?? ''),
        portrait: readPortrait(json['portrait'] as String? ?? ''),
      );

  static String isoDay(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime? _day(String s) {
    final d = DateTime.tryParse(s);
    return d == null || d.isAfter(DateTime.now()) ? null : DateTime(d.year, d.month, d.day);
  }

  static String _cut(String s, int n) => s.characters.take(n).toString();
}

/// What a birthday greeting starts out with.
final birthdayPalette = paletteOf('binafsha');

LovePalette paletteOf(Object? theme) => palettes.firstWhere((p) => p.id == theme, orElse: () => palettes.first);

/// Whole days between two calendar dates, unaffected by clock changes.
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// Calendar difference as (years, months, days).
(int, int, int) calendarDiff(DateTime a, DateTime b) {
  var months = (b.year - a.year) * 12 + b.month - a.month;
  DateTime shifted(int m) {
    final last = DateTime.utc(a.year, a.month + m + 1, 0).day; // 31 Jan + 1 month = 28/29 Feb
    return DateTime.utc(a.year, a.month + m, a.day > last ? last : a.day);
  }

  final end = DateTime.utc(b.year, b.month, b.day);
  if (shifted(months).isAfter(end)) months--;
  return (months ~/ 12, months % 12, end.difference(shifted(months)).inDays);
}
