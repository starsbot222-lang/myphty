"""Runs the real server against a stand-in for Telegram.

    pip install -r requirements.txt pytest pytest-asyncio pgserver
    pytest server/tests

Without pgserver only SQLite is tested, not Postgres.
"""
import hashlib
import hmac
import json
import sys
import time
from pathlib import Path
from urllib.parse import unquote, urlencode

import pytest
import pytest_asyncio
from aiohttp import web
from aiohttp.test_utils import TestClient, TestServer

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import main  # noqa: E402
from db import clean_url  # noqa: E402
from telegram import check_init_data  # noqa: E402

try:
    import pgserver
except ImportError:
    pgserver = None

TOKEN, ADMIN, URL = "123:abc", 1, "https://morphy.example"
PNG = b"\x89PNG\r\n\x1a\n" + b"0" * 50
GREETING = {"name": "Madina <3", "letter": "Salom", "question": "Meni sevasanmi?", "theme": "tun", "lang": "uz", "since": "2025-01-01",
            "kind": "", "whom": "", "bouquet": ""}


def init_data(user_id, token=TOKEN, age=0, **more):
    fields = {"auth_date": str(int(time.time()) - age), "query_id": "q", "signature": "s", "user": json.dumps({"id": user_id, "first_name": "Ali", **more})}
    text = "\n".join(f"{k}={v}" for k, v in sorted(fields.items()))
    secret = hmac.new(b"WebAppData", token.encode(), hashlib.sha256).digest()
    return urlencode({**fields, "hash": hmac.new(secret, text.encode(), hashlib.sha256).hexdigest()})


class World:
    """The server, a stand-in for Telegram, and people using them."""

    def __init__(self):
        self.calls, self.failing = [], set()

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
        return web.json_response({"ok": True, "result": {"getMe": {"username": "morphy_bot"}, "getChat": {"first_name": "Vali"}}.get(method, True)})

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
async def world(request, tmp_path):
    w, url = World(), ""
    if request.param == "postgres":
        url = request.getfixturevalue("postgres")
        import asyncpg
        c = await asyncpg.connect(url)
        await c.execute("DROP TABLE IF EXISTS settings, free_users, orders")
        await c.close()
        url += ("&" if "?" in url else "?") + "channel_binding=prefer"  # as in the strings Neon hands out
    fake = web.Application(client_max_size=30_000_000)
    fake.router.add_post("/bot" + TOKEN + "/{method}", w.telegram)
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
    assert me == {"free": False, "price": 15000, "bouquet": None, "order": None}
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
    assert done["link"] in world.sent(7)[-1]["text"]
    assert world.sent(ADMIN, "editMessageCaption")[0]["caption"] == "Chek\n\n✅ Tasdiqlandi"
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


async def buy(world, user, greeting=GREETING, verdict="ok"):
    order = await world.api("POST", "orders", user, json=greeting)
    await world.api("POST", f"orders/{order['id']}/receipt", user, data=PNG)
    await world.press(ADMIN, f"{verdict}:{order['id']}")
    return await world.api("GET", f"orders/{order['id']}", user)


async def test_a_link_is_paid_for_once(world):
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

    # From the second on they are free, whatever the greeting, and for good.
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
    assert me["free"] and me["order"] is None
    assert (await world.api("POST", "orders", 7, json=GREETING))["status"] == "done"

    # That is so for this person alone, and free links given by the admin are no purchase.
    assert (await world.api("POST", "orders", 8, json=GREETING))["price"] == 9000
    await world.press(ADMIN, "ask:free")
    await world.write(ADMIN, "777777")
    assert (await world.api("POST", "orders", 777777, json=GREETING))["status"] == "done"
    await world.press(ADMIN, "drop:777777")
    assert (await world.api("POST", "orders", 777777, json=GREETING))["status"] == "unpaid"


async def test_a_bouquet_is_paid_for_even_when_the_link_is_not(world):
    await world.open_shop("5000")
    await world.press(ADMIN, "ask:bouquet")
    await world.write(ADMIN, "10000")
    flowers = {**GREETING, "bouquet": "aa"}
    assert (await buy(world, 7, flowers))["price"] == 15000
    me = await world.api("GET", "me", 7)
    assert me["free"] and me["bouquet"] == 10000
    bill = await world.api("POST", "orders", 7, json=flowers)
    assert (bill["status"], bill["price"]) == ("unpaid", 10000)
    assert (await world.api("GET", "me", 7))["order"]["id"] == bill["id"]
    # A plain link needs no waiting for the receipt of a bouquet.
    await world.api("POST", f"orders/{bill['id']}/receipt", 7, data=PNG)
    assert (await world.api("POST", "orders", 7, json=GREETING))["status"] == "done"


async def test_an_old_bill_is_forgotten_once_links_are_free(world):
    await world.open_shop("5000")
    await buy(world, 7)
    db = world.client.app[main.SHOP].db
    await db.run("UPDATE orders SET expires = 1")
    await db.run("INSERT INTO orders (user_id, greeting, price, status, created) VALUES (7, $1, 5000, 'unpaid', 1)", json.dumps(GREETING))
    assert (await world.api("GET", "me", 7))["order"] is None


async def test_a_bouquet_costs_extra(world):
    await world.open_shop()
    flowers = {**GREETING, "bouquet": "aaaabhaaaa"}
    # Not offered before it has a price, though the admin may make one.
    assert (await world.api("GET", "me", 7))["bouquet"] is None and (await world.api("GET", "me", ADMIN))["bouquet"] == 0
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
    assert (await world.api("GET", "greetings/" + link.partition("=")[2]))["bouquet"] == "aaaabhaaaa"
    # Free links do not make bouquets free.
    await world.press(ADMIN, "ask:price")
    await world.write(ADMIN, "0")
    assert (await world.api("POST", "orders", 8, json=GREETING))["status"] == "done"
    order = await world.api("POST", "orders", 8, json=flowers)
    assert (order["status"], order["price"]) == ("unpaid", 10000)
    await world.press(ADMIN, "ask:bouquet")
    await world.write(ADMIN, "-")
    assert (await world.api("GET", "me", 8))["bouquet"] is None
    for wrong in "aa1", "az", "aaaa", "kaaaaa", "aa" * 7 + "a":
        await world.api("POST", "orders", ADMIN, json={**GREETING, "bouquet": wrong}, status=409)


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
    await world.press(ADMIN, "ask:bouquet")
    await world.write(ADMIN, "10000")
    await buy(world, 7)  # from here on only bouquets are paid for
    world.calls.clear()
    for i in range(4):
        order = await world.api("POST", "orders", 7, json={**GREETING, "bouquet": "aa"})
        await world.api("POST", f"orders/{order['id']}/receipt", 7, status=200 if i < 3 else 409, data=PNG)
    assert len(world.sent(ADMIN, "sendPhoto")) == 3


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
