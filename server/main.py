"""Myphty: the website, its API and the Telegram bot in one process.

Needs BOT_TOKEN and ADMIN_ID; DATABASE_URL to remember anything for good.
The public address comes from Render, or from BASE_URL elsewhere.
"""
import asyncio
import gzip
import hashlib
import hmac
import os
import sys
import time
from pathlib import Path

from aiohttp import web

import db
from bot import Bot
from news import News
from shop import Refused, Shop, clean_greeting
from telegram import Telegram, TelegramError, check_init_data
from texts import UZ, texts

PUBLIC = Path(__file__).resolve().parent.parent / "public"
SHOP, BOT, NEWS, TOKEN, READY, RECOVERY, TELLING = (web.AppKey(k) for k in ("shop", "bot", "news", "token", "ready", "recovery", "telling"))
HANDOVER = 120  # seconds after which the server that ran before this one is surely gone


def telegram_user(request):
    """The Telegram user behind a request, as signed by Telegram, or None."""
    return check_init_data(request.headers.get("Authorization", "").removeprefix("tma "), request.app[TOKEN])


def user_of(request):
    """The same where there has to be one."""
    user = telegram_user(request)
    if not user:
        raise web.HTTPUnauthorized(text='{"error": "telegram"}', content_type="application/json")
    return user


async def own_order(request):
    order = await request.app[SHOP].order(int(request.match_info["id"]), user_of(request)["id"])
    if not order:
        raise web.HTTPNotFound(text='{"error": "no_order"}', content_type="application/json")
    return order


@web.middleware
async def errors(request, handler):
    try:
        return await handler(request)
    except Refused as e:
        return web.json_response({"error": str(e)}, status=409)


async def me(request):
    user = user_of(request)
    account, _ = await asyncio.gather(request.app[SHOP].account(user["id"]), request.app[NEWS].remember(user))
    return web.json_response(account)


async def place(request):
    user, shop = user_of(request), request.app[SHOP]
    try:
        greeting = clean_greeting(await request.json())
    except ValueError:
        raise Refused("bad_greeting") from None
    return web.json_response(await shop.view(await shop.place(user["id"], greeting)))


async def order(request):
    return web.json_response(await request.app[SHOP].view(await own_order(request)))


async def receipt(request):
    user, shop = user_of(request), request.app[SHOP]
    current = await own_order(request)
    data = await request.read()
    return web.json_response(await shop.view(await shop.submit_receipt(user, current["id"], file=data or b"-")))


async def greeting(request):
    viewer = telegram_user(request)  # nobody, for most who are sent a link
    found = await request.app[SHOP].find(request.match_info["token"], viewer and viewer["id"])
    if not found:
        return web.json_response({"error": "no_link"}, status=404)
    data, valid = found
    if not valid:  # nothing of the letter itself
        return web.json_response({"error": "expired", "theme": data["theme"], "lang": data["lang"]}, status=410)
    return web.json_response(data)


async def said_yes(request):
    await request.app[SHOP].said_yes(request.match_info["token"])
    return web.json_response({})


def webhook_secret(token):
    return hashlib.sha256(f"webhook {token}".encode()).hexdigest()


async def webhook(request):
    given = request.headers.get("X-Telegram-Bot-Api-Secret-Token", "")
    if not hmac.compare_digest(given.encode(), webhook_secret(request.app[TOKEN]).encode()):
        raise web.HTTPForbidden
    update = await request.json()
    try:
        await request.app[BOT].handle(update)
    except Exception as e:  # Telegram would send a failing update again and again
        print("update failed:", type(e).__name__, e, file=sys.stderr, flush=True)
        if user := (update.get("message") or update.get("callback_query") or {}).get("from"):
            await request.app[SHOP].tell(user["id"], texts(user.get("language_code"))["failed"])
    return web.Response()


async def to_bot(request):
    await asyncio.shield(request.app[READY])  # until then it does not know its own name
    raise web.HTTPFound(f"https://t.me/{request.app[BOT].name}")


async def index(_):
    return web.FileResponse(PUBLIC / "index.html")


async def alive(_):
    return web.Response(text="ok")


async def caching(request, response):
    # File names never change, so browsers have to ask whether the content has.
    response.headers["Cache-Control"] = "no-store" if request.path.startswith("/api/") else "no-cache"


