"""What happens in the chat: receipts from customers, settings for the admin."""
import asyncio
import json
import re
import time
from datetime import datetime
from html import escape

from news import TASHKENT
from shop import LINKS, UNREACHED, Refused
from telegram import TelegramError
from texts import card_text, money, texts

ASK = {
    "price": f"💰 {LINKS} ta havola necha so‘m? Mijoz shu narxga {LINKS} ta havola yaratadi, keyin qaytadan to‘laydi. Raqam yozing, masalan: <code>15000</code>\n\n0 yozsangiz, hammaga bepul bo‘ladi.",
    "bouquet": "⭐️ Pro necha so‘m? Guldasta, katta guldasta (101 ta atirgul), rasmdan portret, koinot, Parij va to‘rt fasl hikoyalari: hammasiga bitta narx. Mijoz buni bir marta, havola bilan birga to‘laydi, keyin hammasi unga doim ochiq. Raqam yozing, masalan: <code>10000</code>\n\n0 yozsangiz, bepul bo‘ladi. <code>-</code> yozsangiz, mijozlarga ko‘rinmaydi.",
    "card": "💳 Karta raqami va egasining ismini bitta xabarda yozing, masalan:\n<code>8600 1234 5678 9012 Aliyev Vali</code>",
    "buyer": "🔎 Mijozning Telegram ID raqamini yozing. U har bir chek ostida 🆔 yonida turadi.",
    "free": "🎁 Kimga bepul qilamiz? Uning Telegram ID raqamini yozing.\n\nU ID raqamini botga /id deb yozib bilib oladi.",
}

PAGE = 10  # customers listed at a time


