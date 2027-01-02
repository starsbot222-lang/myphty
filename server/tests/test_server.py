"""Runs the real server against a stand-in for Telegram.

    pip install -r requirements.txt pytest pytest-asyncio pgserver
    pytest server/tests

Without pgserver only SQLite is tested, not Postgres.
"""
import asyncio
import hashlib
import hmac
import json
import sys
import time
from datetime import datetime
from pathlib import Path
from urllib.parse import unquote, urlencode

import pytest
import pytest_asyncio
from aiohttp import web
from aiohttp.test_utils import TestClient, TestServer

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import main  # noqa: E402
import news  # noqa: E402
import ocr  # noqa: E402
import receipt  # noqa: E402
from db import clean_url, connect  # noqa: E402
from shop import SPACE_IN_PRO  # noqa: E402
from telegram import TelegramError, check_init_data  # noqa: E402
from texts import NEWS, texts  # noqa: E402
from test_receipt import GOOD, drawn, packed  # noqa: E402

try:
    import pgserver
except ImportError:
    pgserver = None

TOKEN, ADMIN, URL = "123:abc", 1, "https://morphy.example"
PNG = b"\x89PNG\r\n\x1a\n" + b"0" * 50
GREETING = {"name": "Madina <3", "letter": "Salom", "question": "Meni sevasanmi?", "theme": "tun", "lang": "uz", "since": "2025-01-01",
            "kind": "", "whom": "", "bouquet": "", "roses": "", "portrait": ""}


def init_data(user_id, token=TOKEN, age=0, **more):
    fields = {"auth_date": str(int(time.time()) - age), "query_id": "q", "signature": "s", "user": json.dumps({"id": user_id, "first_name": "Ali", **more})}
    text = "\n".join(f"{k}={v}" for k, v in sorted(fields.items()))
    secret = hmac.new(b"WebAppData", token.encode(), hashlib.sha256).digest()
    return urlencode({**fields, "hash": hmac.new(secret, text.encode(), hashlib.sha256).hexdigest()})


class World:
    """The server, a stand-in for Telegram, and people using them."""

    def __init__(self):
        self.calls, self.failing = [], set()
        self.written = {}  # bytes of a receipt: the text on it
        self.files = {}  # Telegram's id of a file: its bytes

    async def telegram(self, request):
        method = request.match_info["method"]
        if request.content_type == "application/json":
            params = await request.json()
        else:
            params = {}
            async for part in await request.multipart():
                raw = await part.read()
                params[part.name] = raw if part.filename else raw.decode()
            params["chat_id"], params["reply_markup"] = int(params["chat_id"]), json.loads(params["reply_markup"])
        self.calls.append((method, params))
        if method in self.failing or (method, params.get("chat_id")) in self.failing:
            return web.json_response({"ok": False, "description": "Forbidden"}, status=403)
        message = {"message_id": 100 + len(self.calls)}
        return web.json_response({"ok": True, "result": {
            "getMe": {"username": "morphy_bot"}, "getChat": {"first_name": "Vali"}, "sendPhoto": message, "sendDocument": message,
            "getFile": {"file_path": f"photos/{params.get('file_id')}.jpg"}}.get(method, True)})

    async def telegram_file(self, request):
        data = self.files.get(request.match_info["name"])
        return web.Response(body=data) if data else web.Response(status=404)

    async def read_text(self, data, way="quick"):
        return self.written.get(data)  # None is for what cannot be read

    async def settle(self):
        """Until all receipts have been looked at."""
        while tasks := list(self.client.app[main.SHOP]._tasks):
            await asyncio.gather(*tasks)

    def sent(self, chat, method="sendMessage"):
        return [p for m, p in self.calls if m == method and p["chat_id"] == chat]

    async def api(self, method, path, user=None, status=200, **kwargs):
        headers = {"Authorization": "tma " + (user if isinstance(user, str) else init_data(user))} if user else {}
        async with self.client.request(method, "/api/" + path, headers=headers, **kwargs) as r:
            body = await r.json()
            assert r.status == status, body
            return body

    async def update(self, status=200, secret=None, **update):
        headers = {"X-Telegram-Bot-Api-Secret-Token": secret or main.webhook_secret(TOKEN)}
        async with self.client.post("/telegram", json={"update_id": 1, **update}, headers=headers) as r:
            assert r.status == status

    async def write(self, user, text=None, **message):
        await self.update(message={"message_id": 5, "chat": {"id": user, "type": "private"}, "from": {"id": user, "first_name": "Ali"},
                                   **({"text": text} if text else {}), **message})

    async def press(self, user, data, caption="Chek\n\nPul tushgan bo‘lsa"):
        await self.update(callback_query={"id": "c", "from": {"id": user}, "data": data,
                                          "message": {"message_id": 9, "chat": {"id": user}, "caption": caption}})

    async def open_shop(self, price="15 000 so‘m"):
        for button, answer in ("ask:price", price), ("ask:card", "8600 1234 5678 9012  Aliyev  Vali"):
            await self.press(ADMIN, button)
            await self.write(ADMIN, answer)


@pytest.fixture(scope="session")
def postgres(tmp_path_factory):
    if not pgserver:
        pytest.skip("pgserver is not installed")
    server = pgserver.get_server(tmp_path_factory.mktemp("pg"))
    yield server.get_uri()
    server.cleanup()


@pytest_asyncio.fixture(params=["sqlite", "postgres"])
async def world(request, tmp_path, monkeypatch):
    w, url = World(), ""
    monkeypatch.setattr("shop.read_text", w.read_text)  # test_receipt.py is for the real one
    monkeypatch.setattr("shop.PAUSE", 0)
    if request.param == "postgres":
        url = request.getfixturevalue("postgres")
        import asyncpg
        c = await asyncpg.connect(url)
        await c.execute("DROP TABLE IF EXISTS settings, free_users, orders, receipts, distrusted, ended, undelivered, unread, people")
        await c.close()
        url += ("&" if "?" in url else "?") + "channel_binding=prefer"  # as in the strings Neon hands out
    fake = web.Application(client_max_size=30_000_000)
    fake.router.add_post("/bot" + TOKEN + "/{method}", w.telegram)
    fake.router.add_get("/file/bot" + TOKEN + "/photos/{name}.jpg", w.telegram_file)
    async with TestServer(fake) as telegram:
        app = await main.create_app(TOKEN, ADMIN, URL + "/", url, str(telegram.make_url("")).rstrip("/"), str(tmp_path / "db"))
        async with TestClient(TestServer(app)) as w.client:
            await app[main.READY]
            yield w


async def test_introduces_itself_to_telegram(world):
    calls = dict(world.calls)
    assert calls["setWebhook"]["url"] == URL + "/telegram"
    assert calls["setChatMenuButton"]["menu_button"]["web_app"]["url"] == URL + "/"
    await world.write(7, "/start")
    assert world.sent(7)[0]["reply_markup"]["inline_keyboard"][0][0]["web_app"]["url"] == URL + "/"
    assert not world.sent(ADMIN)
    await world.write(7, "/id")
    assert "<code>7</code>" in world.sent(7)[1]["text"]


async def test_paid_link_from_app_to_answer(world):
    await world.open_shop()
    me = await world.api("GET", "me", 7)
    assert me == {"free": False, "left": 0, "links": 5, "price": 15000, "bouquet": None, "order": None}
    order = await world.api("POST", "orders", 7, json=GREETING)
    assert (order["status"], order["price"], order["card"], order["holder"], order["link"]) == (
        "unpaid", 15000, "8600 1234 5678 9012", "Aliyev Vali", "")
    assert "15 000 so‘m" in world.sent(7)[0]["text"] and "Madina &lt;3" in world.sent(7)[0]["text"]

    # Changing the greeting before paying does not make a second order, or a second bill.
    again = await world.api("POST", "orders", 7, json={**GREETING, "letter": "Yangi"})
    assert again["id"] == order["id"] and len(world.sent(7)) == 1

    path = f"orders/{order['id']}"
    review = await world.api("POST", path + "/receipt", 7, data=PNG)
    assert review["status"] == "review" and review["link"] == ""
    [check] = world.sent(ADMIN, "sendPhoto")
    assert check["photo"] == PNG and "15 000" in check["caption"] and "<code>7</code>" in check["caption"]
    yes, no = check["reply_markup"]["inline_keyboard"][0]
    assert (yes["callback_data"], no["callback_data"]) == (f"ok:{order['id']}", f"no:{order['id']}")

    # Only the admin can approve, and only once.
    await world.press(7, yes["callback_data"])
    assert (await world.api("GET", path, 7))["status"] == "review"
    await world.press(ADMIN, yes["callback_data"])
    done = await world.api("GET", path, 7)
    assert done["status"] == "done" and done["link"].startswith(URL + "/?g=")
    assert done["link"] in world.sent(7)[-1]["text"] and done["sent"] and not review["sent"]
    assert world.sent(ADMIN, "editMessageCaption")[-1]["caption"] == "Chek\n\n✅ Tasdiqlandi"
    before = len(world.sent(7))
    await world.press(ADMIN, no["callback_data"])
    assert (await world.api("GET", path, 7))["link"] == done["link"] and len(world.sent(7)) == before
    assert (await world.api("GET", "me", 7))["order"]["link"] == done["link"]

    # The recipient has no Telegram data at all.
    token = done["link"].split("=")[1]
    assert await world.api("GET", "greetings/" + token) == {**GREETING, "letter": "Yangi"}
    for _ in range(8):
        await world.api("POST", f"greetings/{token}/yes")
    answers = [m["text"] for m in world.sent(7)[before:]]
    assert len(answers) == 5 and "Meni sevasanmi?" in answers[0] and "Madina &lt;3" in answers[0]