async def introduce(app):
    """Tells Telegram where the bot lives. Nothing has to be set up in BotFather."""
    bot, telegram, url = app[BOT], app[SHOP].telegram, app[SHOP].url
    for attempt in range(4):
        try:
            bot.name = (await telegram.call("getMe"))["username"]
            await telegram.call("setWebhook", url=url + "/telegram", secret_token=webhook_secret(app[TOKEN]),
                                allowed_updates=["message", "callback_query"])
            await telegram.call("setChatMenuButton", menu_button={"type": "web_app", "text": UZ["menu"], "web_app": {"url": url + "/"}})
            await telegram.call("setMyCommands", commands=[{"command": "start", "description": "Boshlash"}, {"command": "id", "description": "Mening ID raqamim"}])
            await telegram.call("setMyCommands", language_code="ru", commands=[{"command": "start", "description": "Начать"}, {"command": "id", "description": "Мой ID"}])
            break
        except TelegramError as e:
            wrong = "Unauthorized" in str(e) or "Not Found" in str(e)
            if wrong or attempt == 3:
                await telegram.close()
                raise SystemExit("BOT_TOKEN noto‘g‘ri: BotFather bergan tokenni tekshiring" if wrong else f"Telegram javob bermadi: {e}") from None
            await asyncio.sleep(2 ** attempt)
    try:
        await telegram.call("setMyCommands", scope={"type": "chat", "chat_id": app[SHOP].admin}, commands=[
            {"command": "admin", "description": "Narx, karta, bepul berish"},
            {"command": "start", "description": "Boshlash"},
            {"command": "id", "description": "Mening ID raqamim"},
        ])
    except TelegramError as e:
        print(f"ADMIN_ID botga hali /start yozmagan yoki noto‘g‘ri: {e}", flush=True)
    print(f"@{bot.name} tayyor: {url}", flush=True)


async def tell_news(app):
    await app[READY]  # or there may be nobody to send them
    await asyncio.sleep(HANDOVER)
    await app[NEWS].keep_going()


async def recover(shop):
    started = int(time.time())
    await asyncio.sleep(HANDOVER)
    await shop.recover(started)


def compress():
    """Packs the large text files once; they are then sent packed."""
    for path in [*PUBLIC.glob("*.js"), *PUBLIC.glob("assets/**/*.[ot]tf")]:
        path.with_name(path.name + ".gz").write_bytes(gzip.compress(path.read_bytes(), 6))


async def create_app(token, admin, url, database="", api="https://api.telegram.org", path="data.sqlite3"):
    app = web.Application(middlewares=[errors], client_max_size=20_000_000)
    try:
        store = await db.connect(database, path)
    except Exception as e:  # not the message, which may tell more than logs should
        raise SystemExit(f"DATABASE_URL bilan bazaga ulanib bo‘lmadi ({type(e).__name__}): manzilni tekshiring") from None
    telegram = Telegram(token, api)
    app[TOKEN], app[SHOP] = token, Shop(store, telegram, admin, url.rstrip("/"))
    app[NEWS] = News(app[SHOP])
    app[BOT] = Bot(app[SHOP], app[NEWS])

    async def close(_):
        await app[SHOP].stop()
        await telegram.close()
        await store.close()

    async def get_ready(_):
        # Meanwhile it already answers: whoever woke the server up is waiting.
        app[READY] = asyncio.create_task(introduce(app))
        app[RECOVERY] = asyncio.create_task(recover(app[SHOP]))
        app[TELLING] = asyncio.create_task(tell_news(app))

    async def stop(_):
        app[READY].cancel()
        app[RECOVERY].cancel()
        app[TELLING].cancel()

    app.on_startup.append(get_ready)
    app.on_cleanup.append(stop)
    app.on_cleanup.append(close)
    app.on_response_prepare.append(caching)
    app.add_routes([
        web.get("/", index),
        web.get("/healthz", alive),
        web.get("/bot", to_bot),
        web.post("/telegram", webhook),
        web.get("/api/me", me),
        web.post("/api/orders", place),
        web.get(r"/api/orders/{id:\d{1,15}}", order),
        web.post(r"/api/orders/{id:\d{1,15}}/receipt", receipt),
        web.get("/api/greetings/{token}", greeting),
        web.post("/api/greetings/{token}/yes", said_yes),
        web.static("/", PUBLIC),
    ])
    return app


def main():
    env = os.environ
    token, admin = env.get("BOT_TOKEN", "").strip(), env.get("ADMIN_ID", "").strip()
    url = env.get("BASE_URL") or env.get("RENDER_EXTERNAL_URL", "")
    if not token:
        raise SystemExit("BOT_TOKEN kiritilmagan (Render: Environment bo‘limi)")
    if not admin.isdigit():
        raise SystemExit("ADMIN_ID kiritilmagan yoki raqam emas (Render: Environment bo‘limi)")
    if not url.startswith("https://"):
        raise SystemExit("BASE_URL kerak: saytning https:// bilan boshlanadigan manzili")
    if env.get("RENDER"):
        compress()
    if not env.get("DATABASE_URL"):
        print("DIQQAT: DATABASE_URL yo‘q, ma’lumotlar server qayta yonganda o‘chadi", flush=True)
    web.run_app(create_app(token, int(admin), url, env.get("DATABASE_URL", "")), host="0.0.0.0", port=int(env.get("PORT", 10000)),
                access_log=None, print=None)


if __name__ == "__main__":
    main()
