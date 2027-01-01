/// UI copy, Uzbek and Russian.
class S {
  const S(this.ru);
  final bool ru;
  String _(String uz, String r) => ru ? r : uz;

  String get title => _('Sevgingizni\n40 tilda izhor qiling', 'Признайтесь в любви\nна 40 языках');
  String get nameHint => _('Ism yozing', 'Введите имя');
  String get create => _('Havola yaratish', 'Создать ссылку');
  String get needName => _('Avval ismni yozing', 'Сначала введите имя');
  String get forWhom => _('Kimga', 'Кому');
  String get letter => _('Maktubingiz', 'Ваше письмо');
  String get letterLimit => _('400 belgigacha', 'до 400 символов');
  String get letterHint => _('Masalan: birinchi uchrashuvimiz hali ham yodimda. Sen bilan har kunim avvalgisidan go‘zal',
      'Например: я до сих пор помню нашу первую встречу. С тобой каждый день прекраснее прежнего');
  String get since => _('Qachondan beri birgasiz?', 'С какого дня вы вместе?');
  String get sinceHint => _('Sanani tanlang (shart emas)', 'Выберите дату (не обязательно)');
  String get clear => _('O‘chirish', 'Очистить');
  String get myLove => _('mening sevgim', 'моя любовь');
  String daysTogether(int n) => ru ? '${_plural(n, 'день', 'дня', 'дней')} вместе' : 'kun birgamiz';
  String span((int, int, int) d) {
    final (y, m, k) = d;
    return [
      if (y > 0) ru ? '$y ${_plural(y, 'год', 'года', 'лет')}' : '$y yil',
      if (m > 0) ru ? '$m ${_plural(m, 'месяц', 'месяца', 'месяцев')}' : '$m oy',
      if (k > 0 || y + m == 0) ru ? '$k ${_plural(k, 'день', 'дня', 'дней')}' : '$k kun',
    ].join(' ');
  }

  static String _plural(int n, String one, String few, String many) {
    final a = n % 10, b = n % 100;
    if (a == 1 && b != 11) return one;
    return a >= 2 && a <= 4 && (b < 12 || b > 14) ? few : many;
  }

  String get question => _('Yakundagi savol', 'Вопрос в конце');
  String get optional => _('ixtiyoriy', 'необязательно');
  String get questionHint => _('O‘z savolingiz yoki quyidan tanlang', 'Свой вопрос или выберите ниже');
  String get runaway => _('«Yo‘q» tugmasi qochib ketadi. «Ha» desa, javobi sizga botda keladi.',
      'Кнопка «Нет» будет убегать. Ответ «Да» придёт вам в чат бота.');
  String get bouquet => _('Guldasta', 'Букет');
  String get bouquetHint => _('Tanlang yoki yasang', 'Выберите или соберите');

  String get addGifts => _('Sovg‘a qo‘shing', 'Добавьте подарок');

  /// Flowers, the roses, the portrait and the stories of Pro are never sold one by one.
  String giftsPrice(int price) => _('Pro: uchala sovg‘a va PRO hikoyalar, hammasiga bitta narx: ${money(price)}',
      'Pro: все три подарка и истории PRO, за всё одна цена: ${money(price)}');

  /// The same, where only one of them is in sight.
  String extrasOnce(int price) => _('Pro: ikkala guldasta, portret va PRO hikoyalar, hammasiga bitta narx, ${money(price)}',
      'Pro: оба букета, портрет и истории PRO, одна цена за всё, ${money(price)}');

  /// For the admin, who sees them all the same.
  String get giftsHidden => _('Mijozlarga hozir ko‘rinmaydi: Pro narxi qo‘yilmagan. Botda /admin ni oching.',
      'Клиенты этого пока не видят: цена Pro не указана. Откройте /admin в боте.');
  String billLinks(int n) => _('$n ta havola', '$n ${_plural(n, 'ссылка', 'ссылки', 'ссылок')}');
  String get billLink => _('Havola', 'Ссылка');
  String get paid => _('to‘langan', 'оплачено');
  String get billTotal => _('Jami', 'Итого');
  String get free => _('bepul', 'бесплатно');
  String get noPrice => _('narxi qo‘yilmagan', 'цена не указана');

