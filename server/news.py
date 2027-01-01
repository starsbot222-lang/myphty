"""Every other day a short message to all who use the bot, about one thing it can do."""
import asyncio
import json
import re
import time
from datetime import datetime, time as clock, timedelta, timezone

from telegram import TelegramError
from texts import NEWS, texts

EVERY = 2  # days
TASHKENT = timezone(timedelta(hours=5))
HOUR = 18  # when it is sent; if the server sleeps then, as soon as somebody wakes it up, but not at night
DAY = clock(10), clock(22)
UNFINISHED = 12 * 3600  # seconds for which a round that was cut short is still worth going on with
LOOK = 6 * 3600  # seconds after which it looks again, lest the clock or the settings have changed
GONE = re.compile("Forbidden|chat not found|deactivated|PEER_ID_INVALID", re.I)


def wait_until_next(last, now):
    """Seconds until the message after the one sent at `last`. Both are Unix times."""
    here = datetime.fromtimestamp(now, TASHKENT)
    due = datetime.combine(datetime.fromtimestamp(last, TASHKENT).date() + timedelta(days=EVERY), clock(HOUR), TASHKENT)
    if here >= due:
        if DAY[0] <= here.time() < DAY[1]:
            return 0
        due = datetime.combine(here.date() + timedelta(days=here.time() >= DAY[1]), DAY[0], TASHKENT)
    return (due - here).total_seconds()


class News:
    def __init__(self, shop):
        self.shop, self.db = shop, shop.db
        self._known = {}  # user id: language, for those whose row is up to date

    # Who gets it

    async def remember(self, user):
        """Anyone who uses the bot. They hear of the next thing, not of the latest at once."""
        user_id, lang = user["id"], "ru" if user.get("language_code") == "ru" else "uz"
        if self._known.get(user_id) != lang:
            await self._add(user_id, lang)
            self._known[user_id] = lang

    async def _add(self, user_id, lang):
        round_, _ = await self.last()
        await self.db.run(
            "INSERT INTO people (user_id, lang, told) VALUES ($1, $2, $3) ON CONFLICT (user_id) DO UPDATE SET lang = excluded.lang, gone = 0",
            user_id, lang, round_)

    async def choose(self, user_id, wanted):
        """Whether this person wants such messages."""
        await self.db.run("UPDATE people SET quiet = $1 WHERE user_id = $2", int(not wanted), user_id)

    async def count(self):
        """How many get it, and how many do not want it."""
        [row] = await self.db.run("SELECT count(*) AS n, coalesce(sum(quiet), 0) AS quiet FROM people WHERE gone = 0")
        return row["n"] - int(row["quiet"]), int(row["quiet"])

    # When

    async def on(self):
        return await self.shop.setting("news") != "off"

    async def last(self):
        """Number and time of the latest round."""
        round_, _, sent = (await self.shop.setting("news_last")).partition(" ")
        return (int(round_), int(sent)) if sent else (0, 0)

    async def next(self):
        """When the next one is due, as a Unix time."""
        now = time.time()
        return now + wait_until_next((await self.last())[1], now)

    async def begin(self):
        """Once, when there have been no such messages yet: gathers everybody from before, and leaves a day until the first."""
        if (await self.last())[1]:
            return
        if not await self.db.run("INSERT INTO settings (key, value) VALUES ('news_last', $1) ON CONFLICT (key) DO NOTHING RETURNING key",
                                 f"0 {int(time.time()) - (EVERY - 1) * 24 * 3600}"):
            return  # another server was faster
        self.shop.forget("news_last")
        for row in await self.db.run("SELECT user_id FROM free_users"):
            await self._add(row["user_id"], "uz")
        for row in await self.db.run("SELECT user_id, greeting FROM orders WHERE id IN (SELECT max(id) FROM orders GROUP BY user_id)"):
            await self._add(row["user_id"], json.loads(row["greeting"])["lang"])

    async def keep_going(self):
        """Never ends."""
        while True:
            try:
                await self.begin()
                round_, sent = await self.last()
                if round_ and time.time() - sent < UNFINISHED and await self.on():
                    await self._deliver(round_)  # the server may have stopped halfway
                wait = wait_until_next(sent, time.time())
                if not wait and await self.on():
                    await self.send()
                    continue
                await asyncio.sleep(min(wait or LOOK, LOOK))
            except Exception as e:  # the database was away, say
                print("news:", type(e).__name__, e, flush=True)
                await asyncio.sleep(600)

    # What

    async def topics(self):
        """What may be told now: nothing that customers cannot buy yet."""
        if await self.shop.price() is None:
            return []
        extras = await self.shop.extras_price() is not None
        return [topic for topic, needs_extras in NEWS if extras or not needs_extras]

    def _message(self, topic, lang):
        t = texts(lang)
        return t["news"][topic], [[{"text": t["open_app"], "web_app": {"url": self.shop.url + "/"}}], [{"text": t["quiet"], "callback_data": "news:quiet"}]]

    async def show(self, user_id):
        """All of them, one after another."""
        for topic in await self.topics():
            text, buttons = self._message(topic, "uz")
            await self.shop.tell(user_id, text, buttons[:1])

    async def send(self):
        """Begins the next round. Two servers may both try while one takes over from the other; only one will."""
        before = await self.shop.setting("news_last")
        round_ = (await self.last())[0] + 1
        began = await self.db.run("UPDATE settings SET value = $1 WHERE key = 'news_last' AND value = $2 RETURNING key", f"{round_} {int(time.time())}", before)
        self.shop.forget("news_last")
        if began:
            await self._deliver(round_)

    async def _deliver(self, round_):
        """To all who have not had this round."""
        topics = await self.topics()
        if not topics:
            return
        topic, sent, gone = topics[(round_ - 1) % len(topics)], 0, 0
        for row in await self.db.run("SELECT user_id, lang FROM people WHERE told < $1 AND quiet = 0 AND gone = 0 ORDER BY user_id", round_):
            # Marked first: it is better that someone misses one than that they get it twice.
            if not await self.db.run("UPDATE people SET told = $1 WHERE user_id = $2 AND told < $1 RETURNING user_id", round_, row["user_id"]):
                continue
            reached = await self._send(row["user_id"], *self._message(topic, row["lang"]))
            sent += reached is True
            if reached is None:
                gone += 1
                self._known.pop(row["user_id"], None)
                await self.db.run("UPDATE people SET gone = 1 WHERE user_id = $1", row["user_id"])
            await asyncio.sleep(.05)  # Telegram allows thirty a second
        if sent or gone:
            await self.shop.tell(self.shop.admin, f"📣 Navbatdagi xabar <b>{sent}</b> kishiga yuborildi." + (f" {gone} kishi botni bloklagan." if gone else ""))

    async def _send(self, user_id, text, buttons):
        """True if it was sent, None if this person has left for good."""
        for _ in range(2):
            try:
                await self.shop.telegram.call("sendMessage", chat_id=user_id, text=text, parse_mode="HTML", reply_markup={"inline_keyboard": buttons})
                return True
            except TelegramError as e:
                if GONE.search(str(e)):
                    return None
                print("news not delivered:", e, flush=True)
                if not (slower := re.search(r"retry after (\d+)", str(e))):
                    return False
                await asyncio.sleep(min(int(slower[1]), 120) + 1)
        return False
