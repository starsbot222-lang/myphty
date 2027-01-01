"""Orders: who has to pay, who has paid, and the links they get."""
import asyncio
import json
import re
import secrets
import time
from datetime import date
from html import escape
from urllib.parse import quote

from telegram import TelegramError
from texts import card_text, money, texts

LINK_LIFE = 24 * 3600  # seconds, counted from when the recipient first opens the link; it waits for that as long as need be
REMEMBER = 60  # seconds for which settings are not asked of the database again
MAX_ANSWERS = 5  # so that nobody can flood a sender through an open link
MAX_IN_REVIEW = 3  # nor the admin with receipts
BOUQUET = re.compile("([a-j][a-h]){1}|([a-j][a-h]){3}|([a-j][a-h]){5}|([a-j][a-h]){7}")  # kind and colour of each flower


class Refused(Exception):
    """The request makes no sense right now; the message says why, as a code."""


def clean_greeting(data):
    """Checks what the app sent. The app itself cuts texts to their exact length."""
    limits = {"name": 100, "letter": 3000, "question": 500, "theme": 20, "lang": 2, "since": 10, "kind": 10, "whom": 10, "bouquet": 14}
    if not isinstance(data, dict):
        raise Refused("bad_greeting")
    g = {k: data.get(k) or "" for k in limits}
    if any(not isinstance(v, str) or len(v) > limits[k] for k, v in g.items()) or not g["name"].strip():
        raise Refused("bad_greeting")
    if g["bouquet"] and not BOUQUET.fullmatch(g["bouquet"]):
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

    async def price(self):
        value = await self.setting("price")
        return int(value) if value else None

    async def bouquet_price(self):
        """What a bouquet adds to the price of a link. None: customers are not offered any."""
        value = await self.setting("bouquet")
        return int(value) if value else None

    async def card(self):
        """Number and holder, or two empty strings."""
        number, _, holder = (await self.setting("card")).partition(" ")
        return number, holder

    # Who gets links for free

    async def is_free(self, user_id):
        """Whether they pay for nothing at all."""
        if user_id == self.admin:
            return True
        return bool(await self.db.run("SELECT 1 AS yes FROM free_users WHERE user_id = $1", user_id))

    async def has_paid(self, user_id):
        """Whether they have bought a link. One does so once: later links are free, and only bouquets still cost something."""
        return bool(await self.db.run("SELECT 1 AS yes FROM orders WHERE user_id = $1 AND status = 'done' AND price > 0 LIMIT 1", user_id))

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
            "invitation": invitation(json.loads(order["greeting"])) if done else "",
        }

    async def account(self, user_id):
        rows, free, paid = await asyncio.gather(self.db.run(
            "SELECT * FROM orders WHERE user_id = $1 AND (status <> 'done' OR expires IS NULL OR expires > $2) ORDER BY id DESC LIMIT 1", user_id, int(time.time())),
            self.is_free(user_id), self.has_paid(user_id))
        price, order = await self.price(), rows[0] if rows else None
        free_link = free or paid or price == 0
        if order and order["status"] in ("unpaid", "rejected") and (free or free_link and not json.loads(order["greeting"]).get("bouquet")):
            order = None  # a bill from before they stopped having to pay
        return {
            "free": free_link,
            "price": price,
            "bouquet": 0 if free else await self.bouquet_price(),
            "order": await self.view(order) if order else None,
        }

    async def order(self, order_id, user_id):
        rows = await self.db.run("SELECT * FROM orders WHERE id = $1 AND user_id = $2", order_id, user_id)
        return rows[0] if rows else None

    async def place(self, user_id, greeting):
        """Returns a finished order for those who need not pay, else one to pay for."""
        now, text = int(time.time()), json.dumps(greeting, ensure_ascii=False)
        free, paid = await asyncio.gather(self.is_free(user_id), self.has_paid(user_id))
        price, (card, _) = 0 if paid else await self.price(), await self.card()
        first = bool(price)  # the one time that the link itself is paid for
        if greeting["bouquet"] and not free:
            extra = await self.bouquet_price()
            if extra is None:
                raise Refused("no_bouquet")
            price = None if price is None else price + extra
        if free or price == 0:
            order = (await self.db.run(
                "INSERT INTO orders (user_id, greeting, price, status, token, created) VALUES ($1, $2, 0, 'done', $3, $4) RETURNING *",
                user_id, text, secrets.token_urlsafe(9), now))[0]
            await self.send_link(order)
            return order
        if price is None or not card:
            await self.tell(self.admin, "⚠️ Mijoz havola olmoqchi, lekin narx yoki karta kiritilmagan. /admin")
            raise Refused("not_ready")
        if first and await self.db.run("SELECT 1 AS yes FROM orders WHERE user_id = $1 AND status = 'review' LIMIT 1", user_id):
            raise Refused("in_review")  # or they might pay twice for what one payment covers
        # A greeting that was changed before it was paid for is still one order.
        before = await self.db.run(
            "SELECT id, price FROM orders WHERE user_id = $1 AND status IN ('unpaid', 'rejected') ORDER BY id DESC LIMIT 1", user_id)
        rows = before and await self.db.run(
            "UPDATE orders SET greeting = $1, price = $2, created = $3 WHERE id = $4 AND status IN ('unpaid', 'rejected') RETURNING *",
            text, price, now, before[0]["id"])
        if rows and before[0]["price"] == price:
            return rows[0]
        order = rows[0] if rows else (await self.db.run(
            "INSERT INTO orders (user_id, greeting, price, status, created) VALUES ($1, $2, $3, 'unpaid', $4) RETURNING *",
            user_id, text, price, now))[0]
        await self.send_bill(order)
        return order

    async def send_bill(self, order):
        """Also in the chat, as the app may be closed by the time one has paid."""
        g = json.loads(order["greeting"])
        card, holder = await self.card()
        await self.tell(order["user_id"], texts(g["lang"])["pay"].format(
            name=escape(g["name"]), price=money(order["price"], g["lang"]), card=card_text(card), holder=escape(holder)))

    async def send_link(self, order):
        g = json.loads(order["greeting"])
        t, link = texts(g["lang"]), self.link(order)
        return await self.tell(order["user_id"], t["done"].format(name=escape(g["name"]), link=link), [[
            {"text": t["open_link"], "web_app": {"url": link}},  # tells who looks, so that the sender may at any time
            {"text": t["share"], "url": f"https://t.me/share/url?url={quote(link, safe='')}&text={quote(invitation(g), safe='')}"},
        ]])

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
        g = json.loads(order["greeting"])
        name = " ".join(filter(None, [user.get("first_name"), user.get("last_name")]))
        nick = f" @{user['username']}" if user.get("username") else ""
        caption = (f"🧾 <b>Chek</b> · buyurtma #{order['id']}\n💰 <b>{money(order['price'])}</b>\n👤 {escape(name)}{escape(nick)}\n"
                   f"🆔 <code>{user['id']}</code>\n💌 Kimga: {escape(g['name'])}{' · 💐 guldasta bilan' if g.get('bouquet') else ''}\n\nPul tushgan bo‘lsa, tasdiqlang.")
        buttons = {"inline_keyboard": [[
            {"text": "✅ Ha", "callback_data": f"ok:{order['id']}"},
            {"text": "❌ Yo‘q", "callback_data": f"no:{order['id']}"},
        ]]}
        common = {"chat_id": self.admin, "caption": caption, "parse_mode": "HTML", "reply_markup": buttons}
        try:
            if file:
                await self._send_file(file, common)
            elif photo:
                await self.telegram.call("sendPhoto", photo=photo, **common)
            else:
                await self.telegram.call("sendDocument", document=document, **common)
        except TelegramError as e:
            await self.db.run("UPDATE orders SET status = 'unpaid' WHERE id = $1 AND status = 'review'", order["id"])
            print("receipt not delivered:", e, flush=True)
            raise Refused("send_failed") from None
        order["status"] = "review"
        return order

    async def _send_file(self, data, common):
        kind = file_kind(data)
        if kind != "pdf" and len(data) < 10_000_000:
            try:
                return await self.telegram.call("sendPhoto", ("photo", f"chek.{kind}", data, f"image/{kind}"), **common)
            except TelegramError:
                pass  # too long or too wide for a photo, say
        mime = "application/pdf" if kind == "pdf" else f"image/{kind}"
        await self.telegram.call("sendDocument", ("document", f"chek.{kind}", data, mime), **common)

    async def decide(self, order_id, paid):
        """The admin's verdict. None if it had been given before."""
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
            reached = await self.tell(order["user_id"], texts(g["lang"])["rejected"].format(name=escape(g["name"])))
        return {**order, "reached": reached}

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
