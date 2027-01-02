"""Compares what is written on a receipt with what had to be paid.

No receipt proves that money has arrived: a good forgery passes. Whatever
[is_receipt] is good enough to be approved; what about it does not fit this payment
the admin only reads of. Its [marks] tell one receipt from another, so that none
counts twice. A picture that is not clearly a receipt is left to the admin, except
for those that [may_be_receipt] finds to have nothing to do with a payment.
"""
import hashlib
import re
from datetime import date, datetime, timedelta, timezone

from texts import card_text, money

TASHKENT = timezone(timedelta(hours=5))

MONTHS = ("yan|jan|янв", "fev|feb|фев", "mar|мар", "apr|апр", "may|май|мая", "iyu?n|jun|июн",
          "iyu?l|jul|июл", "avg|aug|авг", "sen|sep|сен", "okt|oct|окт", "noy|nov|ноя", "dek|dec|дек")
MONTH = "(" + "|".join(MONTHS) + r")[^\W\d]*"
DATES = [re.compile(p, re.I) for p in (
    r"(?<!\d)(?P<y>\d{4})[-./](?P<m>\d{1,2})[-./](?P<d>\d{1,2})(?!\d)",
    r"(?<!\d)(?P<d>\d{1,2})[-./](?P<m>\d{1,2})[-./](?P<y>\d{4}|\d{2})(?!\d)",
    rf"(?<!\d)(?P<d>\d{{1,2}})[- ]?(?P<m>{MONTH})[.,]? ?(?P<y>\d{{4}}(?!\d))?",
    rf"\b(?P<m>{MONTH})\.? (?P<d>\d{{1,2}})(?!\d)(?:,? (?P<y>\d{{4}}(?!\d)))?",
)]
# A one that was taken for a letter, and a day whose month cannot be made out.
ONE = re.compile(rf"(?<!\w)[TlIi|!](?= ?{MONTH}[.,]? ?\d)", re.I)
SOME_DAY = re.compile(r"\W*(?P<d>\d{1,2}) ?[^\W\d]{1,5}[.,]? ?(?=\d{1,2}:\d\d\W*$)")

TIME = re.compile(r"(?<![\d:])([01]?\d|2[0-3]):([0-5]\d)(?::[0-5]\d)?(?![\d:])")

# Whole numbers only: neither the end of 15 000 nor the beginning of 5 000 000 is 5 000.
AMOUNT = re.compile(r"(?<![\d.,])(?<!\d )(\d{1,3}(?:[ .,'’]\d{3})+|\d+)(?:[.,]\d{1,2})?(?!\d)(?![ .,'’]\d{3}(?!\d))")
CURRENCY = re.compile(r" ?(so.{0,2}m|sum|uzs|с[уў]м)\b", re.I)
NOT_THE_SUM = re.compile("komis|комис|commis|fee|balans|баланс|balance|qoldi|остат|limit|лимит|ke[sš]h?bek|cashback|к[еэ]шб|bonus|бонус", re.I)

NOT_DONE = re.compile(
    r"muvaffaqiyatsiz|osh(?:iril)?ma[dg]|bajarilma|tugallanma|tasdiqlanma|to.{0,2}lanma[dg]|bekor|rad et|xato|kutilmoqda|jarayonda|qaytaril|неусп|не выполн|отмен|отклон|ошибк|ожида|обработк|возврат"
    r"|fail|declin|cancel|pending|refund|reject|error", re.I)

DONE = re.compile(
    r"muvaffaq(?!\w*s[il1]z)|amalga osh(?:iril)?di|\bo.{0,2}tkaz(?:il)?di\b|to.{0,2}landi\b|(?<!не)(?<!не )(?:успешн|выполнен|исполнен|оплачен)|вы перевели"
    r"|(?<!un)success|completed|\bpaid\b", re.I)

# What the app and the bot say while they wait for the money. Some send a picture of that.
OURS = re.compile(
    r"chek rasmini|chekni (?:shu|botning)|havolani olish uchun|kartaga pul o.{0,2}tkazing|raqamini nusxalash"
    r"|скриншот чека|загрузите чек|чтобы получить ссылку|переведите деньги|скопировать номер", re.I)

NUMBERED = re.compile(
    r"tran[zs]|транз|chek|чек|check|receipt|rrn|operat|операц|amaliyot|to.{0,2}lov|плат[её]ж|payment|kvitan|квитан|\bid\b|№|номер|raqam", re.I)