class Bot:
    def __init__(self, shop, news):
        self.shop, self.news, self.telegram = shop, news, shop.telegram
        self.name = ""  # known once Telegram has been asked

    async def handle(self, update):
        if query := update.get("callback_query"):
            if query["data"] in ("news:quiet", "news:loud"):
                await self._choose(query)
            elif query["from"]["id"] == self.shop.admin:
                await self._pressed(query)
            return
        message = update.get("message")
        if not message or message["chat"]["type"] != "private" or "from" not in message:
            return
        user, text = message["from"], message.get("text", "")
        await self.news.remember(user)
        t, say = texts(user.get("language_code")), lambda *a: self.shop.tell(user["id"], *a)
        admin = user["id"] == self.shop.admin
        command = re.match(r"/(\w+)", text)
        if command and admin and await self.shop.setting("asked"):
            await self.shop.set("asked", "")  # a command cancels a question
        if command and command[1] == "id":
            await say(t["your_id"].format(id=user["id"]))
        elif command and command[1] == "admin" and admin:
            await self._panel()
        elif admin and not command and text and (asked := await self.shop.setting("asked")):
            await self._answered(asked, text)
        elif message.get("photo") or message.get("document"):
            if admin:
                self.shop.later(self._try_out(message, say))  # Telegram waits for an answer, but not for long
            else:
                await self._receipt(message, t, say)
        else:
            await say(t["start"], [[{"text": t["open_app"], "web_app": {"url": self.shop.url + "/"}}]])
            if admin:
                await self._panel()

    async def _choose(self, query):
        """Somebody does not want the regular messages, or does again."""
        t, wanted = texts(query["from"].get("language_code")), query["data"] == "news:loud"
        await self.news.choose(query["from"]["id"], wanted)
        await self._answer(query, t["loud_now" if wanted else "quiet_now"])
        if message := query.get("message"):
            try:
                await self.telegram.call("editMessageReplyMarkup", chat_id=message["chat"]["id"], message_id=message["message_id"], reply_markup={"inline_keyboard": [
                    [{"text": t["open_app"], "web_app": {"url": self.shop.url + "/"}}],
                    [{"text": t["quiet"], "callback_data": "news:quiet"} if wanted else {"text": t["loud"], "callback_data": "news:loud"}]]})
            except TelegramError as e:
                print("buttons not changed:", e, flush=True)

    async def _answer(self, query, note=None):
        try:
            await self.telegram.call("answerCallbackQuery", callback_query_id=query["id"], text=note)
        except TelegramError:
            pass  # pressed too long ago, while the server slept

    async def _receipt(self, message, t, say):
        try:
            await self.shop.submit_receipt(message["from"], **sent_file(message))
            await say(t["review"])
        except Refused as e:
            await say(t[str(e)])

    # The admin

    async def _try_out(self, message, say):
        """Shows the admin, who pays for nothing, how a receipt would be read."""
        price = await self.shop.price()
        if not price or not (await self.shop.card())[0]:
            return await say("Avval narx va kartani kiriting. /admin")
        [file_id] = sent_file(message).values()
        await say("⏳ O‘qiyapman…")
        began = time.monotonic()
        try:
            text, against, doubts, _ = await self.shop.read(file_id, price)
            other = await self.shop.is_other_picture(text, price)
        except TelegramError as e:
            print("receipt not read:", e, flush=True)
            return await say(texts("uz")["failed"])
        await say(f"🤖 <b>Sinov</b> ({time.monotonic() - began:.0f} soniyada o‘qidim). Mijoz shu chekni yuborsa, "
                  + ("bot darrov rad etadi: bu chekka o‘xshamaydi ❌" if other
                     else "bot o‘zi tasdiqlamaydi va sizga qoldiradi:\n• " + escape("\n• ".join(against)) if against
                     else "bot o‘zi tasdiqlaydi ✅" + ("\n\nSizga shuni ham aytadi:\n• " + escape("\n• ".join(doubts)) if doubts else ""))
                  + (f"\n\nO‘qigani:\n<pre>{escape(text[:2500])}</pre>" if text and text.strip() else ""))

    async def _panel(self):
        shop = self.shop
        price, extras, (card, holder), free, auto, buyers, waiting = await asyncio.gather(
            shop.price(), shop.extras_price(), shop.card(), shop.free_users(), shop.checks_receipts(), shop.buyers(), shop.waiting())
        lines = [
            "⚙️ <b>Admin</b>\n",
            f"💰 {LINKS} ta havola narxi: " + ("<b>kiritilmagan</b>" if price is None else "<b>hammaga bepul</b>" if price == 0 else f"<b>{money(price)}</b>"),
            "⭐️ Pro narxi: " + ("<b>kiritilmagan</b>, mijozlarga ko‘rinmaydi" if extras is None else "<b>bepul</b>" if extras == 0 else f"<b>+{money(extras)}</b>"),
            "💳 Karta: " + (f"<code>{card_text(card)}</code> {escape(holder)}" if card else "<b>kiritilmagan</b>"),
            f"👥 Sotib olganlar: <b>{len(buyers)}</b>",
            f"🎁 Bepul foydalanuvchilar: <b>{len(free)}</b>",
            "🤖 Cheklar: " + ("chek bo‘lsa, <b>bot o‘zi tasdiqlaydi</b>" if auto else "hammasini <b>siz tasdiqlaysiz</b>"),
            "\nBot chekni qanday o‘qishini ko‘rish uchun shu yerga chek yuboring.",
        ]
        if not shop.db.lasting:
            lines.append("\n⚠️ DATABASE_URL yo‘q: server qayta yonganda narx, karta, bepul ro‘yxat va havolalar o‘chib ketadi.")
        await shop.tell(shop.admin, "\n".join(lines), [
            *([[{"text": f"⏳ Javob kutayotgan cheklar: {len(waiting)}", "callback_data": "waiting"}]] if waiting else []),
            [{"text": "💰 Havola narxi", "callback_data": "ask:price"}, {"text": "⭐️ Pro narxi", "callback_data": "ask:bouquet"}],
            [{"text": "💳 Karta", "callback_data": "ask:card"}],
            [{"text": "🤖 Avto-tasdiqni " + ("o‘chirish" if auto else "yoqish"), "callback_data": "auto:" + ("off" if auto else "on")}],
            [{"text": "👥 Sotib olganlar", "callback_data": "buyers:0"}, {"text": "📣 Xabarlar", "callback_data": "news:"}],
            [{"text": "🎁 Bepul berish", "callback_data": "ask:free"}, {"text": "📋 Bepullar", "callback_data": "list"}],
        ])

    async def _pressed(self, query):
        shop, (action, _, value) = self.shop, query["data"].partition(":")
        note = None
        if action in ("ok", "no", "undo", "paid"):
            note = await self._verdict(query, int(value), action)
        elif action == "auto":
            await shop.set("auto", value)
            await self._panel()
        elif action == "news":
            await self._news(value)
        elif action == "ask" and value in ASK:
            await shop.set("asked", value)
            await shop.tell(shop.admin, ASK[value])
        elif action == "waiting":
            await self._waiting()
        elif action == "buyers":
            await self._buyers(int(value))
        elif action == "buyer":
            await self._buyer(int(value))
        elif action in ("out", "outall"):
            note = await self._expel(int(value), links=action == "outall")
        elif action == "list":
            await self._list()
        elif action == "drop":
            await shop.unmake_free(int(value))
            note = "Ro‘yxatdan olindi"
            await self._list()
        await self._answer(query, note)

    async def _verdict(self, query, order_id, action):
        shop = self.shop
        order = await (shop.revoke(order_id) if action == "undo" else shop.accept(order_id) if action == "paid" else shop.decide(order_id, action == "ok"))
        if not order:
            return "Bu chek bo‘yicha javob berilgan"
        note = {"ok": "✅ Tasdiqlandi", "paid": "✅ Tasdiqlandi", "no": "❌ Rad etildi", "undo": "❌ Pul tushmagan, havola o‘chirildi"}[action]
        if not order["reached"]:
            note += " " + UNREACHED
        if message := query.get("message"):
            method, field = ("editMessageText", "text") if message.get("text") else ("editMessageCaption", "caption")
            try:
                await self.telegram.call(method, chat_id=message["chat"]["id"], message_id=message["message_id"],
                                         **{field: message.get(field, "").rpartition("\n\n")[0] + "\n\n" + note})
            except TelegramError as e:
                print("caption not changed:", e, flush=True)
        return note

    async def _answered(self, asked, text):
        shop = self.shop
        if asked == "bouquet" and text.strip() == "-":
            await shop.set("bouquet", "")
        elif asked in ("price", "bouquet"):
            digits = re.sub(r"[\s.,]|so.?m|сум", "", text.lower())
            if not re.fullmatch(r"\d{1,9}", digits):
                return await shop.tell(shop.admin, "Faqat raqam yozing, masalan: <code>15000</code>")
            await shop.set(asked, int(digits))
        elif asked == "card":
            number = re.search(r"(?:\d[ -]?){15}\d(?!\d)", text)
            holder = re.sub(r"\s+", " ", text.replace(number[0], " ")).strip() if number else ""
            if not number or not holder:
                return await shop.tell(shop.admin, "16 xonali karta raqami va egasining ismini yozing, masalan:\n<code>8600 1234 5678 9012 Aliyev Vali</code>")
            await shop.set("card", re.sub(r"\D", "", number[0]) + " " + holder[:60])
        elif asked == "free":
            if not re.fullmatch(r"\d{5,15}", text.strip()):
                return await shop.tell(shop.admin, "ID faqat raqamlardan iborat, masalan: <code>123456789</code>")
            await self._make_free(int(text))
        elif asked == "buyer":
            if not re.fullmatch(r"\d{5,15}", text.strip()):
                return await shop.tell(shop.admin, "ID faqat raqamlardan iborat, masalan: <code>123456789</code>")
            await shop.set("asked", "")
            return await self._buyer(int(text))
        await shop.set("asked", "")
        await self._panel()

    async def _name(self, user_id):
        try:
            chat = await self.telegram.call("getChat", chat_id=user_id)
        except TelegramError:
            return ""  # has not opened the bot yet
        return " ".join(filter(None, [chat.get("first_name"), chat.get("last_name")]))

    async def _news(self, wish):
        """The messages that go to everybody every other day."""
        shop, news = self.shop, self.news
        if wish == "show":
            await news.show(shop.admin)
        elif wish in ("on", "off"):
            await shop.set("news", wish)
        on, (wanted, quiet), due, topics = await news.on(), await news.count(), await news.next(), await news.topics()
        await shop.tell(shop.admin, "\n".join(filter(None, [
            "📣 <b>Xabarlar</b>\n\nBot 2 kunda bir marta hammaga nima qilish mumkinligini yozadi: " + ("<b>yoqilgan</b>" if on else "<b>o‘chirilgan</b>"),
            f"👥 Oladiganlar: <b>{wanted}</b>" + (f", {quiet} kishi istamagan" if quiet else ""),
            f"🕕 Keyingisi: <b>{datetime.fromtimestamp(due, TASHKENT):%d.%m, %H:%M}</b>" if on and topics else None,
            None if topics else "⚠️ Avval narxni kiriting, ungacha hech narsa yuborilmaydi.",
        ])), [
            [{"text": "🔕 O‘chirish" if on else "🔔 Yoqish", "callback_data": "news:" + ("off" if on else "on")}],
            *([[{"text": f"👀 Hammasini ko‘rish ({len(topics)})", "callback_data": "news:show"}]] if topics else []),
        ])

    async def _waiting(self):
        """Orders that wait for the admin, in case a receipt has been overlooked or got lost."""
        shop, orders = self.shop, await self.shop.waiting()
        if not orders:
            return await shop.tell(shop.admin, "Javob kutayotgan chek yo‘q ✅")
        names = await asyncio.gather(*(self._name(order["user_id"]) for order in orders[:PAGE]))
        for order, name in zip(orders, names):
            await shop.tell(shop.admin, f"⏳ <b>Buyurtma #{order['id']}</b>\n💰 <b>{money(order['price'])}</b>\n👤 {escape(name) or 'Ismi noma’lum'}\n"
                            f"🆔 <code>{order['user_id']}</code>\n💌 Kimga: {escape(json.loads(order['greeting'])['name'])}"
                            "\n\nCheki yuqorida bo‘lmasa, kartangizga pul tushganiga qarab javob bering.", [[
                                {"text": "✅ Ha", "callback_data": f"ok:{order['id']}"}, {"text": "❌ Yo‘q", "callback_data": f"no:{order['id']}"}]])
        if len(orders) > PAGE:
            await shop.tell(shop.admin, f"Yana {len(orders) - PAGE} ta bor.", [[{"text": "⏳ Keyingilari", "callback_data": "waiting"}]])

    async def _buyers(self, start):
        """Those who have paid, a page at a time."""
        shop, buyers = self.shop, await self.shop.buyers()
        start = start if start < len(buyers) else 0
        page = buyers[start:start + PAGE]
        names = await asyncio.gather(*(self._name(user_id) for user_id, _ in page))
        turn = [{"text": text, "callback_data": f"buyers:{to}"} for text, to in (("⬅️", start - PAGE), ("➡️", start + PAGE)) if 0 <= to < len(buyers)]
        await shop.tell(shop.admin, f"👥 Sotib olganlar: {len(buyers)}" + ("\nBatafsil ko‘rish yoki chiqarish uchun ustiga bosing." if buyers else ""), [
            *([{"text": f"{name or user_id} · {money(paid)}", "callback_data": f"buyer:{user_id}"}] for (user_id, paid), name in zip(page, names)),
            *([turn] if turn else []),
            [{"text": "🔎 ID bo‘yicha topish", "callback_data": "ask:buyer"}],
        ])

    async def _buyer(self, user_id):
        """What one customer has, and the buttons that take it away."""
        shop = self.shop
        name, buyers, (left, extras), free, links = await asyncio.gather(
            self._name(user_id), shop.buyers(), shop.bought(user_id), shop.free_users(), shop.open_links(user_id))
        paid, given = dict(buyers).get(user_id), user_id in [u["user_id"] for u in free]
        buttons = []
        if paid or given:
            buttons.append([{"text": "🚪 Chiqarish", "callback_data": f"out:{user_id}"}])
        if links:
            buttons.append([{"text": "🚪 Chiqarish, havolalari ham o‘chsin", "callback_data": f"outall:{user_id}"}])
        await shop.tell(shop.admin, "\n".join(filter(None, [
            f"👤 <b>{escape(name) or 'Ismi noma’lum'}</b>\n🆔 <code>{user_id}</code>",
            f"💰 To‘lagan: <b>{money(paid)}</b>" + (" (gullar va portret ham ochiq)" if extras else "") if paid else "💰 Amaldagi to‘lovi yo‘q",
            ("🎟 Yana yaratishi mumkin: " + ("<b>cheksiz</b> (cheklovdan oldin to‘lagan)" if left is None else f"<b>{left} ta</b>")) if paid else None,
            "🎁 Bepul ro‘yxatida" if given else None,
            f"🔗 Ishlab turgan havolalari: <b>{links}</b>",
            "\nChiqarilgan odam yangi havola uchun qaytadan to‘laydi, chekini faqat siz tasdiqlaysiz." if buttons else None,
        ])), [*buttons, [{"text": "👥 Ro‘yxat", "callback_data": "buyers:0"}]])

    async def _expel(self, user_id, links):
        shop, told = self.shop, await self.shop.expel(user_id, links)
        if told is None:
            return "Bu odam allaqachon chiqarilgan"
        name = await self._name(user_id)
        await shop.tell(shop.admin, f"🚪 <code>{user_id}</code> {escape(name)} chiqarildi. "
                        + ("Havolalari ham endi ochilmaydi." if links else "Oldin yaratgan havolalari ishlayveradi.") + ("" if told else " " + UNREACHED))
        return "Chiqarildi"

    async def _make_free(self, user_id):
        shop, name = self.shop, await self._name(user_id)
        await shop.make_free(user_id, name)
        told = await shop.tell(user_id, texts("uz")["free"])
        await shop.tell(shop.admin, f"✅ <code>{user_id}</code> {escape(name)} endi butun umrga bepul."
                        + ("" if told else "\nU botni hali ochmagan, shuning uchun xabar bormadi. Bepul baribir ishlaydi."))

    async def _list(self):
        users = await self.shop.free_users()
        if not users:
            return await self.shop.tell(self.shop.admin, "Hozircha hech kimga bepul berilmagan.")
        await self.shop.tell(self.shop.admin, f"🎁 Bepul foydalanuvchilar: {len(users)}\nRo‘yxatdan olish uchun ustiga bosing.",
                             [[{"text": f"❌ {u['user_id']} {u['name']}".strip(), "callback_data": f"drop:{u['user_id']}"}] for u in users[:90]])


def sent_file(message):
    """The picture or document in a message, as a named id. Of a picture there are several sizes, the largest last."""
    return {"photo": message["photo"][-1]["file_id"]} if message.get("photo") else {"document": message["document"]["file_id"]}