  /// What the payment is good for: a number of [links], unless they need not be paid for, and [gifts].
  String payFor({required int? links, required bool gifts}) => links == null
      ? _('Pro uchun bir marta to‘laysiz, keyin u doim ochiq.', 'За Pro платите один раз, потом он всегда открыт.')
      : _('Bitta to‘lov bilan $links ta havola yaratasiz', 'За один платёж вы создадите ${billLinks(links)}') +
          (gifts ? _(', Pro esa doim ochiq qoladi.', ', а Pro останется открытым навсегда.') : '.');
  String linksLeft(int n) => n == 0
      ? _('To‘lovingizdagi havolalar tugadi. Keyingisi uchun qaytadan to‘laysiz.', 'Оплаченные ссылки закончились. За следующую нужно будет заплатить снова.')
      : _('Yana $n ta havola yaratishingiz mumkin.', 'Вы можете создать ещё ${billLinks(n)}.');
  String billForAdmin({required bool priced, required int links}) => priced
      ? _('Mijoz shuni $links ta havola uchun to‘laydi. Siz adminsiz, sizga bepul.', 'Столько клиент платит за ${billLinks(links)}. Вы админ, для вас бесплатно.')
      : _('Mijoz hozir havola ololmaydi: botda /admin ni ochib, narx qo‘ying.', 'Клиент пока не может получить ссылку: укажите цену в боте, /admin.');
  String get pickBouquet => _('Guldasta tanlang', 'Выберите букет');
  String get makeBouquet => _('O‘zim yasayman', 'Собрать самому');
  String get takeBouquet => _('Shuni olaman', 'Беру этот');
  String get changeBouquet => _('O‘zgartirish', 'Изменить');
  String get tapFlower => _('Gulni bosib, alohida o‘zgartiring', 'Нажмите на цветок, чтобы изменить его');
  String get thisFlower => _('Shu gulning turi va rangini tanlang', 'Выберите вид и цвет этого цветка');
  String get mixed => _('Aralash', 'Разные');
  String get done => _('Tayyor', 'Готово');
  String pieces(int n) => _('$n ta', '$n');
  List<String> get toneNames => ru
      ? const ['Красный', 'Розовый', 'Белый', 'Жёлтый', 'Оранжевый', 'Фиолетовый', 'Синий', 'Персиковый']
      : const ['Qizil', 'Pushti', 'Oq', 'Sariq', 'To‘q sariq', 'Binafsharang', 'Ko‘k', 'Shaftolirang'];

  /// Said with the bouquet; [formal] to someone one calls "siz".
  String flowersFor(int n, {bool formal = false}) => n == 1
      ? _(formal ? 'Bu gul sizga' : 'Bu gul senga', formal ? 'Этот цветок для вас' : 'Этот цветок для тебя')
      : _(formal ? 'Bu gullar sizga' : 'Bu gullar senga', formal ? 'Эти цветы для вас' : 'Эти цветы для тебя');
  String get roses => _('Katta guldasta', 'Большой букет');
  String get rosesHint => _('101 ta atirguldan yig‘ilgan', 'Из 101 розы');
  String get roseTone => _('Atirgullar rangi', 'Цвет роз');
  String get heartTone => _('Ichidagi yurakcha', 'Сердечко внутри');
  String get noHeart => _('Yurakchasiz', 'Без сердечка');

  /// Said while they open.
  String rosesFor({bool formal = false}) => _(formal ? 'Bu katta guldasta sizga' : 'Bu katta guldasta senga',
      formal ? 'Этот большой букет для вас' : 'Этот большой букет для тебя');