async def test_settings_are_remembered_but_not_for_long(world, monkeypatch):
    await world.open_shop()
    shop, asked = world.client.app[main.SHOP], []
    run = shop.db.run
    monkeypatch.setattr(shop.db, "run", lambda sql, *args: (asked.append(sql), run(sql, *args))[1])
    assert (await world.api("GET", "me", 7))["price"] == 15000
    assert not [q for q in asked if "settings" in q]
    # The admin's change counts at once.
    await world.press(ADMIN, "ask:price")
    await world.write(ADMIN, "20000")
    assert (await world.api("GET", "me", 7))["price"] == 20000
    # A change made elsewhere, as by the server that takes over, counts a little later.
    await run("UPDATE settings SET value = '30000' WHERE key = 'price'")
    assert (await world.api("GET", "me", 7))["price"] == 20000
    monkeypatch.setattr("shop.REMEMBER", -1)
    assert (await world.api("GET", "me", 7))["price"] == 30000


async def test_birthday_and_the_thanks(world):
    await world.open_shop()
    party = {**GREETING, "question": "", "kind": "birthday", "whom": "ona"}
    order = await world.api("POST", "orders", ADMIN, json=party)
    assert order["invitation"] == "Sizga sovg‘am bor 🎁"
    sent = world.sent(ADMIN)[-1]
    assert "Sizga" in unquote(sent["reply_markup"]["inline_keyboard"][0][1]["url"])
    token = order["link"].split("=")[1]
    assert await world.api("GET", "greetings/" + token) == party
    before = len(world.sent(ADMIN))
    for _ in range(8):
        await world.api("POST", f"greetings/{token}/yes")
    told = [m["text"] for m in world.sent(ADMIN)[before:]]
    assert len(told) == 5 and "Madina &lt;3" in told[0] and "rahmat" in told[0]

    # Friends are not spoken to as elders are, and love is neither.
    friend = await world.api("POST", "orders", ADMIN, json={**party, "whom": "dost", "lang": "ru"})
    assert friend["invitation"] == "У меня для тебя подарок 🎁"
    love = await world.api("POST", "orders", ADMIN, json=GREETING)
    assert "aytmoqchiman" in love["invitation"]

    # Orders from before there were birthdays have no kind at all.
    old = {k: v for k, v in GREETING.items() if k not in ("kind", "whom")}
    await world.client.app[main.SHOP].db.run("UPDATE orders SET greeting = $1 WHERE id = $2", json.dumps(old), love["id"])
    assert "aytmoqchiman" in (await world.api("GET", f"orders/{love['id']}", ADMIN))["invitation"]


async def test_the_story_in_space(world):
    await world.open_shop()
    space = {**GREETING, "kind": "space"}
    order = await world.api("POST", "orders", ADMIN, json=space)
    assert "aytmoqchiman" in order["invitation"]
    token = order["link"].split("=")[1]
    assert await world.api("GET", "greetings/" + token) == space
    before = len(world.sent(ADMIN))
    await world.api("POST", f"greetings/{token}/yes")
    told = world.sent(ADMIN)[before:]
    assert len(told) == 1 and "rahmat" not in told[0]["text"]


async def test_receipt_in_the_chat_and_rejection(world):
    await world.open_shop()
    photo = {"photo": [{"file_id": "small"}, {"file_id": "large"}]}
    await world.write(7, **photo)
    assert "Avval ilovada" in world.sent(7)[-1]["text"]
    order = await world.api("POST", "orders", 7, json={**GREETING, "lang": "ru"})
    await world.write(7, **photo)
    assert world.sent(ADMIN, "sendPhoto")[0]["photo"] == "large"
    await world.write(7, **photo)
    assert len(world.sent(ADMIN, "sendPhoto")) == 1 and "tekshirilmoqda" in world.sent(7)[-1]["text"]
    await world.press(ADMIN, f"no:{order['id']}")
    assert "не подтверждён" in world.sent(7)[-1]["text"]
    assert (await world.api("GET", f"orders/{order['id']}", 7))["status"] == "rejected"
    await world.write(7, document={"file_id": "pdf"})
    assert world.sent(ADMIN, "sendDocument")[0]["document"] == "pdf"
    await world.press(ADMIN, f"ok:{order['id']}")
    assert "?g=" in world.sent(7)[-1]["text"]


async def test_free_for_life(world):
    await world.open_shop()
    await world.press(ADMIN, "ask:free")
    await world.write(ADMIN, "vali")
    assert "faqat raqam" in world.sent(ADMIN)[-1]["text"]
    await world.write(ADMIN, "777777")
    assert "bepul" in world.sent(777777)[0]["text"]
    for user in 777777, ADMIN:
        assert (await world.api("GET", "me", user))["free"]
        first, second = [await world.api("POST", "orders", user, json=GREETING) for _ in range(2)]
        assert first["status"] == second["status"] == "done" and first["link"] != second["link"]
    await world.press(ADMIN, "list")
    [[button]] = world.sent(ADMIN)[-1]["reply_markup"]["inline_keyboard"]
    assert button["text"] == "❌ 777777 Vali"
    await world.press(ADMIN, button["callback_data"])
    assert (await world.api("POST", "orders", 777777, json=GREETING))["status"] == "unpaid"


async def test_says_whether_the_link_reached_the_chat(world):
    await world.open_shop()
    assert (await world.api("POST", "orders", ADMIN, json=GREETING))["sent"]
    world.failing.add(("sendMessage", ADMIN))
    order = await world.api("POST", "orders", ADMIN, json=GREETING)
    assert order["status"] == "done" and order["link"] and not order["sent"]
    assert not (await world.api("GET", f"orders/{order['id']}", ADMIN))["sent"]


async def buy(world, user, greeting=GREETING, verdict="ok"):
    order = await world.api("POST", "orders", user, json=greeting)
    await world.api("POST", f"orders/{order['id']}/receipt", user, data=PNG)
    await world.press(ADMIN, f"{verdict}:{order['id']}")
    return await world.api("GET", f"orders/{order['id']}", user)


async def test_a_payment_is_good_for_five_links(world):
    await world.open_shop("5000")
    # A receipt that was turned down buys nothing.
    assert (await buy(world, 7, verdict="no"))["status"] == "rejected"
    assert not (await world.api("GET", "me", 7))["free"]
    first = await world.api("POST", "orders", 7, json=GREETING)
    assert (first["status"], first["price"], first["link"]) == ("rejected", 5000, "")
    # Nor does one that is still being looked at, but nobody is asked to pay again meanwhile.
    await world.api("POST", f"orders/{first['id']}/receipt", 7, data=PNG)
    told = len(world.sent(7))
    assert await world.api("POST", "orders", 7, json=GREETING, status=409) == {"error": "in_review"}
    assert len(world.sent(7)) == told and not (await world.api("GET", "me", 7))["free"]
    await world.press(ADMIN, f"ok:{first['id']}")
    first = await world.api("GET", f"orders/{first['id']}", 7)

    assert first["left"] == 4 and "Yana <b>4 ta</b>" in world.sent(7)[-1]["text"]

    # Four more are free, whatever the greeting, also when the price changes.
    links = {first["link"]}
    for name in "Bobur", "Lola", "Aziz":
        order = await world.api("POST", "orders", 7, json={**GREETING, "name": name})
        assert (order["status"], order["price"]) == ("done", 0) and order["link"] in world.sent(7)[-1]["text"]
        links.add(order["link"])
    assert len(links) == 4 and len(world.sent(ADMIN, "sendPhoto")) == 2
    await world.client.app[main.SHOP].db.run("UPDATE orders SET expires = 1")
    await world.press(ADMIN, "ask:price")
    await world.write(ADMIN, "9000")
    me = await world.api("GET", "me", 7)
    assert me["free"] and me["left"] == 1 and me["order"] is None
    await world.press(ADMIN, "buyer:7")
    assert "mumkin: <b>1 ta</b>" in world.sent(ADMIN)[-1]["text"]
    # The last one cannot be had twice, however fast one presses.
    last = await asyncio.gather(*(world.api("POST", "orders", 7, json=GREETING) for _ in range(3)))
    assert sorted(o["status"] for o in last) == ["done", "unpaid", "unpaid"]
    assert [o["left"] for o in last if o["status"] == "done"] == [0]
    assert any("tugadi" in m["text"] for m in world.sent(7)) and "jami 5 ta havola" in world.sent(7)[-1]["text"]
    me = await world.api("GET", "me", 7)
    assert (me["free"], me["left"], me["order"]["price"]) == (False, 0, 9000)
    assert (await buy(world, 7))["left"] == 4

    # That is so for this person alone, and free links given by the admin are no purchase.
    assert (await world.api("POST", "orders", 8, json=GREETING))["price"] == 9000
    await world.press(ADMIN, "ask:free")
    await world.write(ADMIN, "777777")
    assert (await world.api("POST", "orders", 777777, json=GREETING))["status"] == "done"
    await world.press(ADMIN, "drop:777777")
    assert (await world.api("POST", "orders", 777777, json=GREETING))["status"] == "unpaid"


