/// "Happy birthday" in the 40 languages of `phrases`, in the same order.
const birthdayPhrases = <(String, String)>[
  ('Tug‘ilgan kuning bilan', 'O‘zbekcha'),
  ('С днём рождения', 'Русский'),
  ('Туған күніңмен', 'Қазақша'),
  ('Туулган күнүң менен', 'Кыргызча'),
  ('Зодрӯзат муборак', 'Тоҷикӣ'),
  ('Doglan günüň gutly bolsun', 'Türkmençe'),
  ('Ad günün mübarək', 'Azərbaycanca'),
  ('İyi ki doğdun', 'Türkçe'),
  ('Туган көнең белән', 'Татарча'),
  ('Happy birthday', 'English'),
  ('Alles Gute', 'Deutsch'),
  ('Joyeux anniversaire', 'Français'),
  ('Buon compleanno', 'Italiano'),
  ('Feliz cumpleaños', 'Español'),
  ('Feliz aniversário', 'Português'),
  ('La mulți ani', 'Română'),
  ('Gefeliciteerd', 'Nederlands'),
  ('Grattis', 'Svenska'),
  ('Gratulerer', 'Norsk'),
  ('Paljon onnea', 'Suomi'),
  ('Palju õnne', 'Eesti'),
  ('Daudz laimes', 'Latviešu'),
  ('Su gimtadieniu', 'Lietuvių'),
  ('Sto lat', 'Polski'),
  ('Vše nejlepší', 'Čeština'),
  ('Boldog születésnapot', 'Magyar'),
  ('Честит рожден ден', 'Български'),
  ('Срећан рођендан', 'Српски'),
  ('З днем народження', 'Українська'),
  ('Χρόνια πολλά', 'Ελληνικά'),
  ('გილოცავ', 'ქართული'),
  ('Ծնունդդ շնորհավոր', 'Հայերեն'),
  ('عيد ميلاد سعيد', 'العربية'),
  ('تولدت مبارک', 'فارسی'),
  ('生日快乐', '中文'),
  ('誕生日おめでとう', '日本語'),
  ('생일 축하해', '한국어'),
  ('Selamat ulang tahun', 'Bahasa Indonesia'),
  ('Heri ya kuzaliwa', 'Kiswahili'),
  ('สุขสันต์วันเกิด', 'ไทย'),
];

/// Who the birthday is of: id, Uzbek, Russian, and whether one says "siz".
const relations = <(String, String, String, bool)>[
  ('ona', 'Onam', 'Мама', true),
  ('dada', 'Dadam', 'Папа', true),
  ('sevgili', 'Sevgilim', 'Любимый человек', false),
  ('dost', 'Do‘stim', 'Друг', false),
  ('aka', 'Akam', 'Старший брат', true),
  ('opa', 'Opam', 'Старшая сестра', true),
  ('uka', 'Ukam', 'Младший брат', false),
  ('singil', 'Singlim', 'Младшая сестра', false),
  ('farzand', 'Farzandim', 'Мой ребёнок', false),
  ('ustoz', 'Ustozim', 'Учитель', true),
];

/// UI copy for birthdays. Uzbek speaks to elders as "siz", Russian only to teachers.
class PartyS {
  PartyS(this.ru, [this.whom = '']) : siz = ru ? whom == 'ustoz' : relations.any((r) => r.$1 == whom && r.$4);
  final bool ru, siz;
  final String whom;
  String _(String uz, String r) => ru ? r : uz;
  String _by(String sen, String siz_, String ty, String vy) => ru ? (siz ? vy : ty) : (siz ? siz_ : sen);

