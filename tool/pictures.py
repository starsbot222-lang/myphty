"""Makes assets/flowers/ anew: a picture of every ready-made bouquet, and one
sheet with all kinds of flowers. Needs Flutter and Pillow:

    python tool/pictures.py

With "stories" after it, it makes assets/stories/ instead: a picture of each of
the first two love stories. The one of Paris is made by tool/scenes.py.
"""
import os
import pathlib
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
FROM, TO = ROOT / "build/pictures", ROOT / "assets/flowers"
PARTS, SCALE, COLUMNS, KIND = 4, 3, 6, 150


def bright(image):
    """Small words cover little of a small picture, which makes it look faint.
    The glow behind them, fainter still, would only leave rings."""
    r, g, b, a = image.split()
    return Image.merge("RGBA", (r, g, b, a.point(lambda v: min(255, int(max(0, v - 40) * 1.85)))))


def cut(name, box, size):
    image = Image.open(FROM / f"{name}.png").convert("RGBA").crop([round(v * SCALE) for v in box])
    return bright(image.resize(size, Image.LANCZOS))


def save(image, name, quality):
    image.save(TO / f"{name}.webp", quality=quality, alpha_quality=40, method=4)


def draw():
    runs = []
    for part in range(PARTS):
        runs.append(subprocess.Popen(["flutter", "test", "--no-pub", "tool/pictures_test.dart"], cwd=ROOT, shell=os.name == "nt",
                                     env={**os.environ, "PART": str(part), "PARTS": str(PARTS)}))
        time.sleep(6)  # they prepare the same folder, one after another
    assert not any([run.wait() for run in runs])


def main():
    TO.mkdir(parents=True, exist_ok=True)
    count = sum(p.stem.isdigit() for p in FROM.glob("*.png"))
    kinds = len(list(FROM.glob("kind*.png")))
    sheet = Image.new("RGBA", (COLUMNS * KIND, -(-kinds // COLUMNS) * KIND))
    with ThreadPoolExecutor(6) as pool:
        list(pool.map(lambda i: save(cut(str(i), (0, 78, 390, 560), (300, 370)), i, 60), range(1, count + 1)))
        for i, one in enumerate(pool.map(lambda i: cut(f"kind{i}", (33, 74, 357, 398), (KIND, KIND)), range(kinds))):
            sheet.paste(one, (i % COLUMNS * KIND, i // COLUMNS * KIND))
    save(sheet, "kinds", 62)


def stories():
    subprocess.run(["flutter", "test", "--no-pub", "tool/stories_test.dart"], cwd=ROOT, shell=os.name == "nt", check=True)
    to = ROOT / "assets/stories"
    to.mkdir(parents=True, exist_ok=True)
    for name, top, back in ("letter", 198, "#2c0018"), ("space", 182, "#0b0309"):
        image = Image.open(FROM / f"story-{name}.png").convert("RGBA").crop([round(v * SCALE) for v in (0, top, 390, top + 292.5)])
        whole = Image.new("RGBA", image.size, back)
        whole.alpha_composite(image)
        whole.convert("RGB").resize((520, 390), Image.LANCZOS).save(to / f"{name}.webp", quality=72, method=6)


if __name__ == "__main__":
    if "stories" in sys.argv:
        stories()
    else:
        draw()
        main()