async def test_who_paid_before_there_was_a_limit_has_none(world, tmp_path):
    await world.open_shop("5000")
    await buy(world, 7)
    db = world.client.app[main.SHOP].db
    await db.run("UPDATE orders SET links = NULL")
    for _ in range(7):
        order = await world.api("POST", "orders", 7, json=GREETING)
        assert order["status"] == "done" and order["left"] is None and "🔗" not in world.sent(7)[-1]["text"]
    me = await world.api("GET", "me", 7)
    assert me["free"] and me["left"] is None
    await world.press(ADMIN, "buyer:7")
    assert "cheksiz" in world.sent(ADMIN)[-1]["text"]
    # Until they are expelled: then it is five for them too, and none of the old ones count.
    await world.press(ADMIN, "out:7")
    assert (await buy(world, 7))["left"] == 4


async def test_what_was_used_ends_with_what_was_bought(world):
    await world.open_shop("5000")
    for press in "out:7", None:
        bought = await buy(world, 7)
        for left in 3, 2:
            assert (await world.api("POST", "orders", 7, json=GREETING))["left"] == left
        if press:
            await world.press(ADMIN, press)
    # Links given for nothing are not taken from those paid for.
    await world.press(ADMIN, "ask:free")
    await world.write(ADMIN, "700001")
    await world.api("POST", "orders", 700001, json=GREETING)
    await world.press(ADMIN, "drop:700001")
    assert (await buy(world, 700001))["left"] == 4
    await world.press(ADMIN, "ask:price")
    await world.write(ADMIN, "0")
    assert (await world.api("POST", "orders", 7, json=GREETING))["left"] is None
    await world.press(ADMIN, "ask:price")
    await world.write(ADMIN, "5000")
    assert (await world.api("GET", "me", 7))["left"] == 2
    # If the money never came, paying after all gives back what is left of the five.
    await world.press(ADMIN, f"undo:{bought['id']}")
    assert (await world.api("GET", "me", 7))["left"] == 0
    assert (await buy(world, 7))["left"] == 2


async def test_flowers_alone_bring_no_links(world):
    await world.open_shop("5000")
    await world.press(ADMIN, "ask:bouquet")
    await world.write(ADMIN, "10000")
    flowers = {**GREETING, "bouquet": "aa"}
    await buy(world, 7)
    order = await buy(world, 7, flowers)
    assert (order["price"], order["left"]) == (10000, 3) and "jami" not in world.sent(7)[-2]["text"]
    for _ in range(3):
        await world.api("POST", "orders", 7, json=flowers)
    order = await world.api("POST", "orders", 7, json=flowers)
    assert (order["status"], order["price"]) == ("unpaid", 5000)


async def test_an_old_database_learns_to_count(tmp_path):
    import sqlite3
    path = str(tmp_path / "old")
    old = sqlite3.connect(path)
    old.execute("CREATE TABLE orders (id INTEGER PRIMARY KEY, user_id BIGINT, greeting TEXT, price BIGINT, status TEXT, token TEXT, created BIGINT, expires BIGINT, answers BIGINT)")
    old.execute("INSERT INTO orders (user_id, price) VALUES (7, 5000)")
    old.commit()
    old.close()
    for _ in range(2):
        db = await connect("", path)
        assert [r["links"] for r in await db.run("SELECT * FROM orders")] == [None]
        await db.close()


async def test_flowers_are_paid_for_once(world, monkeypatch):
    monkeypatch.setattr("shop.LINKS", 50)  # not what this is about
    await world.open_shop("5000")
    await world.press(ADMIN, "ask:bouquet")
    await world.write(ADMIN, "10000")
    flowers = {**GREETING, "bouquet": "aa"}
    # Whoever has paid for a link only still pays for the flowers, and for nothing else.
    await buy(world, 7)
    me = await world.api("GET", "me", 7)
    assert me["free"] and me["bouquet"] == 10000
    bill = await world.api("POST", "orders", 7, json=flowers)
    assert (bill["status"], bill["price"]) == ("unpaid", 10000)
    assert (await world.api("GET", "me", 7))["order"]["id"] == bill["id"]
    # Until the receipt is approved they have none, but need not pay again either. A plain link does not wait for it.
    await world.api("POST", f"orders/{bill['id']}/receipt", 7, data=PNG)
    assert (await world.api("GET", "me", 7))["bouquet"] == 10000
    assert await world.api("POST", "orders", 7, json=flowers, status=409) == {"error": "in_review"}
    assert (await world.api("POST", "orders", 7, json=GREETING))["status"] == "done"
    await world.press(ADMIN, f"no:{bill['id']}")
    assert (await world.api("POST", "orders", 7, json=flowers))["price"] == 10000
    await world.api("POST", f"orders/{bill['id']}/receipt", 7, data=PNG)
    await world.press(ADMIN, f"ok:{bill['id']}")
    # From then on every bouquet is theirs, even if flowers are no longer sold.
    for price in "20000", "-":
        await world.press(ADMIN, "ask:bouquet")
        await world.write(ADMIN, price)
        assert (await world.api("GET", "me", 7))["bouquet"] == 0
        for bouquet in "Dh", "aabhzaaaaa":
            order = await world.api("POST", "orders", 7, json={**GREETING, "bouquet": bouquet})
            assert (order["status"], order["price"]) == ("done", 0)
    # Both may be paid for in one go; and it is so for this person alone.
    await world.press(ADMIN, "ask:bouquet")
    await world.write(ADMIN, "10000")
    assert (await world.api("GET", "me", 8))["bouquet"] == 10000
    assert (await buy(world, 8, flowers))["price"] == 15000
    me = await world.api("GET", "me", 8)
    assert me["free"] and me["bouquet"] == 0
    assert (await world.api("POST", "orders", 8, json=flowers))["status"] == "done"
    # A name that looks like a bouquet opens nothing.
    await buy(world, 9, {**GREETING, "name": '"bouquet": "aa"'})
    assert (await world.api("GET", "me", 9))["bouquet"] == 10000


async def test_an_old_bill_is_forgotten_once_links_are_free(world):
    await world.open_shop("5000")
    await buy(world, 7)
    db = world.client.app[main.SHOP].db
    await db.run("UPDATE orders SET expires = 1")
    await db.run("INSERT INTO orders (user_id, greeting, price, status, created) VALUES (7, $1, 5000, 'unpaid', 1)", json.dumps(GREETING))
    assert (await world.api("GET", "me", 7))["order"] is None


def buttons(message):
    return {b["callback_data"]: b["text"] for row in message["reply_markup"]["inline_keyboard"] for b in row}


