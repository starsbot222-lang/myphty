"""What the bot says to customers, in Uzbek and Russian."""

# What the regular messages are about, in turn, and whether it is one of the extras.
NEWS = [("love", False), ("birthday", False), ("bouquet", True), ("question", False), ("portrait", True), ("roses", True), ("letter", False)]

UZ = {
    "start": "❤️ <b>Myphty</b>\n\nSevgingizni 40 tilda izhor qiling yoki tug‘ilgan kun bilan tabriklang 🎂 Ism yozing, maktub qo‘shing va qanday chiqishini ko‘ring. Tayyor havolani shu yerdan olasiz.",
    "open_app": "💌 Tabrik yaratish",
    "menu": "Yaratish",
    "your_id": "Sizning ID raqamingiz: <code>{id}</code>",
    "pay": "🧾 <b>{name}</b> uchun tabrik tayyor.\n\nHavolani olish uchun <b>{price}</b> o‘tkazing:\n💳 <code>{card}</code>\n👤 {holder}{links}\n\nKeyin chek rasmini (skrinshot yoki PDF) shu yerga yuboring.",
    "pay_links": "\n\n🔗 Shu to‘lov bilan jami {n} ta havola yaratasiz.",
    "left": "🔗 Yana <b>{n} ta</b> havola yaratishingiz mumkin.",
    "none_left": "🔗 To‘lovingizdagi havolalar tugadi. Keyingi havola uchun qaytadan to‘laysiz.",
    "review": "⏳ Chek qabul qilindi. Tasdiqlangach havola shu yerga keladi.",
    "in_review": "⏳ Oldingi chekingiz tekshirilmoqda. Biroz kuting.",
    "no_order": "Avval ilovada tabrik yarating, keyin chekni yuboring.",
    "send_failed": "Chekni yuborib bo‘lmadi. Birozdan keyin qayta urinib ko‘ring.",
    "send_again": "⚠️ <b>{name}</b> uchun yuborgan chekingiz yetib bormadi. Iltimos, chekni shu yerga qaytadan yuboring, qayta to‘lash kerak emas.",
    "rejected": "❌ <b>{name}</b> uchun yuborgan chekingiz tasdiqlanmadi.\n\nTo‘lovni tekshirib, chekni shu yerga qaytadan yuboring.",
    "not_receipt": "❌ Bu rasm chekka o‘xshamaydi.\n\n<b>{name}</b> uchun havolani olish uchun pulni o‘tkazib, chekning aniq skrinshotini yoki PDF faylini shu yerga yuboring.",
    "revoked": "❌ <b>{name}</b> uchun to‘lov kartaga kelib tushmadi, shuning uchun havola o‘chirildi.\n\nAgar bu xato bo‘lsa, chekni shu yerga qaytadan yuboring.",
    "done": "✅ <b>{name}</b> uchun havola tayyor:\n{link}\n\nXohlagan paytingiz yuboring: 1 kunlik muddat havola birinchi marta ochilganda boshlanadi. O‘zingiz «Ochish» tugmasi orqali ko‘rsangiz, hisobga kirmaydi.",
    "open_link": "Ochish",
    "share": "Yuborish",
    "share_text": "Senga bir narsa aytmoqchiman ❤️",
    "gift": "Senga sovg‘am bor 🎁",
    "gift_formal": "Sizga sovg‘am bor 🎁",
    "formal": ("ona", "dada", "aka", "opa", "ustoz"),  # whom one calls "siz"
    "yes": "💌 <b>{name}</b> javob berdi!\n\n«{question}»\n— <b>Ha</b> ❤️",
    "thanks": "🎂 <b>{name}</b> shamlarni pufladi va sizga <b>rahmat</b> aytdi ❤️",
    "free": "🎁 Sizga havolalar butun umrga bepul qilindi!",
    "expelled": "ℹ️ Sizda bepul havola yaratish huquqi bekor qilindi. Yangi havola uchun qaytadan to‘lov kerak bo‘ladi.",
    "links_ended": "Oldingi havolalaringiz ham endi ochilmaydi.",
    "failed": "Xatolik yuz berdi. Birozdan keyin qayta urinib ko‘ring.",
    "sum": "so‘m",
    "quiet": "🔕 Bunday xabar kerak emas",
    "loud": "🔔 Yana yuborilsin",
    "quiet_now": "Endi bunday xabarlar kelmaydi",
    "loud_now": "Xabarlar yana keladi",
    "news": {
        "love": "❤️ <b>Aytolmay yurgan gapingiz bormi?</b>\n\nIsmini yozing, qolganini Myphty aytadi: xat ochiladi, ichidan kitob chiqadi va 40 tildagi «Men seni sevaman» so‘zlaridan katta yurak yig‘iladi.\n\nQanday chiqishini ko‘rish bepul 👇",
        "birthday": "🎂 <b>Yaqinlaringizdan kimning tug‘ilgan kuni yaqin?</b>\n\nUnga sovg‘a qutisi yuboring: quti ochiladi, tort chiqadi, u telefonga puflasa, shamlar o‘chadi! Keyin mushaklar va sizning tilaklaringiz.\n\nOnangiz, dadangiz, do‘stingiz uchun, hozir tayyorlab qo‘ying 👇",
        "bouquet": "💐 <b>Gul sovg‘a qilish uchun sabab shart emas</b>\n\n30 xil guldan o‘zingiz guldasta tuzing: har bir barg mayda «sevaman» so‘zlaridan chizilgan. Uni tabrik ichiga qo‘shsangiz, ekranda ochilib chiqadi.\n\nGullarni ko‘rib chiqing 👇",
        "question": "😄 <b>«Yo‘q» deb bo‘lmaydigan savol</b>\n\nTabrik oxiriga savol qo‘ying, masalan: «Meni sevasanmi?» U «Yo‘q»ni bosmoqchi bo‘lsa, tugma qochib ketadi. «Ha» desa, javobi darrov sizga shu yerga keladi.\n\nSinab ko‘ring 👇",
        "portrait": "🖼 <b>Uning rasmi yorug‘ zarralardan yig‘ilsa-chi?</b>\n\nBitta rasm tanlaysiz, Myphty undan minglab zarrachalardan iborat portret yasaydi. U tabrik ichida ko‘z oldida paydo bo‘ladi.\n\nRasm telefoningizdan chiqmaydi: faqat tayyor portret saqlanadi. Ko‘rib chiqing 👇",
        "roses": "🌹 <b>Hech qachon so‘limaydigan katta guldasta</b>\n\nAtirgullarning rangini o‘zingiz tanlaysiz, hatto ikki xil rangni aralashtirsa ham bo‘ladi. Ular tabrik ichida birin-ketin ochiladi.\n\nQaysi rang unga yoqadi? 👇",
        "letter": "✍️ <b>Ikki og‘iz iliq so‘z yozing</b>\n\nMaktubingiz uning ko‘z oldida harfma-harf yoziladi. Qachondan beri birga ekaningizni belgilasangiz, necha kun o‘tgani ham chiqadi.\n\nHavolani xohlagan paytingiz yuborasiz: uning vaqti birinchi marta ochilgandagina boshlanadi 👇",
    },
}

