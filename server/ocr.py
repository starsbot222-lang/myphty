"""Reads the text off a receipt, a picture or a PDF. Nothing leaves the server.

This file is also a program, started anew for each receipt. What people send may
be broken, or meant to break things, and there it does little harm: that process
is given no secrets, can be stopped, and hands its memory back when it is done.
"""
import asyncio
import io
import os
import sys
from pathlib import Path

PATIENCE = 90  # seconds; a free server has a tenth of a processor
WIDTH, TALLEST = 1400, 4200  # pixels that a receipt is brought to, as letters are read best at a certain size
MAX_PIXELS = 16_000_000  # unpacked, they have to fit into memory


async def read_text(data):
    """What is written on it, "" if nothing is, or None if that cannot be told."""
    env = {k: os.environ[k] for k in ("PATH", "LD_LIBRARY_PATH", "SYSTEMROOT") if k in os.environ}
    process = await asyncio.create_subprocess_exec(
        sys.executable, __file__, env={**env, "PYTHONUTF8": "1", "OMP_THREAD_LIMIT": "1"},
        stdin=asyncio.subprocess.PIPE, stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.PIPE)
    try:
        text, trouble = await asyncio.wait_for(process.communicate(data), PATIENCE)
    except TimeoutError:
        print("receipt not read: it took too long", flush=True)
        return None
    finally:
        if process.returncode is None:
            process.kill()
            await process.wait()
    if process.returncode:
        print("receipt not read:", (trouble.decode(errors="replace").strip().splitlines() or [process.returncode])[-1], flush=True)
        return None
    return text.decode()


def picture(data):
    from PIL import Image, ImageOps, ImageStat

    if data[:5] == b"%PDF-":
        import pypdfium2
        page = pypdfium2.PdfDocument(data)[0]
        image = page.render(scale=min(WIDTH / page.get_width(), TALLEST / page.get_height()), grayscale=True).to_pil()
    else:
        image = Image.open(io.BytesIO(data), formats=["JPEG", "PNG", "WEBP"])
        image.draft("L", (WIDTH, WIDTH))  # large photos are not even unpacked in full
        if image.width * image.height > MAX_PIXELS:
            raise ValueError("too large")
        image = ImageOps.exif_transpose(image)
        if image.has_transparency_data:
            image = Image.alpha_composite(Image.new("RGBA", image.size, "white"), image.convert("RGBA"))
    image = ImageOps.grayscale(image)
    if ImageStat.Stat(image).mean[0] < 110:  # light letters on a dark screen
        image = ImageOps.invert(image)
    scale = min(WIDTH / image.width, TALLEST / image.height)
    return image.resize((max(1, round(image.width * scale)), max(1, round(image.height * scale))), Image.Resampling.LANCZOS)


def main():
    import tesserocr

    if hasattr(os, "nice"):
        os.nice(10)  # the website goes first
    image = picture(sys.stdin.buffer.read())
    with tesserocr.PyTessBaseAPI(path=str(Path(__file__).with_name("tessdata")), lang="eng+rus", psm=tesserocr.PSM.SINGLE_COLUMN) as reader:
        reader.SetImage(image)
        sys.stdout.write(reader.GetUTF8Text())


if __name__ == "__main__":
    main()