  String get tabLove => _('Sevgi', 'Любовь');
  String get tab => _('Tug‘ilgan kun', 'День рождения');
  String get title => _('Tug‘ilgan kun bilan\n40 tilda tabriklang', 'Поздравьте с днём\nрождения на 40 языках');
  String get relation => _('Kimingiz bo‘ladi?', 'Кто это для вас?');
  String get born => _('Tug‘ilgan sanasi', 'Дата рождения');
  String get letter => _('Tabrigingiz', 'Ваше поздравление');
  String get letterHint => _('Masalan: borligingga shukur, doim shunday kulib yur', 'Например: спасибо, что ты есть, всегда улыбайся так же');
  String get thanksNote => _('Oxirida «Rahmat» desa, sizga botda keladi.', 'Если в конце скажут «Спасибо», оно придёт вам в чат бота.');
  String get open => _('Sovg‘ani ochish', 'Открыть подарок');
  String get openHint => _by('Ochish uchun sovg‘ani bos', 'Ochish uchun sovg‘ani bosing', 'Нажми на подарок, чтобы открыть', 'Нажмите на подарок, чтобы открыть');
  String get happy => _by('Tug‘ilgan kuning bilan!', 'Tug‘ilgan kuningiz bilan!', 'С днём рождения!', 'С днём рождения!');
  String get makeWish => _by('Tilak tila va shamlarni pufla', 'Tilak tilang va shamlarni puflang', 'Загадай желание и задуй свечи', 'Загадайте желание и задуйте свечи');
  String get blow => _('Puflash', 'Задуть');
  String get orTap => _by('yoki har bir shamni bosib o‘chir', 'yoki har bir shamni bosib o‘chiring', 'или погаси каждую свечу касанием', 'или погасите каждую свечу касанием');
  String get blowNow => _by('Endi telefonga pufla…', 'Endi telefonga puflang…', 'Теперь подуй на телефон…', 'Теперь подуйте на телефон…');
  String get tapOnly => _by('Tilak tila va shamlarni bosib o‘chir', 'Tilak tilang va shamlarni bosib o‘chiring', 'Загадай желание и погаси свечи касанием', 'Загадайте желание и погасите свечи касанием');
  String get dear => switch (whom) {
        'ona' => _('mehribon onam', 'моя любимая мама'),
        'dada' => _('aziz dadam', 'мой дорогой папа'),
        'sevgili' => _('mening sevgim', 'моя любовь'),
        'dost' => _('eng yaqin do‘stim', 'мой лучший друг'),
        'aka' => _('mening akam', 'мой старший брат'),
        'opa' => _('mening opam', 'моя старшая сестра'),
        'uka' => _('mening ukam', 'мой младший брат'),
        'singil' => _('mening singlim', 'моя сестрёнка'),
        'farzand' => _('mening quvonchim', 'моя радость'),
        'ustoz' => _('aziz ustozim', 'мой дорогой учитель'),
        _ => _('bugun sening kuning', 'сегодня твой день'),
      };
  String age(int n) => ru ? '${_plural(n, 'год', 'года', 'лет')}! Поздравляю' : _by('yoshing muborak!', 'yoshingiz muborak!', '', '');
  String daysOld(int n) {
    final days = '$n'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '\u00A0');
    return _by('Dunyo sen bilan $days kundan beri go‘zal', 'Dunyo siz bilan $days kundan beri go‘zal',
        'Мир прекрасен с тобой уже $days ${_plural(n, 'день', 'дня', 'дней')}', 'Мир прекрасен с вами уже $days ${_plural(n, 'день', 'дня', 'дней')}');
  }

  static String _plural(int n, String one, String few, String many) {
    final a = n % 10, b = n % 100;
    if (a == 1 && b != 11) return one;
    return a >= 2 && a <= 4 && (b < 12 || b > 14) ? few : many;
  }

  String get sky => _by('Sen tug‘ilgan kecha\nosmon shunday edi', 'Siz tug‘ilgan kecha\nosmon shunday edi', 'Таким было небо\nв ночь твоего рождения', 'Таким было небо\nв ночь вашего рождения');
  String get brightest => _by('Eng yorqin yulduz — sen', 'Eng yorqin yulduz — siz', 'Самая яркая звезда — ты', 'Самая яркая звезда — вы');
  String get skyNote => _('Sanani yozsangiz, o‘sha kechaning haqiqiy osmoni ham chiqadi.', 'Укажите дату, и появится настоящее небо той ночи.');
  String day(DateTime d) => ru ? '${d.day} ${_ruMonths[d.month - 1]} ${d.year}' : '${d.year}-yil ${d.day}-${_uzMonths[d.month - 1]}';
  static const _uzMonths = ['yanvar', 'fevral', 'mart', 'aprel', 'may', 'iyun', 'iyul', 'avgust', 'sentabr', 'oktabr', 'noyabr', 'dekabr'];
  static const _ruMonths = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];

  String get thank => _('Rahmat aytish', 'Сказать спасибо');
  String get thanked => _by('Rahmating yetkazildi', 'Rahmatingiz yetkazildi', 'Спасибо передано', 'Спасибо передано');

  List<(String, String)> get letters => ru
      ? siz
          ? const [
              ('Тепло', 'С днём рождения! Крепкого вам здоровья и радостных дней. Спасибо за всё, что вы для меня сделали.'),
              ('Коротко', 'С днём рождения! Счастья вам и долгих лет.'),
            ]
          : const [
              ('Тепло', 'С днём рождения! Пусть улыбка не сходит с твоего лица, а мечты сбываются одна за другой.'),
              ('Весело', 'Ещё на год старше, а душа всё такая же молодая! Сегодня весь торт твой.'),
              ('Коротко', 'Спасибо, что ты есть. Будь счастлив каждый день!'),
            ]
      : siz
          ? const [
              ('Samimiy', 'Tug‘ilgan kuningiz bilan! Doim sog‘ bo‘ling, yuzingizdan tabassum arimasin. Men uchun qilgan hamma yaxshiliklaringiz uchun rahmat.'),
              ('Duo', 'Borligingizga shukur. Umringiz uzoq, kunlaringiz quvonchli bo‘lsin.'),
            ]
          : const [
              ('Samimiy', 'Tug‘ilgan kuning bilan! Kulging hech qachon so‘nmasin, orzularing birin-ketin amalga oshsin.'),
              ('Quvnoq', 'Yana bir yoshga ulg‘ayding, lekin qalbing hamon yosh! Bugun butun tort seniki.'),
              ('Qisqa', 'Yaxshiyam sen borsan. Doim baxtli bo‘l!'),
            ];
}

/// The age to congratulate on: a link may be opened a few days early.
int ageTurned(DateTime born, DateTime now) {
  final soon = now.add(const Duration(days: 10));
  var years = soon.year - born.year;
  if (soon.month < born.month || soon.month == born.month && soon.day < born.day) years--;
  return years;
}
