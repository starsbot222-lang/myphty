# Myphty

"I love you" in 40 languages: a Telegram bot with a Mini App (Flutter Web). The sender types a name, adds an optional letter, date and closing question, picks a colour and watches the result for free. The link to send costs money. The recipient opens it in any browser: they break the seal of an envelope, a book rises out of it, and the camera flies into the heart burning above its pages. Hundreds of small "I love you"s then form a big heart, the name and the number of days together, then the letter and a question whose "No" button runs away. A "Yes" is reported to the sender in the bot. A rose under glass closes the story; its petals float around "I love you" until one closes the page, watches again, or goes to the bot to make one of their own.

The sender may choose a second story instead (`kind` is `space`), which belongs to Pro: a galaxy that one enters with a tap, a tunnel of words, and then, as the chorus starts, the sun and the planets, one language with each. The Earth is missing from its place, as it comes last: "I looked for you in the whole universe, and found you on Earth". A tap leads to the next planet. From the name on, both stories are the same. `lib/love/space.dart` draws the worlds: a ball wrapped in one cloth of words, coloured for each of them. `lib/love/galaxy.dart` lays the words of a spiral galaxy along its arms. `lib/love/voyage.dart` is the way through them. The coasts come from [Natural Earth](https://www.naturalearthdata.com) (public domain) by way of `tool/land.py`.

A third story (`kind` is `paris`) belongs to Pro too, which one payment opens together with the two bouquets, the portrait and the story in space: Paris in a snow globe, a ring, the name, and a balloon over the city. It is made of tiny particles in `web/paris.js` (WebGL2), and `lib/love/live.dart` holds the times that both sides share. Where WebGL2 is missing, the first story is told instead.

The fourth (`kind` is `seasons`) is a part of Pro as well: a record, out of which mountains and a tree grow; two sit under it while the four seasons go by. `web/seasons.js` draws it with the tools of `web/paris.js` (`loveKit`), and `lib/love/seasons_screen.dart` tells it. It takes the hundred and one roses, but neither the bouquet nor the portrait. Four more are told by the same screen and come without gifts: `sands` (`web/sands.js`), an hourglass and a caravan on its way to Registan, and `knight` (`web/knight.js`), who sees his princess marry another and lies down among the poppies. The knight's is a story of parting: nothing in it says "I love you", "No" can be pressed, and the two only meet with a "yes". `yours` (`web/yours.js`) is two halves of a heart written with one sentence; `lib/love/sung.dart` holds when each word is sung and follows the song itself. `thread` (`web/thread.js`) is the red thread of fate, from one hand over the sea and a city to the other. The last part of all four begins only after the answer. Each of these stories but the thread has a song of its own in `web/music/`, named after it. A new scene of this kind adds itself to `lovePlaces` in the browser and to `livePlaces` in the app.

The arrow at the bottom of the first page turns it to birthdays: a present to open, a cake whose candles go out when one blows at the phone (or taps them, where there is no microphone), fireworks around the name, the night sky of the day of birth, the age, a letter, and a thank-you that reaches the sender in the bot. Its music is made by `tool/birthday_music.py`; to use another, replace `web/music/birthday.m4a` (before the candles) and `web/music/party.m4a` (after).

The sky (`lib/love/sky.dart`) is the real one over Uzbekistan in the night after the day of birth: the stars and the moon stand where they stood, the moon is as full as it was, and the brightest star in sight gets the recipient's name. Where the moon is up at some hour of that night, that hour is shown, otherwise ten in the evening. Planets are left out. It only comes if the sender gives the date. The stars and the lines of the constellations come from [d3-celestial](https://github.com/ofrohn/d3-celestial) (BSD licence, `tool/stars.LICENSE`) by way of `tool/stars.py`.

## How a link is sold

1. The app shows the price and the card number; the bot sends the same to the chat.
2. The customer transfers the money and sends the receipt (picture or PDF), in the app or in the chat.
3. The admin gets the receipt with **✅ Ha / ❌ Yo'q**. Meanwhile the server reads it. If the picture is clearly a receipt (it has several of: words of a payment, that it went through, a sum, a date, a transaction number, a card), the bot approves it by itself, whatever the sum, card and date are, and tells the admin what does not fit. The admin then has **🗑 Pul tushmadi**, which takes the link back. Left to the admin are receipts that were sent before, payments that did not go through, customers who were expelled or whose money never came, and what cannot be read or told. Pictures of anything else are refused at once.
4. After the approval the link appears in the app and in the chat. It waits to be sent for as long as one likes, and works for one day from when the recipient first opens it. The sender's own look through the bot's button does not count.

One payment is good for five links (`LINKS` in `server/shop.py`), the one it was made for included; then the customer pays again. The app and the bot say how many are left. Whoever paid before there was a limit (until January 2, 2027) was promised links for good and keeps them. Flowers, the hundred and one roses, the portrait made from a photo and the stories of Pro are paid for once: anyone may look at them and try them out, and the first paid order that has any of them opens all of them for good, though every link with them counts as one of the five. While a receipt is being checked nothing else can be ordered that costs something, so nobody pays twice.

Receipts are read on the server itself with [Tesseract](https://github.com/tesseract-ocr/tesseract): no account, no cost, and nothing is sent to anybody. It reads quickly first, in Latin letters alone, and if anything is in doubt once more and in Russian too. If the server stops meanwhile, the next one begins anew two minutes later. It reads what a receipt says, not whether the money has arrived, so a well-made forgery passes; the admin should still compare receipts with the card now and then. A refused receipt may be followed by a better one, which the bot approves as usual; but after a link was taken back, that customer's receipts wait for the admin. To see how the bot reads a receipt, the admin sends one to the bot. `/admin` has a button that turns all this off.

The admin sets everything with `/admin` in the bot: price (0 makes it free for all), what the flowers add to it (customers are offered none until this is set), card, and who gets links for free for life, by Telegram ID. Customers find their ID with `/id`.

**👥 Sotib olganlar** lists those who have paid. The admin may expel any of them, or anybody by Telegram ID: from then on links and flowers cost them money again, and only the admin can approve their receipts. Their links keep working unless the admin chooses to end those as well.

## A message every other day

At six in the evening, Tashkent time, the bot writes to everybody who has used it about one thing it can do (`NEWS` in `server/texts.py`), a different one each time, and tells the admin how many got it. Render's free plan may be asleep then; in that case it goes out as soon as somebody wakes the server up, between ten in the morning and ten at night. Every message has a button to stop them for good. **📣 Xabarlar** in `/admin` turns them off for all, shows them, and says when the next one is due. Flowers and portraits are not mentioned before they have a price.

## Deploy on Render

New → **Web Service**, connect this repo.

| | |
|---|---|
| Language | Python 3 |
| Build Command | `pip install -r requirements.txt` |
| Start Command | `python server/main.py` |

| Environment variable | |
|---|---|
| `BOT_TOKEN` | from @BotFather |
| `ADMIN_ID` | the admin's Telegram ID, a number |
| `DATABASE_URL` | Postgres connection string, e.g. from neon.com |

Without `DATABASE_URL` everything is kept in a file that Render's free plan deletes on every restart: price, card, free users, orders and links. The webhook and the menu button are set up by the server itself; nothing else is needed in BotFather. Outside Render also set `BASE_URL`, the public `https://` address.

## Code

- `server/`: website, API and bot in one Python process (aiohttp)
- `server/ocr.py` reads receipts, in a process of its own; `server/receipt.py` compares them with the order; `server/tessdata/` holds Tesseract's [language files](https://github.com/tesseract-ocr/tessdata_fast) (Apache 2.0)
- `lib/love/`: the app
- `public/`: the built app, which the server serves

```
pip install -r requirements.txt pytest pytest-asyncio pgserver
pytest
flutter test
```

After changing the app, rebuild and refresh `public/`:

```
flutter build web --release
rm -rf public && cp -r build/web public
```

The pictures of flowers in `assets/flowers/` are taken from the app itself. After changing `lib/love/flowers.dart` or `lib/love/ready.dart`, run `python tool/pictures.py` first (it needs Pillow). The icons of the site come from the logo by way of `python tool/icons.py`. `python tool/pictures.py stories` takes the two pictures in `assets/stories/` by which one chooses a love story. After changing `web/paris.js` or a file that builds on it, run `python tool/scenes.py` for the picture in the form (it needs Playwright and Chrome).