OTHER_NUMBER = re.compile(r"[ck]ard|kart|карт|\binn\b|\bинн\b|stir|стир|terminal|терминал|merchant|мерчант|telefon|телефон|phone|hisob|сч[её]т|mfo|мфо", re.I)
NUMBER = re.compile(r"(?<![\w*•])(?=(?:[a-z-]*\d){6})[\da-z-]{6,40}(?![\w*•])", re.I)

# One of these is on any receipt, even if most of it is misread, and on hardly any other picture.
OF_PAYMENT = re.compile(
    r"o.{0,2}tkaz|to.{0,2}lov|to.{0,2}landi|summa|komis|kvitan|tran[sz]a[kc]|\bchek|\bkarta|muvaffaq|qabul qil"
    r"|сумма|перев[её][дл]|плат[её]ж|опла[тч]|комис|квитан|транзак|\bчек|\bкарт[аыуе]|успешн|получател|отправител"
    r"|payment|paid|transfer|transact|receipt|amount|commis|\bcard|success|recipient"
    r"|click|payme|uzum|humo|uzcard|visa|mastercard|\bbank|\bбанк|[*•]{2,} ?\d{4}(?!\d)|(?<!\d)\d{4} ?\d{0,4}[*•]{2,}", re.I)

# What any receipt in Uzbek or English says, so that its other words have been read as well.
IN_LATIN = re.compile(r"tkaz|muvaffaq|amalga osh|to.{0,2}lov|qabul qil|success|paid|payment|transfer", re.I)

HIDDEN_CARD = re.compile(r"[*•]{2,} ?\d{4}(?!\d)|(?<!\d)\d{4} ?\d{0,4}[*•]{2,}")

ALIKE = str.maketrans("АВЕКМНОРСТУХІ$", "ABEKMHOPCTYXIS")  # Cyrillic letters that Latin ones are taken for


def today():
    return datetime.now(TASHKENT).date()


def around_today():
    """A day either way, as some pay from far away."""
    return [today() + timedelta(days=n) for n in (0, -1, 1)]


def lines_of(text):
    lines = [re.sub(r"\s+", " ", line).strip() for line in text.replace("\u00a0", " ").splitlines()]
    return [line for line in lines if line]


def read_well(text, price, card, holder):
    """Whether there is no need to read it once more, in Russian too."""
    return bool(IN_LATIN.search(text)) and is_receipt(text, price, card, holder) and bool(doubts_and_marks(text, price, card, holder)[1])


def is_receipt(text, price, card, holder):
    """Whether it has enough of what receipts have: some of that may be misread, and not every bank writes all of it.

    The sum, the card and the day need not be the right ones."""
    _, marks = doubts_and_marks(text, price, card, holder)
    lines, done = lines_of(text), bool(DONE.search(text))
    signs = [
        bool(OF_PAYMENT.search(text)),
        done,
        any(is_money or n == price for n, is_money in amounts(lines)),
        any(True for line in lines for _ in dates(line)) or any(not m.startswith("#") for m in marks),
        any(m.startswith("#") for m in marks),
        bool(HIDDEN_CARD.search(text)) or has_card(lines, card, price) or has_name(text, holder),
    ]
    return sum(signs) >= (3 if done else 4) and not is_ours(text)


def is_ours(text):
    """Whether it shows the app or the chat with the bot, where one is asked to pay."""
    return bool(OURS.search(text)) and not DONE.search(text)


def not_paid(text):
    """Whether it says that the payment did not go through, and nothing to the contrary."""
    return bool(NOT_DONE.search(text)) and not DONE.search(text)


def mark_of(text):
    """Tells a receipt from others if neither its number nor its time can be read: the same file reads the same."""
    return "=" + hashlib.sha256(re.sub(r"\W", "", text).encode()).hexdigest()[:32]


def may_be_receipt(text, price, card, holder):
    """Whether anything on it speaks of a payment. If not, it is some other picture."""
    if is_ours(text):
        return False
    lines = lines_of(text)
    return bool(OF_PAYMENT.search(text) or has_card(lines, card, price) or has_name(text, holder)
                or any(is_money or n == price for n, is_money in amounts(lines)))