async def test_the_admin_may_expel_a_buyer(world):
    await world.open_shop("5000")
    await world.press(ADMIN, "ask:bouquet")
    await world.write(ADMIN, "10000")
    flowers = {**GREETING, "bouquet": "aa"}
    bought = await buy(world, 700001, flowers)
    await buy(world, 700002, {**GREETING, "lang": "ru"})
    later = await world.api("POST", "orders", 700001, json=flowers)
    await world.write(ADMIN, "/admin")
    assert "Sotib olganlar: <b>2</b>" in world.sent(ADMIN)[-1]["text"] and "buyers:0" in buttons(world.sent(ADMIN)[-1])
    await world.press(ADMIN, "buyers:0")
    assert [*buttons(world.sent(ADMIN)[-1]).items()][:2] == [("buyer:700002", "Vali · 5 000 so‘m"), ("buyer:700001", "Vali · 15 000 so‘m")]
    await world.press(ADMIN, "buyer:700001")
    card = world.sent(ADMIN)[-1]
    assert "15 000 so‘m</b> (gullar va portret ham ochiq)" in card["text"] and "havolalari: <b>2</b>" in card["text"]
    assert {"out:700001", "outall:700001"} < set(buttons(card))

    # Nobody else can do it. Links that were made stay, and everything costs again.
    await world.press(700002, "out:700001")
    assert (await world.api("GET", "me", 700001))["free"]
    await world.press(ADMIN, "out:700001")
    assert "bekor qilindi" in world.sent(700001)[-1]["text"] and "ishlayveradi" in world.sent(ADMIN)[-1]["text"]
    me = await world.api("GET", "me", 700001)
    assert (me["free"], me["bouquet"]) == (False, 10000)
    for order in bought, later:
        await world.api("GET", "greetings/" + order["link"].split("=")[1])
    assert (await world.api("GET", "me", 700002))["free"]
    told = len(world.sent(700001))
    await world.press(ADMIN, "out:700001")
    assert len(world.sent(700001)) == told and world.calls[-1][1]["text"] == "Bu odam allaqachon chiqarilgan"
    await world.press(ADMIN, "buyers:0")
    assert "buyer:700001" not in buttons(world.sent(ADMIN)[-1])

    # They may buy again, but even a faultless receipt waits for the admin.
    order = await order_with(world, 700001, good_receipt(world, price="5 000"))
    assert (order["status"], order["price"]) == ("review", 5000) and "chiqarilgan" in world.sent(ADMIN, "editMessageCaption")[-1]["caption"]
    await world.press(ADMIN, f"ok:{order['id']}")
    assert (await world.api("GET", "me", 700001))["free"]

    # With their links, and in their language.
    await world.press(ADMIN, "outall:700002")
    assert "отменено" in world.sent(700002)[-1]["text"] and "не открываются" in world.sent(700002)[-1]["text"]
    assert (await world.api("GET", "me", 700002)) == {"free": False, "left": 0, "links": 5, "price": 5000, "bouquet": 10000, "order": None}
    await world.press(ADMIN, "buyer:700002")
    assert "Amaldagi to‘lovi yo‘q" in world.sent(ADMIN)[-1]["text"] and set(buttons(world.sent(ADMIN)[-1])) == {"buyers:0"}


async def test_expelled_with_all_links(world):
    await world.open_shop("5000")
    first = await buy(world, 700001)
    second = await world.api("POST", "orders", 700001, json=GREETING)
    await world.api("GET", "greetings/" + first["link"].split("=")[1])  # one has been opened, one waits
    # Found by the number under a receipt; a wrong one changes nothing.
    await world.press(ADMIN, "ask:buyer")
    await world.write(ADMIN, "Ali")
    assert "faqat raqam" in world.sent(ADMIN)[-1]["text"]
    await world.write(ADMIN, "700001")
    assert "outall:700001" in buttons(world.sent(ADMIN)[-1])
    await world.press(ADMIN, "outall:700001")
    for order in first, second:
        assert (await world.api("GET", "greetings/" + order["link"].split("=")[1], status=410))["error"] == "expired"

    # Somebody given links for free is expelled the same way.
    await world.press(ADMIN, "ask:free")
    await world.write(ADMIN, "700003")
    await world.press(ADMIN, "buyer:700003")
    assert "Bepul ro‘yxatida" in world.sent(ADMIN)[-1]["text"]
    await world.press(ADMIN, "out:700003")
    assert not (await world.api("GET", "me", 700003))["free"]


async def test_a_payment_ended_and_taken_back_may_be_made_after_all(world):
    await world.open_shop("5000")
    order = await order_with(world, 700001, good_receipt(world, price="5 000"))
    await world.press(ADMIN, "out:700001")
    await world.press(ADMIN, f"undo:{order['id']}")
    again = await buy(world, 700001)
    assert again["id"] == order["id"] and (await world.api("GET", "me", 700001))["free"]


async def test_a_receipt_lost_when_the_server_stops_is_asked_for_again(world):
    await world.open_shop()
    shop = world.client.app[main.SHOP]
    lost, fine = [await world.api("POST", "orders", user, json=GREETING) for user in (7, 8)]
    await world.api("POST", f"orders/{fine['id']}/receipt", 8, data=PNG)
    await world.settle()
    assert not await shop.db.run("SELECT * FROM undelivered")

    async def stops(*_, **__):
        raise asyncio.CancelledError
    call, shop.telegram.call = shop.telegram.call, stops
    with pytest.raises(asyncio.CancelledError):
        await shop.submit_receipt({"id": 7, "first_name": "Ali"}, lost["id"], file=PNG)
    shop.telegram.call = call
    assert (await world.api("GET", "me", 7))["order"]["status"] == "review"
    # It might still be on its way from the server that is about to stop.
    await shop.recover(int(time.time()) - 60)
    assert (await world.api("GET", "me", 7))["order"]["status"] == "review"
    told = len(world.sent(8))
    await shop.recover(int(time.time()) + 1)
    assert (await world.api("GET", "me", 7))["order"]["status"] == "unpaid" and "qaytadan yuboring" in world.sent(7)[-1]["text"]
    assert (await world.api("GET", "me", 8))["order"]["status"] == "review" and len(world.sent(8)) == told
    assert (await order_with(world, 7, good_receipt(world)))["status"] == "done"


async def test_the_admin_finds_what_waits_for_an_answer(world):
    await world.open_shop()
    assert "waiting" not in buttons(world.sent(ADMIN)[-1])
    await world.press(ADMIN, "waiting")
    assert "yo‘q" in world.sent(ADMIN)[-1]["text"]
    orders = [await order_with(world, user, PNG) for user in (7, 8)]
    await world.write(ADMIN, "/admin")
    assert buttons(world.sent(ADMIN)[-1])["waiting"].endswith(": 2")
    await world.press(ADMIN, "waiting")
    for order, user, message in zip(orders, (7, 8), world.sent(ADMIN)[-2:]):
        assert f"#{order['id']}" in message["text"] and f"<code>{user}</code>" in message["text"] and "Madina &lt;3" in message["text"]
        assert set(buttons(message)) == {f"ok:{order['id']}", f"no:{order['id']}"}
    await world.update(callback_query={"id": "c", "from": {"id": ADMIN}, "data": f"ok:{orders[0]['id']}",
                                       "message": {"message_id": 9, "chat": {"id": ADMIN}, "text": "Buyurtma\n\nCheki"}})
    assert world.sent(ADMIN, "editMessageText")[-1]["text"] == "Buyurtma\n\n✅ Tasdiqlandi"
    assert (await world.api("GET", f"orders/{orders[0]['id']}", 7))["status"] == "done"


async def test_many_buyers_are_shown_in_pages(world):
    db = world.client.app[main.SHOP].db
    for user in range(700001, 700013):
        await db.run("INSERT INTO orders (user_id, greeting, price, status, created) VALUES ($1, $2, 5000, 'done', 1)", user, json.dumps(GREETING))
    world.failing = {("getChat", 700012)}
    await world.press(ADMIN, "buyers:0")
    page = buttons(world.sent(ADMIN)[-1])
    assert page["buyer:700012"] == "700012 · 5 000 so‘m" and "buyer:700003" in page and "buyer:700002" not in page
    assert "buyers:10" in page and "buyers:-10" not in page
    await world.press(ADMIN, "buyers:10")
    page = buttons(world.sent(ADMIN)[-1])
    assert [b for b in page if b.startswith("buyer")] == ["buyer:700002", "buyer:700001", "buyers:0"]