RU = {
    "start": "❤️ <b>Myphty</b>\n\nПризнайтесь в любви на 40 языках или поздравьте с днём рождения 🎂 Введите имя, добавьте письмо и посмотрите, что получится. Готовую ссылку вы получите здесь.",
    "open_app": "💌 Создать открытку",
    "menu": "Создать",
    "your_id": "Ваш ID: <code>{id}</code>",
    "pay": "🧾 Открытка для <b>{name}</b> готова.\n\nЧтобы получить ссылку, переведите <b>{price}</b>:\n💳 <code>{card}</code>\n👤 {holder}{links}\n\nЗатем отправьте сюда чек (скриншот или PDF).",
    "pay_links": "\n\n🔗 Этого платежа хватит на несколько ссылок, всего: {n}.",
    "left": "🔗 Осталось ссылок: <b>{n}</b>.",
    "none_left": "🔗 Оплаченные ссылки закончились. За следующую нужно будет заплатить снова.",
    "review": "⏳ Чек получен. После подтверждения ссылка придёт сюда.",
    "in_review": "⏳ Ваш предыдущий чек проверяется. Подождите немного.",
    "no_order": "Сначала создайте открытку в приложении, затем отправьте чек.",
    "send_failed": "Не удалось отправить чек. Попробуйте чуть позже.",
    "send_again": "⚠️ Ваш чек для <b>{name}</b> не дошёл. Пожалуйста, отправьте его сюда ещё раз, платить снова не нужно.",
    "rejected": "❌ Чек для <b>{name}</b> не подтверждён.\n\nПроверьте перевод и отправьте чек сюда ещё раз.",
    "not_receipt": "❌ Это не похоже на чек.\n\nЧтобы получить ссылку для <b>{name}</b>, сделайте перевод и отправьте сюда чёткий скриншот чека или PDF.",
    "revoked": "❌ Перевод за открытку для <b>{name}</b> не поступил на карту, поэтому ссылка удалена.\n\nЕсли это ошибка, отправьте чек сюда ещё раз.",
    "done": "✅ Ссылка для <b>{name}</b> готова:\n{link}\n\nОтправьте, когда захотите: ссылка проработает 1 день с первого открытия. Ваш просмотр по кнопке «Открыть» не считается.",
    "open_link": "Открыть",
    "share": "Отправить",
    "share_text": "Хочу тебе кое-что сказать ❤️",
    "gift": "У меня для тебя подарок 🎁",
    "gift_formal": "У меня для вас подарок 🎁",
    "formal": ("ustoz",),
    "yes": "💌 <b>{name}</b> отвечает!\n\n«{question}»\n— <b>Да</b> ❤️",
    "thanks": "🎂 <b>{name}</b> — свечи задуты, и вам говорят <b>спасибо</b> ❤️",
    "free": "🎁 Теперь ссылки для вас бесплатны навсегда!",
    "expelled": "ℹ️ Право бесплатно создавать ссылки для вас отменено. За новую ссылку нужно будет заплатить снова.",
    "links_ended": "Ваши прежние ссылки тоже больше не открываются.",
    "failed": "Произошла ошибка. Попробуйте чуть позже.",
    "sum": "сум",
    "quiet": "🔕 Не присылать такое",
    "loud": "🔔 Присылать снова",
    "quiet_now": "Такие сообщения больше не придут",
    "loud_now": "Сообщения снова будут приходить",
    "news": {
        "love": "❤️ <b>Есть слова, которые трудно сказать?</b>\n\nВпишите имя, остальное скажет Myphty: откроется письмо, из него появится книга, а из «Я тебя люблю» на 40 языках соберётся большое сердце.\n\nПосмотреть, что получится, можно бесплатно 👇",
        "birthday": "🎂 <b>У кого из близких скоро день рождения?</b>\n\nОтправьте подарочную коробку: из неё появится торт, и свечи погаснут, если подуть на телефон! А потом салют и ваши пожелания.\n\nДля мамы, папы, друга, приготовьте заранее 👇",
        "bouquet": "💐 <b>Цветы дарят и без повода</b>\n\nСоберите свой букет из 30 видов цветов: каждый лепесток нарисован маленькими словами любви. Добавьте его в открытку, и он распустится на экране.\n\nПосмотрите цветы 👇",
        "question": "😄 <b>Вопрос, на который нельзя ответить «Нет»</b>\n\nДобавьте в конец открытки вопрос, например: «Ты меня любишь?» Кнопка «Нет» убегает от пальца, а ответ «Да» сразу придёт вам сюда.\n\nПопробуйте 👇",
        "portrait": "🖼 <b>А если портрет соберётся из частиц света?</b>\n\nВыберите фото, и Myphty сделает из него портрет из тысяч светящихся частиц. Он появится прямо в открытке.\n\nСамо фото не покидает ваш телефон, сохраняется только готовый портрет. Посмотрите 👇",
        "roses": "🌹 <b>Большой букет, который никогда не завянет</b>\n\nЦвет роз выбираете вы, можно смешать даже два. В открытке они раскрываются одна за другой.\n\nКакой цвет понравится больше? 👇",
        "letter": "✍️ <b>Напишите пару тёплых слов</b>\n\nВаше письмо пишется на экране буква за буквой. А если указать день знакомства, будет видно, сколько дней вы вместе.\n\nСсылку можно отправить когда угодно: её время начнётся, только когда её впервые откроют 👇",
    },
}


def texts(lang):
    return RU if lang == "ru" else UZ


def money(n, lang="uz"):
    return f"{n:,}".replace(",", " ") + " " + texts(lang)["sum"]


def card_text(card):
    return " ".join(card[i:i + 4] for i in range(0, len(card), 4))
