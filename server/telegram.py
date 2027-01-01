"""The few parts of the Telegram Bot API that are needed."""
import hashlib
import hmac
import json
import time
from urllib.parse import parse_qsl

import aiohttp


class TelegramError(Exception):
    pass


class Telegram:
    def __init__(self, token, api="https://api.telegram.org"):
        self._base, self._files = f"{api}/bot{token}/", f"{api}/file/bot{token}/"
        self._http = aiohttp.ClientSession(timeout=aiohttp.ClientTimeout(total=60))

    async def call(self, method, file=None, **params):
        """[file] is (field, file name, bytes, content type)."""
        params = {k: v for k, v in params.items() if v is not None}
        if file:
            field, name, data, kind = file
            body = aiohttp.FormData()
            for k, v in params.items():
                body.add_field(k, v if isinstance(v, str) else json.dumps(v))
            body.add_field(field, data, filename=name, content_type=kind)
            sending = {"data": body}
        else:
            sending = {"json": params}
        try:
            async with self._http.post(self._base + method, **sending) as r:
                answer = await r.json(content_type=None)
        except (aiohttp.ClientError, TimeoutError, ValueError) as e:
            # `from None`: the original message may contain the token.
            raise TelegramError(f"{method}: {type(e).__name__}") from None
        if not answer.get("ok"):
            raise TelegramError(f"{method}: {answer.get('description')}")
        return answer["result"]

    async def download(self, file_id):
        """The bytes of a file that was sent to the bot."""
        path = (await self.call("getFile", file_id=file_id))["file_path"]
        try:
            async with self._http.get(self._files + path) as r:
                if r.status != 200:
                    raise TelegramError(f"download: {r.status}")
                return await r.read()
        except (aiohttp.ClientError, TimeoutError) as e:
            raise TelegramError(f"download: {type(e).__name__}") from None

    async def close(self):
        await self._http.close()


def check_init_data(init_data, token, max_age=24 * 3600):
    """The user who opened the Mini App, or None if Telegram did not sign this.

    https://core.telegram.org/bots/webapps#validating-data-received-via-the-mini-app
    """
    fields = dict(parse_qsl(init_data, keep_blank_values=True))
    given = fields.pop("hash", "")
    text = "\n".join(f"{k}={v}" for k, v in sorted(fields.items()))
    secret = hmac.new(b"WebAppData", token.encode(), hashlib.sha256).digest()
    wanted = hmac.new(secret, text.encode(), hashlib.sha256).hexdigest()
    if not hmac.compare_digest(given.encode(), wanted.encode()):
        return None
    try:
        if time.time() - int(fields["auth_date"]) > max_age:
            return None
        user = json.loads(fields["user"])
        return user if isinstance(user["id"], int) else None
    except (KeyError, ValueError, TypeError):
        return None