async def test_a_bouquet_costs_extra(world):
    await world.open_shop()
    flowers = {**GREETING, "bouquet": "aaDabhzaaa"}
    # Not offered before it has a price, though the admin may make one.
    assert (await world.api("GET", "me", 7))["bouquet"] is None
    me = await world.api("GET", "me", ADMIN)
    assert me["bouquet"] == 0 and me["customers"] == {"price": 15000, "bouquet": None}  # not on sale, which the admin has to know
    assert await world.api("POST", "orders", 7, json=flowers, status=409) == {"error": "no_bouquet"}
    assert (await world.api("POST", "orders", ADMIN, json=flowers))["status"] == "done"
    await world.press(ADMIN, "ask:bouquet")
    await world.write(ADMIN, "10 000 so‘m")
    assert "+10 000 so‘m" in world.sent(ADMIN)[-1]["text"]
    me = await world.api("GET", "me", 7)
    assert (me["price"], me["bouquet"], me["free"]) == (15000, 10000, False)
    # The price is worked out here, whatever the app believes; without flowers it is lower again.
    order = await world.api("POST", "orders", 7, json=flowers)
    assert order["price"] == 25000 and "25 000 so‘m" in world.sent(7)[-1]["text"]
    assert (await world.api("POST", "orders", 7, json=GREETING))["price"] == 15000
    assert (await world.api("POST", "orders", 7, json=flowers))["id"] == order["id"]
    await world.write(7, photo=[{"file_id": "chek"}])
    receipt = world.sent(ADMIN, "sendPhoto")[-1]
    assert "25 000" in receipt["caption"] and "guldasta bilan" in receipt["caption"]
    await world.press(ADMIN, receipt["reply_markup"]["inline_keyboard"][0][0]["callback_data"])
    link = (await world.api("GET", f"orders/{order['id']}", 7))["link"]
    assert (await world.api("GET", "greetings/" + link.partition("=")[2]))["bouquet"] == "aaDabhzaaa"
    # Free links do not make bouquets free.
    await world.press(ADMIN, "ask:price")
    await world.write(ADMIN, "0")
    assert (await world.api("POST", "orders", 8, json=GREETING))["status"] == "done"
    order = await world.api("POST", "orders", 8, json=flowers)
    assert (order["status"], order["price"]) == ("unpaid", 10000)
    await world.press(ADMIN, "ask:bouquet")
    await world.write(ADMIN, "-")
    assert (await world.api("GET", "me", 8))["bouquet"] is None
    for wrong in "aa1", "az", "aA", "aaaa", "Eaaaaa", "aa" * 7 + "a":
        await world.api("POST", "orders", ADMIN, json={**GREETING, "bouquet": wrong}, status=409)


async def test_one_payment_opens_flowers_roses_and_portraits(world):
    await world.open_shop()
    face = "Az09-_" * 2048
    gift = {**GREETING, "bouquet": "aa", "roses": "ac", "portrait": face}
    for extra in {"roses": "ac"}, {"portrait": face}:
        assert await world.api("POST", "orders", 7, json={**GREETING, **extra}, status=409) == {"error": "no_bouquet"}
    await world.press(ADMIN, "ask:bouquet")
    await world.write(ADMIN, "10000")
    assert "Pro narxi: <b>+10 000" in world.sent(ADMIN)[-1]["text"]
    assert (await world.api("GET", "me", 7))["bouquet"] == 10000
    me = await world.api("GET", "me", ADMIN)  # pays nothing, but is told what others pay
    assert me["free"] and me["bouquet"] == 0 and me["customers"] == {"price": 15000, "bouquet": 10000}
    assert "customers" not in await world.api("GET", "me", 7)
    # All of them in one greeting cost it once.
    order = await buy(world, 7, gift)
    assert order["price"] == 25000
    caption = world.sent(ADMIN, "sendPhoto")[-1]["caption"]
    assert "💐 guldasta bilan · 🌹 katta guldasta bilan" in caption and "portret bilan" in caption and len(caption) < 1024
    shown = await world.api("GET", "greetings/" + order["link"].partition("=")[2])
    assert (shown["bouquet"], shown["roses"], shown["portrait"]) == ("aa", "ac", face)
    # From then on all of them are open, whichever it was paid with.
    await buy(world, 8, {**GREETING, "bouquet": "aa"})
    await buy(world, 9, {**GREETING, "portrait": face})
    for user in 7, 8, 9:
        me = await world.api("GET", "me", user)
        assert me["free"] and me["bouquet"] == 0
        for extra in {"bouquet": "aa"}, {"roses": "b"}, {"portrait": face}:
            assert (await world.api("POST", "orders", user, json={**GREETING, **extra}))["status"] == "done"
    # A link alone does not open them, and whoever is expelled pays again.
    await buy(world, 10)
    assert (await world.api("POST", "orders", 10, json=gift))["price"] == 10000
    await world.press(ADMIN, "out:9")
    assert (await world.api("POST", "orders", 9, json=gift))["price"] == 25000
    for wrong in {"roses": "i"}, {"roses": "abc"}, {"portrait": "A" * 12287}, {"portrait": "A" * 12287 + "!"}, {"portrait": "A" * 12289}:
        await world.api("POST", "orders", ADMIN, json={**GREETING, **wrong}, status=409)


async def test_the_stories_that_belong_to_pro(world, monkeypatch):
    monkeypatch.setattr("shop.LINKS", 50)  # not what this is about
    await world.open_shop()
    paris = {**GREETING, "kind": "paris"}
    assert await world.api("POST", "orders", 7, json=paris, status=409) == {"error": "no_bouquet"}
    await world.press(ADMIN, "ask:bouquet")
    await world.write(ADMIN, "10000")
    order = await buy(world, 7, paris)
    assert order["price"] == 25000 and "🗼 Parij hikoyasi bilan" in world.sent(ADMIN, "sendPhoto")[-1]["caption"]
    assert (await world.api("GET", "greetings/" + order["link"].partition("=")[2]))["kind"] == "paris"
    # It opens the flowers and the other story, and they open it.
    await buy(world, 8, {**GREETING, "bouquet": "aa"})
    for user in 7, 8:
        for greeting in paris, {**paris, "bouquet": "aa"}, {**GREETING, "kind": "space"}, {**GREETING, "kind": "seasons", "roses": "ac"}, {**GREETING, "kind": "sands"}, {**GREETING, "kind": "knight"}, {**GREETING, "kind": "yours"}, {**GREETING, "kind": "thread"}:
            assert (await world.api("POST", "orders", user, json=greeting))["status"] == "done"
    for user, kind, said in (11, "sands", "⏳ Oltin qumlar hikoyasi bilan"), (12, "knight", "⚔️ Ritsar va ayriliq hikoyasi bilan"), (13, "yours", "💞 Seniki bo‘lay hikoyasi bilan"), (14, "thread", "🧵 Qizil ip hikoyasi bilan"):
        order = await buy(world, user, {**GREETING, "kind": kind})
        assert order["price"] == 25000 and said in world.sent(ADMIN, "sendPhoto")[-1]["caption"]
    space = {**GREETING, "kind": "space"}
    order = await buy(world, 9, space)
    assert order["price"] == 25000 and "🪐 Koinot hikoyasi bilan" in world.sent(ADMIN, "sendPhoto")[-1]["caption"]
    assert (await world.api("POST", "orders", 9, json=paris))["status"] == "done"
    # Who bought it while it cost nothing more keeps the link, and has not bought Pro.
    await world.client.app[main.SHOP].db.run("UPDATE orders SET created = $1 WHERE user_id = 9", SPACE_IN_PRO - 1)
    await world.client.app[main.SHOP].db.run("DELETE FROM orders WHERE user_id = 9 AND id <> $1", order["id"])
    assert (await world.api("GET", "greetings/" + order["link"].partition("=")[2]))["kind"] == "space"
    assert (await world.api("GET", "me", 9))["bouquet"] == 10000
    assert (await world.api("POST", "orders", 9, json=space))["price"] == 10000
    assert (await world.api("POST", "orders", 9, json=GREETING))["status"] == "done"


async def test_admin_settings(world):
    order = await world.api("POST", "orders", 7, json=GREETING, status=409)
    assert order == {"error": "not_ready"} and "kiritilmagan" in world.sent(ADMIN)[-1]["text"]
    await world.open_shop()
    panel = world.sent(ADMIN)[-1]["text"]
    assert "15 000 so‘m" in panel and "8600 1234 5678 9012" in panel and "Aliyev Vali" in panel
    # A wrong answer changes nothing and may be corrected.
    await world.press(ADMIN, "ask:card")
    await world.write(ADMIN, "8600 1234 Vali")
    await world.write(ADMIN, "9860123456789012 Karimova")
    assert (await world.api("POST", "orders", 7, json=GREETING))["card"] == "9860 1234 5678 9012"
    # Nobody else gets at them.
    await world.press(7, "ask:price")
    await world.write(7, "/admin")
    await world.write(7, "1")
    assert (await world.api("GET", "me", 7))["price"] == 15000
    # A new price means a new bill; zero means free for all.
    await world.press(ADMIN, "ask:price")
    await world.write(ADMIN, "20000")
    assert (await world.api("POST", "orders", 7, json=GREETING))["price"] == 20000
    assert "20 000" in world.sent(7)[-1]["text"]
    await world.press(ADMIN, "ask:price")
    await world.write(ADMIN, "0")
    assert (await world.api("POST", "orders", 7, json=GREETING))["status"] == "done"


