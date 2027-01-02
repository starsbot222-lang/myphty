"""Orders: who has to pay, who has paid, and the links they get."""
import asyncio
import json
import re
import secrets
import time
from datetime import date
from html import escape
from urllib.parse import quote
from weakref import WeakValueDictionary

from ocr import read_text
from receipt import doubts_and_marks, is_receipt, mark_of, may_be_receipt, not_paid, read_well
from telegram import TelegramError
from texts import card_text, money, texts

LINKS = 5  # that one payment is good for
LINK_LIFE = 24 * 3600  # seconds, counted from when the recipient first opens the link; it waits for that as long as need be
REMEMBER = 60  # seconds for which settings are not asked of the database again
MAX_ANSWERS = 5  # so that nobody can flood a sender through an open link
MAX_IN_REVIEW = 3  # nor the admin with receipts
MAX_WRONG = 3  # pictures in a row that the bot refuses by itself
PAUSE = 3  # seconds before a file that could not be fetched is asked for again
CHECKING = "⏳ <b>Bot tekshiryapti</b>, bir-ikki daqiqa kuting. Chek bo‘lsa, o‘zi tasdiqlaydi, tugmani bosish shart emas."
UNREACHED = "(mijozga xabar bormadi, u botni bloklagan bo‘lishi mumkin)"
PAID = "status = 'done' AND price > 0 AND id NOT IN (SELECT order_id FROM ended)"  # orders that give their customer something for good
BOUQUET = re.compile("|".join(f"([a-zA-D][a-h]){{{n}}}" for n in (1, 3, 5, 7)))  # kind and colour of each flower


class Refused(Exception):
    """The request makes no sense right now; the message says why, as a code."""


# What a greeting may have on top, all opened by one payment, and how it is written:
# flowers, the two colours of a hundred and one roses, the light of each point of a portrait.
EXTRAS = {"bouquet": BOUQUET, "roses": re.compile("[a-h]{1,2}"), "portrait": re.compile("[A-Za-z0-9_-]{12288}")}


# Kinds of stories that belong to them too. The app sends the kind, and has to have the story.
PRO_STORIES = {"space", "paris", "seasons", "sands", "knight", "yours", "thread"}
# Until then the story in space cost nothing more, so whoever bought it has not bought Pro.
SPACE_IN_PRO = 1798816071


def clean_greeting(data):
    """Checks what the app sent. The app itself cuts texts to their exact length."""
    limits = {"name": 100, "letter": 3000, "question": 500, "theme": 20, "lang": 2, "since": 10, "kind": 10, "whom": 10,
              "bouquet": 14, "roses": 2, "portrait": 12288}
    if not isinstance(data, dict):
        raise Refused("bad_greeting")
    g = {k: data.get(k) or "" for k in limits}
    if any(not isinstance(v, str) or len(v) > limits[k] for k, v in g.items()) or not g["name"].strip():
        raise Refused("bad_greeting")
    if any(g[extra] and not written.fullmatch(g[extra]) for extra, written in EXTRAS.items()):
        raise Refused("bad_greeting")
    if g["since"]:
        try:
            date.fromisoformat(g["since"])
        except ValueError:
            raise Refused("bad_greeting") from None
    g["name"] = g["name"].strip()
    g["lang"] = "ru" if g["lang"] == "ru" else "uz"
    return g