  /// The colours chosen, as indices of [toneNames].
  String describeRoses(int rose, int? heart) =>
      toneNames[rose] + (heart == null ? '' : _(', yurakchasi ', ', сердечко: ') + toneNames[heart].toLowerCase());
  String get portrait => _('Rasmdan portret', 'Портрет по фото');
  String get portraitHint => _('Minglab zarradan yig‘iladi', 'Собирается из тысяч частиц');
  String get portraitAbout => _('Uning rasmini tanlang: minglab zarra uchib kelib, yuziga aylanadi',
      'Выберите фото: тысячи частиц слетятся и сложатся в лицо');
  String get portraitReady => _('Portret tayyor', 'Портрет готов');
  String get pickPhoto => _('Rasm tanlash', 'Выбрать фото');
  String get otherPhoto => _('Boshqa rasm', 'Другое фото');
  String get movePhoto => _('Yuzini yaqinroq oling: ikki barmoq bilan kattalashtiring va suring', 'Лицо лучше взять ближе: увеличьте двумя пальцами и подвиньте');
  String get brightness => _('Yorug‘lik', 'Яркость');
  String get noBackground => _('Fonsiz', 'Без фона');
  String get photoStays => _('Rasmning o‘zi hech qayerga yuborilmaydi, havolada faqat zarrali portret bo‘ladi.',
      'Само фото никуда не отправляется, в ссылке будет только портрет из частиц.');
  String get badPhoto => _('Bu rasmni ochib bo‘lmadi. Boshqasini tanlang.', 'Не удалось открыть это фото. Выберите другое.');
  String get onlyYou => _('Yuragimda faqat sen', 'В моём сердце только ты');
  String get dearest => _('Eng aziz insonim', 'Самый дорогой мне человек');
  String get theme => _('Rang', 'Цвет');
  String get preview => _('Ko‘rib chiqish', 'Посмотреть');
  String get ready => _('Havola tayyor', 'Ссылка готова');
  String get sentToChat => _('Havola bot chatiga yuborildi', 'Ссылка отправлена в чат бота');
  String get lasts => _('Xohlagan paytingiz yuboring. Havola birinchi marta ochilgandan keyin 1 kun ishlaydi.',
      'Отправьте, когда захотите. Ссылка проработает 1 день с первого открытия.');
  String get expired => _('Havola muddati tugagan', 'Срок действия ссылки истёк');
  String get expiredSub => _('Havola ochilgandan keyin 1 kun ishlaydi. Yangisini yuborishni so‘rang.', 'Ссылка работает 1 день после открытия. Попросите прислать новую.');
  String get copy => _('Nusxa olish', 'Скопировать');
  String get copied => _('Nusxa olindi', 'Скопировано');
  String get copyFail => _('Nusxa olinmadi, havolani belgilab oling', 'Не удалось скопировать, выделите ссылку вручную');
  String get telegram => _('Telegramda yuborish', 'Отправить в Telegram');
  String get open => _('Ochish', 'Открыть');
  String get sealHint => _('Ochish uchun yurakchani bosing', 'Нажмите на сердечко, чтобы открыть');
  String get galaxyHint => _('Kirish uchun galaktikani bosing', 'Нажмите на галактику, чтобы войти');

  /// Said on the way through space; in Russian without giving away who says it.
  String get searched => _('Seni butun koinotdan izladim', 'К тебе через всю Вселенную');
  String get found => _('Va Yerda topdim', 'И вот ты, на Земле');
  String get globeHint => _('Parijga borish uchun ismni bosing', 'Нажмите на имя, чтобы попасть в Париж');

  /// Said on the way there.
  String get toParis => _('Parij. Faqat sen va men', 'Париж. Только ты и я');
  String get recordHint => _('Boshlash uchun plastinkani bosing', 'Нажмите на пластинку, чтобы начать');