def doubts_and_marks(text, price, card, holder):
    """(what does not fit this payment, for the admin to read; what tells this receipt from others)."""
    lines = lines_of(text)
    if sum(c.isalnum() for c in text) < 20:
        return ["chekni o‘qib bo‘lmadi"], []
    days, marks, doubts, rest = [], [], [], []
    for i, line in enumerate(lines):
        for day, found in dates(line):
            days.append(day)
            line = line.replace(found, " ")
            if time := TIME.search(line) or TIME.fullmatch((lines[i + 1:] or [""])[0]):
                marks.append(f"{day} {int(time[1]):02}:{time[2]}")
        rest.append(re.sub(r"\s+", " ", TIME.sub(" ", line)).strip())
    if not set(days) & set(around_today()):
        for line in lines:  # today's number with something like a month; if that month was made out elsewhere, it is an old receipt
            if (match := SOME_DAY.match(line)) and int(match["d"]) not in [d.day for d in days] and (
                    day := next((d for d in around_today() if d.day == int(match["d"])), None)):
                days.append(day)
                time = TIME.search(line)
                marks.append(f"{day} {int(time[1]):02}:{time[2]}")
    marks += [f"#{n}" for n in numbers(rest)]

    if NOT_DONE.search(text):
        doubts.append("to‘lov tugallanmagan yoki bekor qilingan bo‘lishi mumkin")
    paid = amounts(rest)
    if price not in [n for n, _ in paid]:
        named = sorted({n for n, is_money in paid if is_money and n})
        doubts.append(f"{money(price)} topilmadi" + (f", chekda {', '.join(money(n) for n in named[:3])} bor" if named else ""))
    if not (has_card(rest, card, price) or has_name(text, holder)):
        doubts.append(f"karta ({card_text(card)[-4:]}) ham, {holder} ismi ham topilmadi")
    if not days:
        doubts.append("sanasi topilmadi")
    elif not set(days) & set(around_today()):
        doubts.append(f"sanasi eski yoki noto‘g‘ri: {max(days):%d.%m.%Y}")
    if not marks:
        doubts.append("tranzaksiya raqami ham, vaqti ham topilmadi")
    return doubts, list(dict.fromkeys(marks))


def dates(line):
    """Pairs of a date and the way it is written."""
    line = ONE.sub("1", line)
    for pattern in DATES:
        for match in pattern.finditer(line):
            month = match["m"]
            if not month.isdigit():
                month = next(i for i, names in enumerate(MONTHS, 1) if re.match(names, month, re.I))
            year = int(match["y"] or today().year)
            try:
                day = date(year + 2000 if year < 100 else year, int(month), int(match["d"]))
            except ValueError:
                continue
            if not match["y"] and day > today() + timedelta(days=1):
                day = day.replace(year=day.year - 1) if (day.month, day.day) != (2, 29) else day
            yield day, match[0]
            line = line.replace(match[0], " " * len(match[0]))


def value_lines(lines, label):
    """Indexes of the lines so labelled, or if only the label is there, of the lines below them."""
    for i, line in enumerate(lines):
        if label.search(line):
            yield i if re.search(r"\d", line) else i + 1


def amounts(lines):
    """Pairs of a number and whether it is said to be money."""
    others = set(value_lines(lines, NOT_THE_SUM))
    return [(int(re.sub(r"\D", "", m[1])), bool(CURRENCY.match(line, m.end())))
            for i, line in enumerate(lines) if i not in others for m in AMOUNT.finditer(line)]


def numbers(lines):
    """The numbers that payments are known by."""
    others = set(value_lines(lines, OTHER_NUMBER))
    for i in value_lines(lines, NUMBERED):
        if i not in others and i < len(lines):
            for match in NUMBER.finditer(lines[i]):
                number = match[0].replace("-", "").upper()
                if not re.fullmatch(r"998\d{9}|\d{16}", number):  # a telephone or a card
                    yield number


def has_card(lines, card, price):
    end = card[-4:]
    return end != str(price) and any(re.search(rf"(?<!\d){end}(?!\d)", line) for line in lines)


def has_name(text, holder):
    """Whether two of the holder's names are there, or one and the first letter of another; one alone is too common."""
    def plain(s):
        return re.sub("['’‘`ʻʼ]", "", s).upper().translate(ALIKE)
    names, said = set(re.findall(r"[^\W\d_]{3,}", plain(holder))), plain(text)
    return len(names & set(re.findall(r"[^\W\d_]{3,}", said))) >= 2 or any(
        re.search(rf"(?<!\w){one} {{1,3}}{other[0]}(?!\w)|(?<!\w){other[0]}(?:\. {{0,3}}| {{1,3}}){one}(?!\w)", said) for one in names for other in names - {one})
