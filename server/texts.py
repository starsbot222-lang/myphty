"""What the bot says to customers, in Uzbek and Russian."""

UZ = {
    "start": "❤️ <b>Morphy</b>\n\nSevgingizni 40 tilda izhor qiling: ism yozing, maktub qo‘shing va qanday chiqishini ko‘ring. Tayyor havolani shu yerdan olasiz.",
    "open_app": "💌 Tabrik yaratish",
    "menu": "Yaratish",
    "your_id": "Sizning ID raqamingiz: <code>{id}</code>",
    "pay": "🧾 <b>{name}</b> uchun tabrik tayyor.\n\nHavolani olish uchun <b>{price}</b> o‘tkazing:\n💳 <code>{card}</code>\n👤 {holder}\n\nKeyin chek rasmini (skrinshot yoki PDF) shu yerga yuboring.",
    "review": "⏳ Chek qabul qilindi. Tasdiqlangach havola shu yerga keladi.",
    "in_review": "⏳ Oldingi chekingiz tekshirilmoqda. Biroz kuting.",
    "no_order": "Avval ilovada tabrik yarating, keyin chekni yuboring.",
    "send_failed": "Chekni yuborib bo‘lmadi. Birozdan keyin qayta urinib ko‘ring.",
    "rejected": "❌ <b>{name}</b> uchun yuborgan chekingiz tasdiqlanmadi.\n\nTo‘lovni tekshirib, chekni shu yerga qaytadan yuboring.",
    "done": "✅ <b>{name}</b> uchun havola tayyor:\n{link}\n\nHavola 1 kun amal qiladi.",
    "open_link": "Ochish",
    "share": "Yuborish",
    "share_text": "Senga bir narsa aytmoqchiman ❤️",
    "yes": "💌 <b>{name}</b> javob berdi!\n\n«{question}»\n— <b>Ha</b> ❤️",
    "free": "🎁 Sizga havolalar butun umrga bepul qilindi!",
    "failed": "Xatolik yuz berdi. Birozdan keyin qayta urinib ko‘ring.",
    "sum": "so‘m",
}

RU = {
    "start": "❤️ <b>Morphy</b>\n\nПризнайтесь в любви на 40 языках: введите имя, добавьте письмо и посмотрите, что получится. Готовую ссылку вы получите здесь.",
    "open_app": "💌 Создать признание",
    "menu": "Создать",
    "your_id": "Ваш ID: <code>{id}</code>",
    "pay": "🧾 Признание для <b>{name}</b> готово.\n\nЧтобы получить ссылку, переведите <b>{price}</b>:\n💳 <code>{card}</code>\n👤 {holder}\n\nЗатем отправьте сюда чек (скриншот или PDF).",
    "review": "⏳ Чек получен. После подтверждения ссылка придёт сюда.",
    "in_review": "⏳ Ваш предыдущий чек проверяется. Подождите немного.",
    "no_order": "Сначала создайте признание в приложении, затем отправьте чек.",
    "send_failed": "Не удалось отправить чек. Попробуйте чуть позже.",
    "rejected": "❌ Чек для <b>{name}</b> не подтверждён.\n\nПроверьте перевод и отправьте чек сюда ещё раз.",
    "done": "✅ Ссылка для <b>{name}</b> готова:\n{link}\n\nСсылка действует 1 день.",
    "open_link": "Открыть",
    "share": "Отправить",
    "share_text": "Хочу тебе кое-что сказать ❤️",
    "yes": "💌 <b>{name}</b> отвечает!\n\n«{question}»\n— <b>Да</b> ❤️",
    "free": "🎁 Теперь ссылки для вас бесплатны навсегда!",
    "failed": "Произошла ошибка. Попробуйте чуть позже.",
    "sum": "сум",
}


def texts(lang):
    return RU if lang == "ru" else UZ


def money(n, lang="uz"):
    return f"{n:,}".replace(",", " ") + " " + texts(lang)["sum"]


def card_text(card):
    return " ".join(card[i:i + 4] for i in range(0, len(card), 4))
