"""Reads receipts for real, and compares what they say with what had to be paid."""
import io
import sys
from datetime import date
from pathlib import Path

import pytest
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import receipt  # noqa: E402
from ocr import read_text  # noqa: E402

CARD, HOLDER = "8600123456789012", "Aliyev Vali"
GOOD = """12:47 4G 78%
O'tkazma muvaffaqiyatli
5 000 so'm
Komissiya 50 so'm
Kimdan 8600 49** **** 7781
Kimga 8600 12** **** 9012
Sana 01.01.2027 12:45:31
Tranzaksiya raqami 2841059377
"""


@pytest.fixture(autouse=True)
def new_year(monkeypatch):
    monkeypatch.setattr(receipt, "today", lambda: date(2027, 1, 1))


def judge(text, price=5000):
    return receipt.doubts_and_marks(text, price, CARD, HOLDER)


def test_a_faultless_receipt():
    assert judge(GOOD) == ([], ["2027-01-01 12:45", "#2841059377"])
    russian = "Перевод выполнен\n5 000,00 сум\nКомиссия\n50 сум\nПолучатель\nVALI ALIYEV\nДата операции\n1 января 2027 г.\n12:45\nID платежа\n3390157742\nИНН\n300123456\n"
    assert judge(russian) == ([], ["2027-01-01 12:45", "#3390157742"])


def test_a_receipt_without_a_number():
    text = "10:30 22 %\n1 января 2027, 10:30\nUS\nВы перевели\n5 000 сум.\nVali A.\nна карту *9012\nКомиссия\n55 сум.\nКатегория\nПеревод\nБесплатные\nпереводы\n"
    assert judge(text) == ([], ["2027-01-01 10:30"])


@pytest.mark.parametrize("written, price", [
    ("5 000 so'm", 5000), ("5000 сум", 5000), ("5,000.00 UZS", 5000), ("-5 000,00 so‘m", 5000), ("5.000 sum", 5000), ("15 000 so'm", 15000),
    ("1 250 000 so'm", 1250000), ("Jami 5\u00a0000so'm", 5000),
])
def test_ways_to_write_a_sum(written, price):
    text = GOOD.replace("5 000 so'm", written)
    assert judge(text, price)[0] == []
    for other in {500, 5000, 15000, 250000} - {price}:
        assert "topilmadi" in judge(text, other)[0][0]


@pytest.mark.parametrize("written", ["Qoldiq 5 000 so'm", "Balans\n5 000 so'm", "Komissiya: 5 000 so'm", "1 000 so'm", "50 000 so'm", "5 000 000 so'm", "500 so'm", ""])
def test_what_is_not_the_sum(written):
    [doubt] = judge(GOOD.replace("5 000 so'm", written))[0]
    assert doubt.startswith("5 000 so‘m topilmadi")


@pytest.mark.parametrize("written", [
    "Tyan 12:45", "l yan 12:45",  # as badly read as it is
    "01.01.2027 12:45", "01.01.27 12:45", "2027-01-01 12:45:31", "1 yanvar 2027, 12:45", "1-yanvar 12:45", "01 янв. 2027 12:45", "Jan 1, 2027 12:45", "12:45 01/01/2027"])
def test_ways_to_write_a_date(written):
    text = GOOD.replace("01.01.2027 12:45:31", written)
    assert judge(text) == ([], ["2027-01-01 12:45", "#2841059377"])


def test_a_month_that_cannot_be_made_out():
    def with_line(line):
        return judge(GOOD.replace("Sana 01.01.2027 12:45:31", line).replace("Tranzaksiya raqami 2841059377", ""))
    for line in "1 уап 12:45", "1 уэл 12:45", "4 yan 12:45\n1 уэл 12:45", "| 1 yen. 12:45":
        doubts, marks = with_line(line)
        assert not doubts and "2027-01-01 12:45" in marks, line
    assert with_line("31 дэк 23:59") == ([], ["2026-12-31 23:59"])
    # Another day, or a month that another reading has made out.
    assert with_line("7 уэл 12:45")[0][0] == "sanasi topilmadi"
    assert "01.02.2026" in with_line("1 fev 12:45\n1 фэв 12:45")[0][0]


@pytest.mark.parametrize("written, doubt", [
    ("31.12.2026 23:59", None), ("31 dekabr 23:59", None), ("02.01.2027 03:10", None), ("30.12.2026 12:45", "30.12.2026"), ("01.01.2026 12:45", "01.01.2026"),
    ("2 fevral 12:45", "02.02.2026"), ("1 iyn 12:45", "01.06.2026"), ("14 iyl 12:45", "14.07.2026"), ("45.13.2027", "sanasi topilmadi"), ("", "sanasi topilmadi")])
def test_only_fresh_receipts(written, doubt):
    doubts, _ = judge(GOOD.replace("01.01.2027 12:45:31", written))
    assert len(doubts) == 1 and doubt in doubts[0] if doubt else not doubts


def test_whose_card():
    card = "Kimga 8600 12** **** 9012"
    for fine in "860012******9012", "*9012", "Qabul qiluvchi: VALI ALIYEV", "Aliyev Vali Karimovich", "АLIYEV VАLI", "VALI A.", "Vali A", "A. Vali":  # some letters are Cyrillic
        assert judge(GOOD.replace(card, fine))[0] == []
    for wrong in "8600 12** **** 9013", "Kimga VALI KARIMOV", "VALI K.", "VALI", "A. VALIYEV", "Kimga 90125", "":
        [doubt] = judge(GOOD.replace(card, wrong))[0]
        assert "9012" in doubt and HOLDER in doubt


