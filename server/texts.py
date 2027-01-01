"""What the bot says to customers, in Uzbek and Russian."""

UZ = {
    "start": "❤️ <b>Morphy</b>\n\nSevgingizni 40 tilda izhor qiling yoki tug‘ilgan kun bilan tabriklang 🎂 Ism yozing, maktub qo‘shing va qanday chiqishini ko‘ring. Tayyor havolani shu yerdan olasiz.",
    "open_app": "💌 Tabrik yaratish",
    "menu": "Yaratish",
    "your_id": "Sizning ID raqamingiz: <code>{id}</code>",
    "pay": "🧾 <b>{name}</b> uchun tabrik tayyor.\n\nHavolani olish uchun <b>{price}</b> o‘tkazing:\n💳 <code>{card}</code>\n👤 {holder}\n\nKeyin chek rasmini (skrinshot yoki PDF) shu yerga yuboring.",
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
}

RU = {
    "start": "❤️ <b>Morphy</b>\n\nПризнайтесь в любви на 40 языках или поздравьте с днём рождения 🎂 Введите имя, добавьте письмо и посмотрите, что получится. Готовую ссылку вы получите здесь.",
    "open_app": "💌 Создать открытку",
    "menu": "Создать",
    "your_id": "Ваш ID: <code>{id}</code>",
    "pay": "🧾 Открытка для <b>{name}</b> готова.\n\nЧтобы получить ссылку, переведите <b>{price}</b>:\n💳 <code>{card}</code>\n👤 {holder}\n\nЗатем отправьте сюда чек (скриншот или PDF).",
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
}


def texts(lang):
    return RU if lang == "ru" else UZ


def money(n, lang="uz"):
    return f"{n:,}".replace(",", " ") + " " + texts(lang)["sum"]


def card_text(card):
    return " ".join(card[i:i + 4] for i in range(0, len(card), 4))