async def test_only_genuine_users(world):
    await world.open_shop()
    for bad in [None, "", "hash=1", init_data(7, token="1:x"), init_data(7, age=90000), init_data(7).replace("%22id%22%3A+7", "%22id%22%3A+1")]:
        assert await world.api("GET", "me", bad, status=401) == {"error": "telegram"}
        await world.api("POST", "orders", bad, status=401, json=GREETING)
    assert check_init_data(init_data(7), TOKEN)["id"] == 7
    order = await world.api("POST", "orders", 7, json=GREETING)
    await world.api("GET", f"orders/{order['id']}", 8, status=404)
    await world.api("POST", f"orders/{order['id']}/receipt", 8, status=404, data=PNG)
    await world.update(status=403, secret="x", callback_query={"id": "c", "from": {"id": ADMIN}, "data": f"ok:{order['id']}"})
    assert (await world.api("GET", f"orders/{order['id']}", 7))["status"] == "unpaid"


async def test_bad_input(world):
    await world.open_shop()
    for bad in [[], "x", {}, {"name": " "}, {"name": 5}, {**GREETING, "letter": "x" * 3001}, {**GREETING, "since": "kecha"}]:
        await world.api("POST", "orders", 7, status=409, json=bad)
    await world.api("POST", "orders", 7, status=409, data=b"{")
    order = await world.api("POST", "orders", 7, json=GREETING)
    path = f"orders/{order['id']}/receipt"
    for bad in b"", b"<html>", b"MZ" + b"0" * 99:
        assert await world.api("POST", path, 7, status=409, data=bad) == {"error": "bad_file"}
    # When the admin cannot be reached the receipt may be sent again.
    world.failing = {("sendPhoto", ADMIN), ("sendDocument", ADMIN)}
    assert await world.api("POST", path, 7, status=409, data=PNG) == {"error": "send_failed"}
    world.failing = {("sendPhoto", ADMIN)}  # Telegram refuses some pictures as photos
    assert (await world.api("POST", path, 7, data=PNG))["status"] == "review"
    assert world.sent(ADMIN, "sendDocument")[-1]["document"] == PNG
    await world.api("GET", "greetings/nope", status=404)


async def test_receipts_do_not_flood_the_admin(world):
    await world.open_shop()
    db = world.client.app[main.SHOP].db
    # One bill at a time is what the app leads to, but older ones may be open again after a payment was taken back.
    for i in range(1, 5):
        await db.run("INSERT INTO orders (user_id, greeting, price, status, created) VALUES (7, $1, 5000, 'rejected', $2)", json.dumps(GREETING), i)
    world.calls.clear()
    for i, row in enumerate(await db.run("SELECT id FROM orders ORDER BY id")):
        await world.api("POST", f"orders/{row['id']}/receipt", 7, status=200 if i < 3 else 409, data=PNG)
    assert len(world.sent(ADMIN, "sendPhoto")) == 3


def good_receipt(world, price="15 000", number="2841059377", minute="12:45"):
    """A receipt without fault, for a price, and unlike others."""
    data = PNG + f"{price} {number} {minute}".encode()
    world.written[data] = (f"O‘tkazma muvaffaqiyatli\n{price} so‘m\nKomissiya 0 so‘m\nKimga 8600 12** **** 9012\nQabul qiluvchi VALI ALIYEV\n"
                           f"Sana {receipt.today():%d.%m.%Y} {minute}\nTranzaksiya raqami {number}\n")
    return data


async def order_with(world, user, data):
    order = await world.api("POST", "orders", user, json=GREETING)
    await world.api("POST", f"orders/{order['id']}/receipt", user, data=data)
    await world.settle()
    return await world.api("GET", f"orders/{order['id']}", user)


async def test_the_bot_approves_a_faultless_receipt_and_the_admin_may_take_it_back(world):
    await world.open_shop()
    data = good_receipt(world)
    order = await order_with(world, 7, data)
    assert order["status"] == "done" and order["link"] in world.sent(7)[-1]["text"]
    [edit] = world.sent(ADMIN, "editMessageCaption")
    assert "o‘zi tasdiqladi" in edit["caption"] and f"#{order['id']}" in edit["caption"] and edit["parse_mode"] == "HTML"
    assert edit["message_id"] == 100 + [m for m, _ in world.calls].index("sendPhoto") + 1
    [[undo]] = edit["reply_markup"]["inline_keyboard"]
    assert (await world.api("GET", "me", 7))["free"]

    # Nobody but the admin takes links back, and not twice.
    await world.press(7, undo["callback_data"])
    token = order["link"].split("=")[1]
    await world.api("GET", "greetings/" + token)
    await world.press(ADMIN, undo["callback_data"])
    await world.api("GET", "greetings/" + token, status=404)
    assert "kelib tushmadi" in world.sent(7)[-1]["text"] and "o‘chirildi" in world.sent(ADMIN, "editMessageCaption")[-1]["caption"]
    told = len(world.sent(7))
    await world.press(ADMIN, undo["callback_data"])
    assert len(world.sent(7)) == told and not (await world.api("GET", "me", 7))["free"]

    # From now on the admin judges this customer, until one of the receipts turns out well.
    order = await order_with(world, 7, good_receipt(world, number="5550001112", minute="13:01"))
    assert order["status"] == "review" and "oldin puli tushmagan" in world.sent(ADMIN, "editMessageCaption")[-1]["caption"]
    await world.press(ADMIN, f"ok:{order['id']}")
    db = world.client.app[main.SHOP].db
    assert (await world.api("GET", "me", 7))["free"] and not await db.run("SELECT * FROM distrusted")


async def test_while_the_bot_reads_the_admin_is_told_so(world):
    await world.open_shop()
    await order_with(world, 7, good_receipt(world))
    [before], [after] = world.sent(ADMIN, "sendPhoto"), world.sent(ADMIN, "editMessageCaption")
    assert "Bot tekshiryapti" in before["caption"] and len(before["reply_markup"]["inline_keyboard"][0]) == 2
    assert "Sizdan hech narsa kerak emas" in after["caption"] and "tekshiryapti" not in after["caption"]
    # Once the link is taken back, nothing says that all is well.
    assert after["caption"].count("\n\n") == 1
    # If the bot does not check, the admin is not told to wait.
    await world.press(ADMIN, "auto:off")
    await order_with(world, 8, good_receipt(world))
    assert "Pul tushgan bo‘lsa, tasdiqlang." in world.sent(ADMIN, "sendPhoto")[-1]["caption"]


async def test_a_receipt_is_read_to_the_end_by_the_next_server(world, monkeypatch):
    await world.open_shop()
    shop = world.client.app[main.SHOP]
    world.files["photo"] = good_receipt(world)
    world.files["cheap"] = good_receipt(world, price="5 000", number="5550001112", minute="13:01")
    reading = asyncio.Event()

    async def stops(data, way="quick"):
        reading.set()
        await asyncio.Event().wait()
    monkeypatch.setattr("shop.read_text", stops)
    for user, file in (7, "photo"), (8, "cheap"), (9, "photo"):
        await world.api("POST", "orders", user, json=GREETING)
        await world.write(user, photo=[{"file_id": file}])
    await reading.wait()
    await asyncio.sleep(.05)
    await shop.stop()
    shop._checks.clear()
    await world.press(ADMIN, f"no:{(await world.api('GET', 'me', 9))['order']['id']}")  # meanwhile the admin has judged this one
    monkeypatch.setattr("shop.read_text", world.read_text)
    # It may have got as far as remembering the receipt.
    mine = (await world.api("GET", "me", 7))["order"]["id"]
    await shop.db.run("INSERT INTO receipts (mark, order_id) VALUES ($1, $2)", "#2841059377", mine)

    await shop.recover(int(time.time()) - 60)  # the other server may still be at it
    await world.settle()
    assert (await world.api("GET", "me", 7))["order"]["status"] == "review"
    await shop.recover(int(time.time()) + 1)
    await world.settle()
    orders = {user: (await world.api("GET", "me", user))["order"] for user in (7, 8, 9)}
    assert [o["status"] for o in orders.values()] == ["done", "done", "rejected"]
    assert orders[7]["link"] in world.sent(7)[-1]["text"]
    [note] = [m["caption"] for m in world.sent(ADMIN, "editMessageCaption") if f"#{orders[8]['id']}" in m["caption"]]
    assert "chekda 5 000 so‘m bor" in note
    assert not await shop.db.run("SELECT * FROM unread")
    told = len(world.calls)
    await shop.recover(int(time.time()) + 1)
    await world.settle()
    assert len(world.calls) == told