def test_payments_that_did_not_go_through():
    for bad in "O'tkazma muvaffaqiyatsiz", "Bekor qilindi", "O'tkazma amalga oshmadi", "To'lov amalga oshirilmadi", "To'lanmagan", "Платеж отклонен", "В обработке", "Payment failed":
        [doubt] = judge(GOOD.replace("O'tkazma muvaffaqiyatli", bad))[0]
        assert "tugallanmagan" in doubt


def test_what_tells_receipts_apart():
    # Neither the clock of the telephone nor numbers that many receipts share.
    assert judge(GOOD.replace("01.01.2027 12:45:31", "01.01.2027").replace("2841059377", ""))[1] == []
    shared = GOOD + "Terminal ID 98012345\nSTIR 300123456\nTelefon raqami +998901234567\nKarta raqami 8600123456789012\n"
    assert judge(shared) == judge(GOOD)
    assert judge("")[0] == judge("12:45")[0] == ["chekni o‘qib bo‘lmadi"]


def test_when_one_reading_is_enough():
    russian = "Перевод выполнен\n5 000 сум\n"
    assert receipt.read_well(GOOD, []) and not receipt.read_well(GOOD, ["x"]) and not receipt.read_well(russian, [])


def drawn(ink, paper, width=1080, text=GOOD):
    image = Image.new("RGB", (1080, 1500), paper)
    for i, line in enumerate(text.splitlines()):
        ImageDraw.Draw(image).text((60, 60 + i * 130), line, ink, ImageFont.load_default(44))
    return image.resize((width, 1500 * width // 1080))


def packed(image, kind):
    out = io.BytesIO()
    image.save(out, kind)
    return out.getvalue()


@pytest.mark.parametrize("look", ["light PNG", "dark and small JPEG", "PDF", "transparent WEBP"])
async def test_reading(look):
    data = {"light PNG": lambda: packed(drawn("black", "white"), "PNG"),
            "dark and small JPEG": lambda: packed(drawn("white", "#14161c", 576), "JPEG"),
            "PDF": lambda: packed(drawn("black", "white"), "PDF"),
            "transparent WEBP": lambda: packed(ink_alone(), "WEBP")}[look]()
    assert judge(await read_text(data)) == ([], ["2027-01-01 12:45", "#2841059377"])


async def test_reading_russian():
    # The quick reading knows Latin letters only, but must not take a refusal for a payment.
    text = "Платеж отклонен\n5 000 сум\n9012\n01.01.2027 12:45\nALIYEV VALI\n"
    data = packed(written(text), "PNG")
    assert not receipt.read_well(await read_text(data), [])
    assert "tugallanmagan" in judge(await read_text(data, "thorough"))[0][0]


def written(text):
    fonts = [f for f in ("arial.ttf", "DejaVuSans.ttf") if _there(f)]
    if not fonts:
        pytest.skip("no font with Russian letters")
    image = Image.new("RGB", (1080, 1000), "white")
    for i, line in enumerate(text.splitlines()):
        ImageDraw.Draw(image).text((60, 60 + i * 130), line, "black", ImageFont.truetype(fonts[0], 44))
    return image


def _there(font):
    try:
        return bool(ImageFont.truetype(font, 10))
    except OSError:
        return False


def ink_alone():
    image = drawn("black", "white")
    alpha = image.convert("L").point(lambda v: 255 - v)
    image.putalpha(alpha)
    return image


@pytest.mark.parametrize("data", [b"\x89PNG\r\n\x1a\n" + b"0" * 50, b"%PDF-1.4 nothing", b"RIFF0000WEBP", b"", "huge"])
async def test_what_cannot_be_read(data):
    assert await read_text(packed(Image.new("1", (9000, 9000)), "PNG") if data == "huge" else data) is None


async def test_reading_takes_no_longer_than_it_may(monkeypatch):
    monkeypatch.setattr("ocr.PATIENCE", .05)
    assert await read_text(packed(drawn("black", "white"), "PNG")) is None


def may_be(text, price=5000):
    return receipt.may_be_receipt(text, price, CARD, HOLDER)


def test_receipts_are_known_even_if_most_is_misread():
    for line in GOOD.splitlines()[1:6]:
        assert may_be("~~ |, x3\n" + line), line
    for line in ("Платеж выполнен", "Получатель", "ALIYEV VALI", "*9012", "5000", "12 500 сум", "Payment successful", "Payme", "Chek №", "To`lov", "Оплачено"):
        assert may_be(line), line


def test_other_pictures_are_no_receipts():
    for text in ("", "AS cave myliv Es cevi mi iam ТР amo A meta люблю love'you © — Обчам те",
                 "Salom, qalaysan? Ertaga soat 18:30 da ko‘rishamiz\n01.01.2027\n+998 90 123 45 67",
                 "Привет! Завтра в 18:30 у метро, хорошо?", "iPhone 15 128 GB\n2027", "bred ыы en. HR, Sen i; a AN ja fy Hing AE, mo ane: be fet"):
        assert not may_be(text), text


async def test_reading_a_picture_without_words():
    picture = Image.effect_noise((900, 1200), 90).filter(ImageFilter.GaussianBlur(2))
    for look in picture, Image.new("RGB", (800, 800), "#c08a6a"):
        text = await read_text(packed(look, "JPEG"))
        assert text is not None and not may_be(text), text