  String get hourglassHint => _('Boshlash uchun qum soatini bosing', 'Нажмите на песочные часы, чтобы начать');
  String get knightHint => _('Boshlash uchun ritsarni bosing', 'Нажмите на рыцаря, чтобы начать');

  /// Said on the way through the desert; in Russian without giving away who says it.
  String get soughtLong => _('Seni uzoq izladim', 'Долгим был мой путь к тебе');
  String get everyRoad => _('Har yo‘l senga olib keldi', 'Все дороги привели к тебе');
  String get foundAtLast => _('Va nihoyat seni topdim', 'И наконец ты рядом');
  String get ourTime => _('Endi vaqt bizniki', 'Теперь время — наше');

  String get heartHint => _('Boshlash uchun yurakni bosing', 'Нажмите на сердце, чтобы начать');
  String get threadHint => _('Boshlash uchun qizil ipni bosing', 'Нажмите на красную нить, чтобы начать');

  /// Written in the middle of the two halves of a heart, a small line above a large one.
  String get halfHeart => _('Yuragimning yarmi', 'Половина сердца');
  String get withMe => _('menda', 'у меня');
  String get otherHalf => _('ikkinchi yarmi', 'а вторая');
  String get withYou => _('senda', 'у тебя');
  String get letThem => _('kel, ularni', 'пусть они');
  String get beOne => _('birlashtiraylik', 'станут одним');
  String get toBeYours => _('Seniki bo‘lishni istayman', 'Хочу принадлежать тебе');
  String get oneHeart => _('Endi bitta yurakmiz', 'Теперь у нас одно сердце');

  /// Said along the red thread of fate.
  String get everyHeart => _('Har bir qalbning qizil ipi bor', 'У каждого сердца есть красная нить');
  String get itTangles => _('U adashadi, chigallashadi…', 'Она теряется и путается…');
  String get neverBreaks => _('lekin hech qachon uzilmaydi', 'но никогда не рвётся');
  String get ledToYou => _('Meniki senga olib keldi', 'Моя привела к тебе');
  String get tiedForever => _('Endi bir umrga birgamiz', 'Теперь мы вместе навсегда');

  /// What is told of the knight. His is a story of parting: nothing in it says
  /// "I love you", and in Russian nothing gives away who is who.
  String get aKnight => _('Bir ritsar bor edi…', 'Был один рыцарь…');
  String get sheLeft => _('Malikasi o‘zga bilan ketdi', 'Его принцесса ушла с другим');
  String get twoTears => _('Ikki tomchi yosh…', 'Две слезы…');
  String get youLeft => _('Sen ketding, xotirang qoldi', 'Остались одни воспоминания');
  String get beHappy => _('Qayerda bo‘lsang ham, baxtli bo‘l', 'Пусть счастье будет с тобой');

  /// How it ends: with a "yes", and without one.
  String get waited => _('Seni kutgan edim', 'Я всё это время жду тебя');
  String get farewell => _('Alvido…', 'Прощай…');

  /// The form, for the same story.
  String get sinceApart => _('Qachondan beri ayrisiz?', 'С какого дня вы в разлуке?');
  String daysApart(int n) => ru ? '${_plural(n, 'день', 'дня', 'дней')} без тебя' : 'kun sensiz';
  String get apartHint => _('Masalan: aytolmay qolgan gaplaringiz', 'Например: то, что осталось несказанным');
  String get noIsNo => _('«Ha» desa, javobi sizga botda keladi. «Yo‘q» desa, ritsar gullar orasida yolg‘iz qoladi.',
      'Ответ «Да» придёт вам в чат бота. Если ответят «Нет», рыцарь останется среди цветов один.');
  List<(String, String)> get lettersApart => ru
      ? const [
          ('Тоска', 'С того дня всё на своих местах, нет только тебя. Так многое осталось несказанным.'),
          ('Прощание', 'Нам не суждено быть вместе. Зла я не держу. Пусть твой путь будет светлым.'),
          ('Сожаление', 'Надо было тогда тебя остановить. Пусть поздно, но я скажу: прости меня.'),
        ]
      : const [
          ('Sog‘inch', 'Ketganingdan beri hamma narsa o‘z joyida, faqat sen yo‘qsan. Ko‘p narsani aytolmay qoldim.'),
          ('Xayrlashuv', 'Birga bo‘lish bizga nasib qilmadi. Senga yomonlik tilamayman. Yo‘ling yorug‘ bo‘lsin.'),
          ('Afsus', 'O‘shanda seni to‘xtatishim kerak edi. Kech bo‘lsa ham aytaman: kechir meni.'),
        ];
  List<String> get questionsApart => ru
      ? const ['Ты меня помнишь?', 'Ты вернёшься?', 'Увидимся ещё раз?']
      : const ['Meni eslaysanmi?', 'Qaytasanmi?', 'Yana bir bor ko‘rishamizmi?'];