async def test_a_second_look_finds_what_the_first_missed(world, monkeypatch):
    await world.open_shop()
    looks = []

    async def read_text(data, way="quick"):
        looks.append(way)
        whole = world.written[data]
        return whole if way == "thorough" else "Kimga 86\n" if data == hazy else whole
    monkeypatch.setattr("shop.read_text", read_text)
    hazy = good_receipt(world)
    assert (await order_with(world, 7, hazy))["status"] == "done" and looks == ["quick", "thorough"]
    clear = good_receipt(world, number="77203418865", minute="12:50")
    hazy, looks[:] = None, []
    assert (await order_with(world, 8, clear))["status"] == "done" and looks == ["quick"]


async def test_with_a_real_receipt(world, monkeypatch):
    monkeypatch.setattr("shop.read_text", ocr.read_text)
    await world.open_shop("5000")
    text = GOOD.replace("01.01.2027", f"{receipt.today():%d.%m.%Y}")
    world.files["photo"] = packed(drawn("white", "black", 720, text), "JPEG")
    await world.api("POST", "orders", 7, json=GREETING)
    await world.write(7, photo=[{"file_id": "photo"}])
    assert "Chek qabul qilindi" in world.sent(7)[-1]["text"]  # without waiting for it to be read
    await world.settle()
    assert (await world.api("GET", "me", 7))["order"]["status"] == "done"


async def test_any_receipt_is_approved_and_the_admin_reads_what_does_not_fit(world):
    await world.open_shop()
    order = await order_with(world, 7, good_receipt(world, price="5 000"))
    assert order["status"] == "done"
    [edit] = world.sent(ADMIN, "editMessageCaption")
    assert "o‘zi tasdiqladi" in edit["caption"] and "15 000 so‘m topilmadi, chekda 5 000 so‘m bor" in edit["caption"]
    assert [b["callback_data"] for [b] in edit["reply_markup"]["inline_keyboard"]] == [f"undo:{order['id']}"]
    # One that has neither number nor time is known by all that is on it.
    bare = PNG + b"bare"
    world.written[bare] = "To‘lov muvaffaqiyatli\n15 000 so‘m\nYopish\n"
    assert [(await order_with(world, user, bare))["status"] for user in (8, 9)] == ["done", "review"]
    assert "oldin ham yuborilgan" in world.sent(ADMIN, "editMessageCaption")[-1]["caption"]


async def test_a_doubtful_receipt_is_left_to_the_admin(world):
    await world.open_shop()
    data = good_receipt(world, price="5 000")
    world.written[data] = world.written[data].replace("O‘tkazma muvaffaqiyatli", "O‘tkazma bekor qilindi")
    order = await order_with(world, 7, data)
    assert order["status"] == "review"
    [edit] = world.sent(ADMIN, "editMessageCaption")
    assert "tugallanmagan yoki bekor qilingan" in edit["caption"]
    assert [b["callback_data"] for b in edit["reply_markup"]["inline_keyboard"][0]] == [f"ok:{order['id']}", f"no:{order['id']}"]
    # Once refused it stays so, however often it is sent. But whoever then sends the right one need not wait.
    await world.press(ADMIN, f"no:{order['id']}")
    assert (await order_with(world, 7, good_receipt(world, price="5 000")))["status"] == "review"
    assert "oldin ham yuborilgan" in world.sent(ADMIN, "editMessageCaption")[-1]["caption"]
    await world.press(ADMIN, f"no:{order['id']}")
    assert (await order_with(world, 7, good_receipt(world, number="77203418865", minute="12:50")))["status"] == "done"
    # A file that cannot be fetched is for the admin, too.
    await world.api("POST", "orders", 8, json=GREETING)
    await world.write(8, photo=[{"file_id": "gone"}])
    await world.settle()
    assert "o‘qib bo‘lmadi" in world.sent(ADMIN, "editMessageCaption")[-1]["caption"]
    assert (await world.api("GET", "me", 8))["order"]["status"] == "review"


async def test_what_is_no_receipt_is_refused_at_once(world):
    await world.open_shop()
    friend, chat = PNG + b"a face", PNG + b"a chat"
    world.written[friend], world.written[chat] = "", "Salom, qalaysan?\nYaxshi, rahmat. Ertaga soat 18:30 da ko‘rishamiz\n01.01.2027\n"
    for picture in friend, chat:
        order = await order_with(world, 7, picture)
        assert order["status"] == "rejected" and "chekka o‘xshamaydi" in world.sent(7)[-1]["text"]
        edit = world.sent(ADMIN, "editMessageCaption")[-1]
        assert "o‘zi rad etdi" in edit["caption"]
    # It is not held against them: the right one is approved as ever.
    assert (await order_with(world, 7, good_receipt(world)))["status"] == "done"

    # The admin has the last word, as the money may have come all the same.
    order = await order_with(world, 8, friend)
    [[paid]] = world.sent(ADMIN, "editMessageCaption")[-1]["reply_markup"]["inline_keyboard"]
    await world.press(8, paid["callback_data"])
    assert (await world.api("GET", f"orders/{order['id']}", 8))["status"] == "rejected"
    for _ in range(2):  # pressing it twice changes nothing
        await world.press(ADMIN, paid["callback_data"])
        order = await world.api("GET", f"orders/{order['id']}", 8)
        assert order["status"] == "done" and len([m for m in world.sent(8) if order["link"] in m["text"]]) == 1

    # Nobody keeps the bot and the admin busy for ever. Whoever goes on waits for the admin.
    for status in "rejected", "rejected", "rejected", "review":
        assert (await order_with(world, 9, friend))["status"] == status
    assert "ketma-ket" in world.sent(ADMIN, "editMessageCaption")[-1]["caption"]


async def test_a_receipt_pays_only_once(world):
    await world.open_shop()
    data = good_receipt(world)
    world.files["large"] = data
    await world.api("POST", "orders", 7, json=GREETING)
    await world.write(7, photo=[{"file_id": "small"}, {"file_id": "large"}])
    await world.settle()
    first = (await world.api("GET", "me", 7))["order"]
    assert first["status"] == "done"
    # The same payment, even if the number or the time is out of the picture.
    for user, copy in (8, data), (9, good_receipt(world, number="1")), (10, good_receipt(world, minute="")):
        assert (await order_with(world, user, copy))["status"] == "review"
        assert f"oldin ham yuborilgan (buyurtma #{first['id']})" in world.sent(ADMIN, "editMessageCaption")[-1]["caption"]
    assert (await order_with(world, 11, good_receipt(world, number="77203418865", minute="12:46")))["status"] == "done"


async def test_the_admin_may_be_faster_than_the_bot(world, monkeypatch):
    await world.open_shop()
    data, may_read = good_receipt(world), asyncio.Event()

    async def slowly(data, way="quick"):
        await may_read.wait()
        return world.written[data]
    monkeypatch.setattr("shop.read_text", slowly)
    order = await world.api("POST", "orders", 7, json=GREETING)
    await world.api("POST", f"orders/{order['id']}/receipt", 7, data=data)
    await world.press(ADMIN, f"no:{order['id']}")
    may_read.set()
    await world.settle()
    assert (await world.api("GET", f"orders/{order['id']}", 7))["status"] == "rejected"
    assert len(world.sent(ADMIN, "editMessageCaption")) == 1
    # Still it is known from then on.
    assert (await order_with(world, 8, data))["status"] == "review"


async def test_the_admin_may_judge_alone_and_try_receipts_out(world):
    await world.write(ADMIN, photo=[{"file_id": "x"}])
    await world.settle()
    assert "narx va kartani" in world.sent(ADMIN)[-1]["text"]
    await world.open_shop()
    world.files["good"], world.files["bad"], world.files["friend"] = good_receipt(world), good_receipt(world, price="1 000"), PNG + b"a face"
    world.files["blurred"] = PNG + b"who knows"
    world.written[world.files["friend"]] = ""
    for file, answer in (("good", "o‘zi tasdiqlaydi ✅"), ("bad", "chekda 1 000 so‘m bor"), ("gone", "Xatolik"),
                         ("friend", "darrov rad etadi"), ("blurred", "sizga qoldiradi")):
        await world.write(ADMIN, document={"file_id": file})
        await world.settle()
        assert answer in world.sent(ADMIN)[-1]["text"]
    assert not await world.client.app[main.SHOP].db.run("SELECT * FROM receipts")

    await world.press(7, "auto:off")
    assert await world.client.app[main.SHOP].checks_receipts()
    await world.press(ADMIN, "auto:off")
    assert "siz tasdiqlaysiz" in world.sent(ADMIN)[-1]["text"]
    assert (await order_with(world, 7, good_receipt(world)))["status"] == "review" and not world.sent(ADMIN, "editMessageCaption")
    await world.press(ADMIN, "auto:on")
    assert (await order_with(world, 8, good_receipt(world)))["status"] == "done"


