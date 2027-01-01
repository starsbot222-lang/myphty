"""Storage: Postgres when DATABASE_URL is set, otherwise a local SQLite file.

Queries are written for Postgres ($1, $2, ...) and use only what both understand.
"""
import re
import sqlite3
from urllib.parse import parse_qsl, urlencode, urlsplit, urlunsplit

import asyncpg

SCHEMA = """
CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS free_users (user_id BIGINT PRIMARY KEY, name TEXT NOT NULL, added BIGINT NOT NULL);
CREATE TABLE IF NOT EXISTS orders (
  id {serial},
  user_id BIGINT NOT NULL,
  greeting TEXT NOT NULL,
  price BIGINT NOT NULL,
  status TEXT NOT NULL,
  token TEXT UNIQUE,
  created BIGINT NOT NULL,
  expires BIGINT,
  answers BIGINT NOT NULL DEFAULT 0,
  links BIGINT
);
CREATE INDEX IF NOT EXISTS orders_by_user ON orders (user_id, id);
CREATE TABLE IF NOT EXISTS receipts (mark TEXT PRIMARY KEY, order_id BIGINT NOT NULL);
CREATE TABLE IF NOT EXISTS undelivered (order_id BIGINT PRIMARY KEY, since BIGINT NOT NULL);
CREATE TABLE IF NOT EXISTS unread (order_id BIGINT PRIMARY KEY, since BIGINT NOT NULL, file TEXT NOT NULL, message_id BIGINT NOT NULL, caption TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS ended (order_id BIGINT PRIMARY KEY);
CREATE TABLE IF NOT EXISTS distrusted (user_id BIGINT PRIMARY KEY);
CREATE TABLE IF NOT EXISTS people (
  user_id BIGINT PRIMARY KEY,
  lang TEXT NOT NULL,
  told BIGINT NOT NULL,
  quiet BIGINT NOT NULL DEFAULT 0,
  gone BIGINT NOT NULL DEFAULT 0
);
"""

# What it adds to the number of links its customer may still make, or takes from it. Null is for
# orders from before there was such a number: one that was paid for then is good for any number.
LINKS = "ALTER TABLE orders ADD COLUMN {} links BIGINT"


def clean_url(url):
    """Drops what asyncpg would mistake for a server setting."""
    parts = urlsplit(url.strip())
    query = [(k, v) for k, v in parse_qsl(parts.query) if k != "channel_binding"]
    return urlunsplit(parts._replace(query=urlencode(query)))


class Postgres:
    lasting = True

    async def open(self, url):
        # No statement cache, so that pooled connection strings work too, and
        # none idle for long, as hosted databases go to sleep after five minutes.
        self._pool = await asyncpg.create_pool(
            clean_url(url), min_size=0, max_size=5, statement_cache_size=0, max_inactive_connection_lifetime=240, command_timeout=20)
        await self._pool.execute(SCHEMA.format(serial="BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY"))
        await self._pool.execute(LINKS.format("IF NOT EXISTS"))

    async def run(self, sql, *args):
        try:
            return [dict(r) for r in await self._pool.fetch(sql, *args)]
        except (asyncpg.PostgresConnectionError, asyncpg.InterfaceError, ConnectionError):
            return [dict(r) for r in await self._pool.fetch(sql, *args)]  # the connection had gone stale

    async def close(self):
        await self._pool.close()


class Sqlite:
    lasting = False

    async def open(self, path):
        self._db = sqlite3.connect(path, isolation_level=None)
        self._db.row_factory = sqlite3.Row
        self._db.executescript(SCHEMA.format(serial="INTEGER PRIMARY KEY AUTOINCREMENT"))
        if "links" not in [column["name"] for column in self._db.execute("PRAGMA table_info(orders)")]:
            self._db.execute(LINKS.format(""))

    async def run(self, sql, *args):
        return [dict(r) for r in self._db.execute(re.sub(r"\$(\d+)", r"?\1", sql), args).fetchall()]

    async def close(self):
        self._db.close()


async def connect(url, path="data.sqlite3"):
    db = Postgres() if url else Sqlite()
    await db.open(url or path)
    return db