  /// Said as the first spring comes.
  String get everySeason => _('Sen bilan har fasl go‘zal', 'С тобой прекрасно любое время года');
  String get whichStory => _('Hikoyani tanlang', 'Выберите историю');
  String get letterStory => _('Yurak maktubi', 'Письмо сердца');
  String get spaceStory => _('Koinotdagi yagonam', 'Моя вселенная');
  String get parisStory => _('Parijdagi “Ha”', '«Да» в Париже');
  String get seasonsStory => _('To‘rt fasl sen bilan', 'Четыре сезона с тобой');
  String get sandsStory => _('Oltin qumlar', 'Золотые пески');
  String get knightStory => _('Ritsar va ayriliq', 'Рыцарь и разлука');
  String get yoursStory => _('Seniki bo‘lay', 'Две половинки');
  String get threadStory => _('Qizil ip', 'Красная нить');
  String get tapBack => _('Qaytish uchun yana bosing', 'Нажмите ещё раз, чтобы вернуться');
  String get yes => _('Ha', 'Да');
  String get no => _('Yo‘q', 'Нет');
  String get finale => _('Men seni sevaman', 'Я тебя люблю');
  String money(int n) => '${'$n'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '\u00A0')}\u00A0${_('so‘m', 'сум')}';
  String get openBot => _('Telegram botda ochish', 'Открыть в Telegram');
  String get payTitle => _('To‘lov', 'Оплата');
  String get payHint => _('Shu kartaga pul o‘tkazing', 'Переведите деньги на эту карту');
  String get receiptHint => _('Chekni shu yerga yuklang', 'Загрузите чек сюда');
  String get linkHint => _('Chek tasdiqlangach havola shu yerda va botda chiqadi', 'После проверки чека ссылка появится здесь и в боте');
  String get copyCard => _('Karta raqamini nusxalash', 'Скопировать номер карты');
  String get sendReceipt => _('Chek rasmini yuklash', 'Загрузить скриншот чека');
  String get sendPdf => _('PDF chekni yuklash', 'Загрузить чек в PDF');
  String get sending => _('Yuborilmoqda…', 'Отправляем…');
  String get receiptInChat => _('Chekni botning chatiga yuborsangiz ham bo‘ladi.', 'Чек можно отправить и прямо в чат бота.');
  String get reviewTitle => _('Chek tekshirilmoqda', 'Чек проверяется');
  String get reviewHint => _('Tasdiqlangach havola shu yerda va botning chatida chiqadi.',
      'После подтверждения ссылка появится здесь и в чате бота.');
  String get rejected => _('Chek tasdiqlanmadi. To‘lovni tekshirib, chekning aniq rasmini qaytadan yuklang.', 'Чек не подтверждён. Проверьте перевод и загрузите чёткий снимок чека ещё раз.');
  String get retry => _('Qayta urinish', 'Повторить');
  String pending(String name, String status) => switch (status) {
        'done' => _('$name: havola tayyor', '$name: ссылка готова'),
        'review' => _('$name: chek tekshirilmoqda', '$name: чек проверяется'),
        _ => _('$name: to‘lov kutilmoqda', '$name: ждём оплату'),
      };