async def test_link_waits_to_be_opened_and_then_lasts_a_day(world):
    order = await world.api("POST", "orders", ADMIN, json=GREETING)
    token, shop = order["link"].split("=")[1], world.client.app[main.SHOP]
    path = "greetings/" + token

    async def ends():
        return (await shop.db.run("SELECT expires FROM orders WHERE token = $1", token))[0]["expires"]

    # However long the sender keeps it and looks at it, through the button in the chat.
    assert world.sent(ADMIN)[-1]["reply_markup"]["inline_keyboard"][0][0]["web_app"]["url"] == order["link"]
    await shop.db.run("UPDATE orders SET created = $1", int(time.time()) - 90 * 24 * 3600)
    assert await world.api("GET", path, ADMIN) == GREETING
    assert await ends() is None
    assert (await world.api("GET", "me", ADMIN))["order"]["link"] == order["link"]

    # The first other person to open it starts the clock, and nobody restarts it.
    assert await world.api("GET", path, 7) == GREETING
    first = await ends()
    assert 24 * 3600 - 5 <= first - time.time() <= 24 * 3600
    await shop.db.run("UPDATE orders SET expires = $1", first - 3600)
    assert await world.api("GET", path) == GREETING
    assert await ends() == first - 3600

    await shop.db.run("UPDATE orders SET expires = $1", int(time.time()) - 1)
    for viewer in None, ADMIN:
        assert await world.api("GET", path, viewer, status=410) == {"error": "expired", "theme": "tun", "lang": "uz"}
    sent = len(world.sent(ADMIN))
    await world.api("POST", f"greetings/{token}/yes")
    assert len(world.sent(ADMIN)) == sent
    assert (await world.api("GET", "me", ADMIN))["order"] is None


async def test_failing_update_is_not_repeated(world):
    await world.press(ADMIN, "ok:nonsense")
    assert "Xatolik" in world.sent(ADMIN)[-1]["text"]


async def test_website(world):
    for path, kind in ("/", "text/html"), ("/?g=abc", "text/html"), ("/main.dart.js", "javascript"), ("/music/song.m4a", ""):
        async with world.client.get(path) as r:
            assert r.status == 200 and kind in r.headers["Content-Type"] and r.headers["Cache-Control"] == "no-cache"
    async with world.client.get("/music/song.m4a", headers={"Range": "bytes=0-9"}) as r:
        assert r.status == 206 and len(await r.read()) == 10  # iPhones insist on this
    async with world.client.get("/bot", allow_redirects=False) as r:
        assert r.headers["Location"] == "https://t.me/morphy_bot"
    for path in "/../server/main.py", "/%2e%2e/server/main.py", "/nothing":
        async with world.client.get(path) as r:
            assert r.status == 404
    async with world.client.head("/healthz") as r:
        assert r.status == 200


def test_database_address():
    neon = "postgresql://u:p%40ss@ep-x-pooler.eu.neon.tech/db?sslmode=require&channel_binding=require"
    assert clean_url(neon) == "postgresql://u:p%40ss@ep-x-pooler.eu.neon.tech/db?sslmode=require"


# The message every other day


def at(day, hour, minute=0):
    return datetime(2027, 1, day, hour, minute, tzinfo=news.TASHKENT).timestamp()


def test_news_come_every_other_day_and_never_at_night():
    def then(last, now):
        return datetime.fromtimestamp(now + news.wait_until_next(last, now), news.TASHKENT)
    assert then(at(1, 18), at(1, 18, 1)) == datetime(2027, 1, 3, 18, tzinfo=news.TASHKENT)
    assert then(at(1, 21, 30), at(3, 17)) == datetime(2027, 1, 3, 18, tzinfo=news.TASHKENT)  # the hour does not drift
    assert news.wait_until_next(at(1, 18), at(3, 18)) == 0
    assert news.wait_until_next(at(1, 18), at(9, 11)) == 0  # the server has slept for days
    assert then(at(1, 18), at(4, 3)) == datetime(2027, 1, 4, 10, tzinfo=news.TASHKENT)
    assert then(at(1, 18), at(4, 23)) == datetime(2027, 1, 5, 10, tzinfo=news.TASHKENT)


async def test_news_go_to_everybody_once(world):
    bulletin = world.client.app[main.NEWS]
    await world.press(ADMIN, "ask:price")
    await world.write(ADMIN, "0")
    await world.api("POST", "orders", 7, json={**GREETING, "lang": "ru"})  # from before there were such messages
    await bulletin.begin()
    await bulletin.begin()
    assert 0 < await bulletin.next() - time.time() < 2 * 24 * 3600  # not at once
    await world.write(8, "/start")
    await world.api("GET", "me", init_data(9, language_code="ru"))
    world.calls.clear()
    world.failing = {("sendMessage", 9)}
    await bulletin.send()
    assert [len(world.sent(user)) for user in (7, 8, 9)] == [1, 1, 1]
    assert "40 языках" in world.sent(7)[0]["text"] and "40 tildagi" in world.sent(8)[0]["text"]
    assert "<b>3</b> kishiga" in world.sent(ADMIN)[-1]["text"] and "1 kishi botni bloklagan" in world.sent(ADMIN)[-1]["text"]

    # Nobody gets it twice, whoever has come since waits for the next, and whoever had left is asked no more.
    world.failing = set()
    await world.write(10, "/start")
    world.calls.clear()
    await bulletin._deliver(1)
    assert not world.calls
    await bulletin.send()
    assert [len(world.sent(user)) for user in (7, 8, 9, 10)] == [1, 1, 0, 1]
    assert "Tort" in world.sent(8)[0]["text"] or "tort" in world.sent(8)[0]["text"]

    # One who does not want them gets none, until they do.
    world.calls.clear()
    assert world.sent(8) == []
    await world.press(8, "news:quiet")
    [buttons] = [p for m, p in world.calls if m == "editMessageReplyMarkup"]
    assert buttons["reply_markup"]["inline_keyboard"][1][0]["callback_data"] == "news:loud"
    await world.write(9, "/start")  # has come back
    world.calls.clear()
    await bulletin.send()
    assert [len(world.sent(user)) for user in (7, 8, 9, 10)] == [1, 0, 1, 1]
    await world.press(8, "news:loud")
    world.calls.clear()
    await bulletin.send()
    assert len(world.sent(8)) == 1


async def test_news_tell_only_of_what_can_be_had(world):
    bulletin = world.client.app[main.NEWS]
    await bulletin.begin()
    await world.write(7, "/start")
    world.calls.clear()
    await bulletin.send()
    assert not world.sent(7)  # there is no price yet
    await world.open_shop()
    assert await bulletin.topics() == ["love", "birthday", "question", "letter"]
    await world.press(ADMIN, "ask:bouquet")
    await world.write(ADMIN, "10000")
    assert len(await bulletin.topics()) == 7
    world.calls.clear()
    await world.press(ADMIN, "news:show")
    assert len(world.sent(ADMIN)) == 8 and not world.sent(7)
    for lang in "uz", "ru":
        assert all(len(texts(lang)["news"][topic]) < 1000 for topic, _ in NEWS)


async def test_admin_turns_the_news_off(world, monkeypatch):
    bulletin = world.client.app[main.NEWS]
    await world.open_shop()
    await world.write(7, "/start")
    await bulletin.begin()
    await world.press(ADMIN, "news:")
    assert "yoqilgan" in world.sent(ADMIN)[-1]["text"] and "Keyingisi" in world.sent(ADMIN)[-1]["text"]
    await world.press(ADMIN, "news:off")
    assert "o‘chirilgan" in world.sent(ADMIN)[-1]["text"]
    monkeypatch.setattr(news, "wait_until_next", lambda last, now: 0)  # it is time
    world.calls.clear()

    async def a_while():
        task = asyncio.create_task(bulletin.keep_going())
        await asyncio.sleep(.5)
        task.cancel()
    await a_while()
    assert not world.sent(7)
    await world.press(7, "news:on")  # is for the admin alone
    await a_while()
    assert not world.sent(7)
    await world.press(ADMIN, "news:on")
    monkeypatch.setattr(news, "wait_until_next", lambda last, now: 0 if now - last > 3600 else 3600)
    await a_while()
    assert len(world.sent(7)) == 1


async def test_news_wait_when_telegram_asks_for_it(world, monkeypatch):
    bulletin, asked = world.client.app[main.NEWS], []

    async def call(method, **params):
        asked.append(method)
        if len(asked) == 1:
            raise TelegramError("sendMessage: Too Many Requests: retry after 0")
    monkeypatch.setattr(world.client.app[main.SHOP].telegram, "call", call)
    assert await bulletin._send(7, "Salom", []) is True and len(asked) == 2