class Shop:
    def __init__(self, db, telegram, admin, url):
        self.db, self.telegram, self.admin, self.url = db, telegram, admin, url
        self._settings = {}  # key: (value, when it was read)
        self._tasks = set()  # what goes on after the answer has been given
        self._checks = {}  # order id: the task that reads its receipt, until there is a verdict
        self._sent = set()  # orders whose link has reached the chat, as far as is known since the start
        self._wrong = {}  # customer: how many pictures in a row were no receipts
        self._placing = WeakValueDictionary()  # customer: a lock, or two orders at once might both take the last link
        self._reading = asyncio.Lock()  # one at a time, as memory is scarce

    # Settings

    async def setting(self, key):
        value, read = self._settings.get(key, ("", None))
        if read is None or time.monotonic() - read > REMEMBER:
            rows = await self.db.run("SELECT value FROM settings WHERE key = $1", key)
            value = rows[0]["value"] if rows else ""
            self._settings[key] = value, time.monotonic()
        return value

    async def set(self, key, value):
        await self.db.run("INSERT INTO settings (key, value) VALUES ($1, $2) ON CONFLICT (key) DO UPDATE SET value = excluded.value", key, str(value))
        self._settings[key] = str(value), time.monotonic()

    def forget(self, key):
        """Asks the database for it next time."""
        self._settings.pop(key, None)

    async def price(self):
        value = await self.setting("price")
        return int(value) if value else None

    async def extras_price(self):
        """What all the EXTRAS cost together, paid once with a link. None: customers are not offered any."""
        value = await self.setting("bouquet")  # named when flowers were all there was
        return int(value) if value else None

    async def card(self):
        """Number and holder, or two empty strings."""
        number, _, holder = (await self.setting("card")).partition(" ")
        return number, holder

    async def checks_receipts(self):
        """Whether receipts without fault are approved without the admin."""
        return await self.setting("auto") != "off"

    # Who gets links for free

    async def is_free(self, user_id):
        """Whether they pay for nothing at all."""
        if user_id == self.admin:
            return True
        return bool(await self.db.run("SELECT 1 AS yes FROM free_users WHERE user_id = $1", user_id))

    async def bought(self, user_id):
        """How many links they may still make of those they have paid for, and whether they have paid for the EXTRAS, which then stay open for good.

        None stands for any number of links: whoever paid before there was a limit was promised that."""
        rows, [counted] = await asyncio.gather(
            self.db.run(f"SELECT greeting, created, links FROM orders WHERE user_id = $1 AND {PAID}", user_id),
            self.db.run("SELECT sum(links) AS links FROM orders WHERE user_id = $1 AND status = 'done' AND id NOT IN (SELECT order_id FROM ended)", user_id))
        left = None if any(r["links"] is None for r in rows) else max(0, int(counted["links"] or 0))
        return left, any(pro_in(json.loads(r["greeting"]), r["created"]) for r in rows)

    async def left(self, user_id):
        """How many links they may still make before they have to pay again. None if they need not pay at all."""
        free, price, (left, _) = await asyncio.gather(self.is_free(user_id), self.price(), self.bought(user_id))
        return None if free or price == 0 else left

    async def buyers(self):
        """Those who have bought something that still holds, and for how much, the latest first."""
        rows = await self.db.run(f"SELECT user_id, sum(price) AS paid FROM orders WHERE {PAID} GROUP BY user_id ORDER BY max(id) DESC")
        return [(r["user_id"], int(r["paid"])) for r in rows]

    async def open_links(self, user_id):
        """How many links of theirs still work, or wait to be opened."""
        return len(await self.db.run(
            "SELECT id FROM orders WHERE user_id = $1 AND status = 'done' AND (expires IS NULL OR expires > $2)", user_id, int(time.time())))

    async def expel(self, user_id, links):
        """Ends all that this customer has for free, whether bought or given, and on request the links made so far.

        They may buy again, but it is for the admin to approve. None if there is nothing to end, else whether they could be told."""
        ended = await self.db.run("INSERT INTO ended (order_id) SELECT id FROM orders WHERE user_id = $1 AND status = 'done' AND (price > 0 OR links < 0)"
                                  " AND id NOT IN (SELECT order_id FROM ended) RETURNING order_id", user_id)  # also what was taken from the number of links
        ended += await self.db.run("DELETE FROM free_users WHERE user_id = $1 RETURNING user_id", user_id)
        if links:  # whoever was sent one sees that its time is over
            ended += await self.db.run(
                "UPDATE orders SET expires = $1 WHERE user_id = $2 AND status = 'done' AND (expires IS NULL OR expires > $1) RETURNING id", int(time.time()), user_id)
        if not ended:
            return None
        await self._doubt(user_id, True)
        last = await self.db.run("SELECT greeting FROM orders WHERE user_id = $1 ORDER BY id DESC LIMIT 1", user_id)
        t = texts(json.loads(last[0]["greeting"])["lang"] if last else "uz")
        return await self.tell(user_id, t["expelled"] + (" " + t["links_ended"] if links else ""))

    async def free_users(self):
        return await self.db.run("SELECT user_id, name FROM free_users ORDER BY added DESC, user_id")

    async def make_free(self, user_id, name):
        await self.db.run(
            "INSERT INTO free_users (user_id, name, added) VALUES ($1, $2, $3) ON CONFLICT (user_id) DO UPDATE SET name = excluded.name",
            user_id, name, int(time.time()))

    async def unmake_free(self, user_id):
        await self.db.run("DELETE FROM free_users WHERE user_id = $1", user_id)

    # Orders

    def link(self, order):
        return f"{self.url}/?g={order['token']}"

    async def view(self, order):
        """What the app may know about an order of its own user."""
        done = order["status"] == "done"
        card, holder = ("", "") if done else await self.card()
        return {
            "id": order["id"],
            "name": json.loads(order["greeting"])["name"],
            "status": order["status"],
            "price": order["price"],
            "card": card_text(card),
            "holder": holder,
            "link": self.link(order) if done else "",
            "sent": done and order["id"] in self._sent,
            "invitation": invitation(json.loads(order["greeting"])) if done else "",
            "left": await self.left(order["user_id"]) if done else None,
        }

    async def account(self, user_id):
        rows, free, (left, extras) = await asyncio.gather(self.db.run(
            "SELECT * FROM orders WHERE user_id = $1 AND (status <> 'done' OR expires IS NULL OR expires > $2) ORDER BY id DESC LIMIT 1", user_id, int(time.time())),
            self.is_free(user_id), self.bought(user_id))
        price, order = await self.price(), rows[0] if rows else None
        unlimited = free or left is None or price == 0
        free_link = unlimited or left > 0
        extras_price = 0 if free or extras else await self.extras_price()
        if order and order["status"] in ("unpaid", "rejected") and free_link and (extras_price == 0 or not extras_of(json.loads(order["greeting"]))):
            order = None  # a bill from before they stopped having to pay
        account = {
            "free": free_link,
            "left": None if unlimited else left,
            "links": LINKS,
            "price": price,
            "bouquet": extras_price,
            "order": await self.view(order) if order else None,
        }
        if user_id == self.admin:  # for whom all is free, so that they see what others pay
            account["customers"] = {"price": price, "bouquet": await self.extras_price()}
        return account

    async def order(self, order_id, user_id):
        rows = await self.db.run("SELECT * FROM orders WHERE id = $1 AND user_id = $2", order_id, user_id)
        return rows[0] if rows else None

    async def place(self, user_id, greeting):
        """Returns a finished order for those who need not pay, else one to pay for."""
        lock = self._placing.setdefault(user_id, asyncio.Lock())
        async with lock:
            return await self._place(user_id, greeting)

    async def _place(self, user_id, greeting):
        now, text = int(time.time()), json.dumps(greeting, ensure_ascii=False)
        free, (left, extras) = await asyncio.gather(self.is_free(user_id), self.bought(user_id))
        price, (card, _) = await self.price(), await self.card()
        if free or left is None or price == 0:
            price, links = 0, 0
        elif left:
            price, links = 0, -1
        else:
            links = LINKS - 1  # as this order is the first of them
        if extras_of(greeting) and not free and not extras:
            more = await self.extras_price()
            if more is None:
                raise Refused("no_bouquet")
            price = None if price is None else price + more
        if free or price == 0:
            order = (await self.db.run(
                "INSERT INTO orders (user_id, greeting, price, status, token, created, links) VALUES ($1, $2, 0, 'done', $3, $4, $5) RETURNING *",
                user_id, text, secrets.token_urlsafe(9), now, links))[0]
            await self.send_link(order)
            return order
        if price is None or not card:
            await self.tell(self.admin, "⚠️ Mijoz havola olmoqchi, lekin narx yoki karta kiritilmagan. /admin")
            raise Refused("not_ready")
        if await self.db.run("SELECT 1 AS yes FROM orders WHERE user_id = $1 AND status = 'review' LIMIT 1", user_id):
            raise Refused("in_review")  # or they might pay twice for what one payment covers
        # A greeting that was changed before it was paid for is still one order.
        before = await self.db.run(
            "SELECT id, price FROM orders WHERE user_id = $1 AND status IN ('unpaid', 'rejected') ORDER BY id DESC LIMIT 1", user_id)
        rows = before and await self.db.run(
            "UPDATE orders SET greeting = $1, price = $2, created = $3, links = $4 WHERE id = $5 AND status IN ('unpaid', 'rejected') RETURNING *",
            text, price, now, links, before[0]["id"])
        if rows and before[0]["price"] == price:
            return rows[0]
        order = rows[0] if rows else (await self.db.run(
            "INSERT INTO orders (user_id, greeting, price, status, created, links) VALUES ($1, $2, $3, 'unpaid', $4, $5) RETURNING *",
            user_id, text, price, now, links))[0]
        await self.send_bill(order)
        return order

    async def send_bill(self, order):
        """Also in the chat, as the app may be closed by the time one has paid."""
        g = json.loads(order["greeting"])
        card, holder = await self.card()
        t = texts(g["lang"])
        await self.tell(order["user_id"], t["pay"].format(
            name=escape(g["name"]), price=money(order["price"], g["lang"]), card=card_text(card), holder=escape(holder),
            links=t["pay_links"].format(n=LINKS) if (order["links"] or 0) > 0 else ""))

    async def send_link(self, order):
        g = json.loads(order["greeting"])
        t, link, left = texts(g["lang"]), self.link(order), await self.left(order["user_id"])
        number = "" if left is None else "\n\n" + (t["left"].format(n=left) if left else t["none_left"])
        sent = await self.tell(order["user_id"], t["done"].format(name=escape(g["name"]), link=link) + number, [[
            {"text": t["open_link"], "web_app": {"url": link}},  # tells who looks, so that the sender may at any time
            {"text": t["share"], "url": f"https://t.me/share/url?url={quote(link, safe='')}&text={quote(invitation(g), safe='')}"},
        ]])
        (self._sent.add if sent else self._sent.discard)(order["id"])
        return sent

    async def submit_receipt(self, user, order_id=None, photo=None, document=None, file=None):
        """Passes a receipt on to the admin. Without an id it is for the latest unpaid order."""
        if file and not file_kind(file):
            raise Refused("bad_file")
        waiting = len(await self.db.run("SELECT id FROM orders WHERE user_id = $1 AND status = 'review'", user["id"]))
        if waiting >= MAX_IN_REVIEW:
            raise Refused("in_review")
        rows = await self.db.run(
            "UPDATE orders SET status = 'review' WHERE id = (SELECT max(id) FROM orders WHERE user_id = $1 AND status IN ('unpaid', 'rejected')"
            + (" AND id = $2" if order_id else "") + ") AND status IN ('unpaid', 'rejected') RETURNING *",
            user["id"], *([order_id] if order_id else []))
        if not rows:
            raise Refused("in_review" if waiting else "no_order")
        order = rows[0]
        await self.db.run("INSERT INTO undelivered (order_id, since) VALUES ($1, $2) ON CONFLICT (order_id) DO UPDATE SET since = excluded.since", order["id"], int(time.time()))
        g = json.loads(order["greeting"])
        name = " ".join(filter(None, [user.get("first_name"), user.get("last_name")]))
        nick = f" @{user['username']}" if user.get("username") else ""
        caption = (f"🧾 <b>Chek</b> · buyurtma #{order['id']}\n💰 <b>{money(order['price'])}</b>\n👤 {escape(name)}{escape(nick)}\n"
                   f"🆔 <code>{user['id']}</code>\n💌 Kimga: {escape(g['name'])}{''.join(' · ' + WITH[extra] for extra in extras_of(g))}\n\n")
        checks = await self.checks_receipts()
        common = {"chat_id": self.admin, "caption": caption + (CHECKING if checks else "Pul tushgan bo‘lsa, tasdiqlang."),
                  "parse_mode": "HTML", "reply_markup": verdict_buttons(order["id"])}
        try:
            if file:
                message = await self._send_file(file, common)
            elif photo:
                message = await self.telegram.call("sendPhoto", photo=photo, **common)
            else:
                message = await self.telegram.call("sendDocument", document=document, **common)
        except TelegramError as e:
            await self._take_back(order["id"])
            print("receipt not delivered:", e, flush=True)
            raise Refused("send_failed") from None
        await self.db.run("DELETE FROM undelivered WHERE order_id = $1", order["id"])
        order["status"] = "review"
        if checks:
            there = photo or document or (message.get("photo") or [message.get("document") or {}])[-1].get("file_id", "")
            self._checks[order["id"]] = self.later(self._check(order, file or there, there, message["message_id"], caption))
        return order

    async def _take_back(self, order_id):
        """Lets a receipt be sent again that the admin has not got. None if that is not needed."""
        rows = await self.db.run("UPDATE orders SET status = 'unpaid' WHERE id = $1 AND status = 'review' RETURNING *", order_id)
        await self.db.run("DELETE FROM undelivered WHERE order_id = $1", order_id)
        return rows[0] if rows else None

    async def recover(self, before):
        """Takes up what was left undone when the server stopped, at some time before this one: reads the receipts that it
        had not read to the end, and asks again for those that were on their way to the admin."""
        for row in await self.db.run("SELECT order_id FROM undelivered WHERE since < $1", before):
            if order := await self._take_back(row["order_id"]):
                g = json.loads(order["greeting"])
                await self.tell(order["user_id"], texts(g["lang"])["send_again"].format(name=escape(g["name"])))
        for row in await self.db.run("SELECT * FROM unread WHERE since < $1 ORDER BY order_id", before):
            orders = await self.db.run("SELECT * FROM orders WHERE id = $1 AND status = 'review'", row["order_id"])
            if orders and row["order_id"] not in self._checks:
                self._checks[row["order_id"]] = self.later(self._check(orders[0], row["file"], row["file"], row["message_id"], row["caption"], again=True))
            elif not orders:
                await self.db.run("DELETE FROM unread WHERE order_id = $1", row["order_id"])

    async def waiting(self):
        """Orders whose receipts wait for a verdict, the oldest first."""
        return await self.db.run("SELECT * FROM orders WHERE status = 'review' ORDER BY id")

    async def _send_file(self, data, common):
        kind = file_kind(data)
        if kind != "pdf" and len(data) < 10_000_000:
            try:
                return await self.telegram.call("sendPhoto", ("photo", f"chek.{kind}", data, f"image/{kind}"), **common)
            except TelegramError:
                pass  # too long or too wide for a photo, say
        mime = "application/pdf" if kind == "pdf" else f"image/{kind}"
        return await self.telegram.call("sendDocument", ("document", f"chek.{kind}", data, mime), **common)

    async def read(self, receipt, price):
        """What a receipt says, None if it cannot be read; why it cannot be approved unseen, if so; what does not fit the
        payment; and its marks. It is given as bytes, or as Telegram's id of a file."""
        data = receipt if isinstance(receipt, bytes) else await self._fetch(receipt)
        card = await self.card()
        async with self._reading:
            text = await read_text(data) if file_kind(data) else None
            if (text is None or not read_well(text, price, *card)) and file_kind(data) and (more := await read_text(data, "thorough")):
                text = (text or "") + "\n" + more  # what the one misreads the other may get right
        if text is None:
            return None, ["chekni o‘qib bo‘lmadi"], [], []
        doubts, marks = doubts_and_marks(text, price, *card)
        against = (["to‘lov tugallanmagan yoki bekor qilingan"] if not_paid(text)
                   else [] if is_receipt(text, price, *card) else ["bu chekmi, aniq emas"])
        return text, against, doubts, marks or [mark_of(text)]

    async def _fetch(self, file_id):
        try:
            return await self.telegram.download(file_id)
        except TelegramError:  # once more, as the net may have been down for a moment
            await asyncio.sleep(PAUSE)
            return await self.telegram.download(file_id)

    async def is_other_picture(self, text, price):
        """Whether it was read well and has nothing to do with a payment."""
        return text is not None and not may_be_receipt(text, price, *await self.card())

    async def _check(self, order, receipt, there, message_id, caption, again=False):
        """Judges a receipt, or if the server stops before that, lets the next one do it, which finds it [there] at Telegram."""
        try:
            await self.db.run("INSERT INTO unread (order_id, since, file, message_id, caption) VALUES ($1, $2, $3, $4, $5) ON CONFLICT (order_id) DO UPDATE"
                              " SET since = excluded.since, file = excluded.file, message_id = excluded.message_id, caption = excluded.caption",
                              order["id"], int(time.time()), there, message_id, caption)
        except Exception as e:  # it can be judged all the same
            print("receipt not noted:", type(e).__name__, e, flush=True)
        await self._judge(order, receipt, message_id, caption, again)
        await self.db.run("DELETE FROM unread WHERE order_id = $1", order["id"])

    async def _judge(self, order, receipt, message_id, caption, again):
        """Approves a receipt in the admin's place, and says what does not fit the payment. Refuses what is no receipt.
        Leaves to the admin what cannot be told, was sent before, or comes from somebody whose money once failed to come.

        Reads it to the end even if the admin is faster, to know it again."""
        other = False
        try:
            text, against, doubts, marks = await self.read(receipt, order["price"])
            other = await self.is_other_picture(text, order["price"])
            if not other:
                against = against + await self._history(order, marks, again)
        except Exception as e:  # whatever it is, the admin has the receipt
            print("receipt not checked:", type(e).__name__, e, flush=True)
            against, doubts = ["chekni o‘qib bo‘lmadi"], []
        if self._checks.get(order["id"]) is not asyncio.current_task():
            return  # the admin was faster
        if other:
            self._wrong[order["user_id"]] = self._wrong.get(order["user_id"], 0) + 1
            if self._wrong[order["user_id"]] > MAX_WRONG:  # or it may go on for ever, and somebody who did pay may need help
                other, against = False, ["ketma-ket chekka o‘xshamagan rasmlar keldi"]
        if other:
            done = await self.decide(order["id"], False, "not_receipt")
            if not done:
                return
            note = "🤖 Bot o‘zi rad etdi: bu chekka o‘xshamaydi." + ("" if done["reached"] else " " + UNREACHED) + "\nPul baribir tushgan bo‘lsa, tugmani bosing."
            buttons = {"inline_keyboard": [[{"text": "✅ Pul tushgan", "callback_data": f"paid:{order['id']}"}]]}
        elif against:
            del self._checks[order["id"]]
            note, buttons = "🤖 Bot o‘zi tasdiqlamadi: " + escape("; ".join(against)) + ".\nPul tushgan bo‘lsa, tasdiqlang.", verdict_buttons(order["id"])
        else:
            done = await self.decide(order["id"], True)
            if not done:
                return
            note = ("✅ <b>Bot o‘zi tasdiqladi</b>: " + ("bu chek.\n⚠️ Lekin: " + escape("; ".join(doubts)) + "." if doubts else "summa, karta va sana mos.") + "\n" + ("Havola mijozga yuborildi." if done["reached"] else UNREACHED)
                    + " Sizdan hech narsa kerak emas.\nFaqat pul kartangizga tushmagan bo‘lsa, pastdagi tugma havolani o‘chiradi.")
            buttons = {"inline_keyboard": [[{"text": "🗑 Pul tushmadi, havolani o‘chirish", "callback_data": f"undo:{order['id']}"}]]}
        try:
            await self.telegram.call("editMessageCaption", chat_id=self.admin, message_id=message_id, parse_mode="HTML",
                                     caption=caption + note, reply_markup=buttons)
        except TelegramError as e:
            print("caption not changed:", e, flush=True)

    async def _history(self, order, marks, again=False):
        """What speaks against a receipt from before. Remembers it, so that it is never approved unseen a second time.

        If it is read [again] because the server had stopped, it may be remembered already."""
        doubts, before = [], None
        if await self.db.run("SELECT 1 AS yes FROM distrusted WHERE user_id = $1", order["user_id"]):
            doubts.append("bu mijoz chiqarilgan yoki oldin puli tushmagan")
        for mark in marks:
            if not await self.db.run("INSERT INTO receipts (mark, order_id) VALUES ($1, $2) ON CONFLICT (mark) DO NOTHING RETURNING mark", mark, order["id"]):
                [known] = await self.db.run("SELECT order_id FROM receipts WHERE mark = $1", mark)
                if not (again and known["order_id"] == order["id"]):
                    before = known
        if before:
            doubts.append(f"shu chek oldin ham yuborilgan (buyurtma #{before['order_id']})")
        return doubts

    async def _doubt(self, user_id, doubted):
        """Whether receipts of this customer are for the admin alone to judge."""
        await self.db.run("INSERT INTO distrusted (user_id) VALUES ($1) ON CONFLICT (user_id) DO NOTHING" if doubted
                          else "DELETE FROM distrusted WHERE user_id = $1", user_id)

    def later(self, work):
        """Does something without anybody waiting for it."""
        task = asyncio.create_task(work)
        self._tasks.add(task)  # or it might vanish halfway
        task.add_done_callback(self._tasks.discard)
        return task

    async def stop(self):
        for task in self._tasks:
            task.cancel()
        await asyncio.gather(*self._tasks, return_exceptions=True)

    async def accept(self, order_id):
        """Approves an order whose picture was refused, as the money came all the same. None if it is done already."""
        await self.db.run("UPDATE orders SET status = 'review' WHERE id = $1 AND status = 'rejected'", order_id)
        return await self.decide(order_id, True)

    async def decide(self, order_id, paid, why="rejected"):
        """The verdict on a receipt, and what to tell the customer if it is refused. None if it had been given before."""
        self._checks.pop(order_id, None)
        rows = await self.db.run(
            "UPDATE orders SET status = $1, token = $2 WHERE id = $3 AND status = 'review' RETURNING *",
            *(("done", secrets.token_urlsafe(9)) if paid else ("rejected", None)), order_id)
        if not rows:
            return None
        order = rows[0]
        if paid:
            reached = await self.send_link(order)
        else:
            g = json.loads(order["greeting"])
            reached = await self.tell(order["user_id"], texts(g["lang"])[why].format(name=escape(g["name"])))
        if paid:
            self._wrong.pop(order["user_id"], None)
            await self._doubt(order["user_id"], False)
        return {**order, "reached": reached}

    async def revoke(self, order_id):
        """Takes back a link whose money never came. None if there is none to take back."""
        rows = await self.db.run("UPDATE orders SET status = 'rejected', token = NULL WHERE id = $1 AND status = 'done' AND price > 0 RETURNING *", order_id)
        if not rows:
            return None
        await self.db.run("DELETE FROM ended WHERE order_id = $1", order_id)  # as it may yet be paid for
        await self._doubt(rows[0]["user_id"], True)
        g = json.loads(rows[0]["greeting"])
        return {**rows[0], "reached": await self.tell(rows[0]["user_id"], texts(g["lang"])["revoked"].format(name=escape(g["name"])))}

    # For whoever opens a link

    async def find(self, token, viewer=None):
        """(greeting, still valid), or None. The link's day begins, unless it is the sender who looks."""
        rows = await self.db.run("SELECT user_id, greeting, expires FROM orders WHERE token = $1", token)
        if not rows:
            return None
        order, now = rows[0], int(time.time())
        if order["expires"] is None and order["user_id"] != viewer:
            await self.db.run("UPDATE orders SET expires = $1 WHERE token = $2 AND expires IS NULL", now + LINK_LIFE, token)
        return json.loads(order["greeting"]), order["expires"] is None or order["expires"] > now

    async def said_yes(self, token):
        """The answer to the question, or for a birthday, thanks."""
        rows = await self.db.run(
            "UPDATE orders SET answers = answers + 1 WHERE token = $1 AND expires > $2 AND answers < $3 RETURNING *",
            token, int(time.time()), MAX_ANSWERS)
        g = rows and json.loads(rows[0]["greeting"])
        if g and (g.get("kind") == "birthday" or g["question"]):
            text = texts(g["lang"])["thanks" if g.get("kind") == "birthday" else "yes"]
            await self.tell(rows[0]["user_id"], text.format(name=escape(g["name"]), question=escape(g["question"])))

    async def tell(self, chat, text, buttons=None):
        """Sends a message. False if it cannot be delivered, say to someone who blocked the bot."""
        try:
            await self.telegram.call("sendMessage", chat_id=chat, text=text, parse_mode="HTML", link_preview_options={"is_disabled": True},
                                     reply_markup={"inline_keyboard": buttons} if buttons else None)
            return True
        except TelegramError as e:
            print("message not delivered:", e, flush=True)
            return False