  /// What went wrong, by the code the server gives.
  String problem(String code) => switch (code) {
        'not_ready' => _('Hozircha havola olib bo‘lmaydi. Birozdan keyin urinib ko‘ring.', 'Сейчас получить ссылку нельзя. Попробуйте чуть позже.'),
        'no_bouquet' => _('Pro hozircha sotilmayapti. Sovg‘alarni olib tashlang, boshqa hikoyani tanlang va qayta urinib ko‘ring.', 'Pro сейчас не продаётся. Уберите подарки, выберите другую историю и попробуйте снова.'),
        'in_review' => _('Oldingi cheklaringiz tekshirilmoqda. Biroz kuting.', 'Ваши предыдущие чеки проверяются. Подождите немного.'),
        'unreadable' => _('Bu faylni o‘qib bo‘lmadi. Boshqasini tanlang yoki chekni botning chatiga yuboring.', 'Не удалось прочитать файл. Выберите другой или отправьте чек в чат бота.'),
        'bad_file' => _('Chek rasm yoki PDF bo‘lishi kerak.', 'Чек должен быть изображением или PDF.'),
        'too_large' => _('Fayl juda katta. 20 MB dan kichigini tanlang.', 'Файл слишком большой. Выберите файл меньше 20 МБ.'),
        'send_failed' => _('Chekni yuborib bo‘lmadi. Birozdan keyin qayta urinib ko‘ring.', 'Не удалось отправить чек. Попробуйте чуть позже.'),
        'telegram' => _('Ilovani yopib, botdan qayta oching.', 'Закройте приложение и откройте его из бота снова.'),
        _ => _('Server javob bermadi. Internetni tekshirib, qayta urinib ko‘ring.', 'Сервер не ответил. Проверьте интернет и повторите.'),
      };
  String get noLink => _('Bunday havola yo‘q', 'Такой ссылки нет');
  String get noLinkSub => _('Havola to‘liq nusxalanganini tekshiring.', 'Проверьте, полностью ли скопирована ссылка.');
  String get again => _('Qayta ko‘rish', 'Ещё раз');
  String get close => _('Yopish', 'Закрыть');
  String get closed => _('Endi sahifani yopsangiz bo‘ladi', 'Теперь страницу можно закрыть');
  String get meToo => _('Men ham yasamoqchiman', 'Хочу сделать так же');
  String get own => _('O‘zim ham yarataman', 'Создать своё');
  String get back => _('Orqaga', 'Назад');
  String get sound => _('Ovoz', 'Звук');

  List<(String, String)> get letters => ru
      ? const [
          ('Нежно', 'С тобой даже самый обычный день становится тёплым. Спасибо, что ты есть рядом.'),
          ('Признание', 'Я давно хочу тебе это сказать: ты мой самый дорогой человек. Я люблю тебя.'),
          ('На Новый год', 'Пусть в новом году у нас будет ещё больше счастливых дней вместе. С Новым годом, любовь моя!'),
        ]
      : const [
          ('Mayin', 'Sen bilan eng oddiy kun ham iliq bo‘lib qoladi. Yonimda borliging uchun rahmat.'),
          ('Izhor', 'Buni senga anchadan beri aytmoqchi edim: sen men uchun eng aziz insonsan. Men seni sevaman.'),
          ('Yangi yilga', 'Yangi yilda birga o‘tadigan baxtli kunlarimiz yanada ko‘p bo‘lsin. Yangi yiling bilan, sevgilim!'),
        ];
  List<String> get questions => ru
      ? const ['Ты меня любишь?', 'Выйдешь за меня?', 'Пойдём на свидание?']
      : const ['Meni sevasanmi?', 'Menga turmushga chiqasanmi?', 'Uchrashuvga chiqamizmi?'];
}