WITH = {"bouquet": "💐 guldasta bilan", "roses": "🌹 katta guldasta bilan", "portrait": "🖼 portret bilan", "space": "🪐 Koinot hikoyasi bilan", "paris": "🗼 Parij hikoyasi bilan", "seasons": "🍂 To‘rt fasl hikoyasi bilan",
        "sands": "⏳ Oltin qumlar hikoyasi bilan", "knight": "⚔️ Ritsar va ayriliq hikoyasi bilan", "yours": "💞 Seniki bo‘lay hikoyasi bilan", "thread": "🧵 Qizil ip hikoyasi bilan"}


def verdict_buttons(order_id):
    return {"inline_keyboard": [[{"text": "✅ Ha", "callback_data": f"ok:{order_id}"}, {"text": "❌ Yo‘q", "callback_data": f"no:{order_id}"}]]}


def extras_of(greeting):
    """Which of the EXTRAS it has, and its story if that is one of them."""
    return [extra for extra in EXTRAS if greeting.get(extra)] + [greeting["kind"]] * (greeting.get("kind") in PRO_STORIES)


def pro_in(greeting, created):
    """Whether one who paid for it has paid for Pro."""
    return any(extra != "space" or created >= SPACE_IN_PRO for extra in extras_of(greeting))


def invitation(greeting):
    """What a link is sent with."""
    t = texts(greeting["lang"])
    if greeting.get("kind") != "birthday":
        return t["share_text"]
    return t["gift_formal" if greeting["whom"] in t["formal"] else "gift"]


def file_kind(data):
    """Tells by its first bytes what a file is; None for anything unwanted."""
    if data[:3] == b"\xff\xd8\xff":
        return "jpeg"
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        return "png"
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "webp"
    if data[4:8] == b"ftyp" and re.match(rb"hei|hev|mif|msf|avi", data[8:12]):
        return "heic"
    return "pdf" if data[:5] == b"%PDF-" else None
