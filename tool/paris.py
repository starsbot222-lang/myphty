"""Makes assets/stories/paris.webp, by which one chooses the story in Paris. Run it
when its snow globe looks different. Needs Chrome, Playwright and Pillow."""
import io
import pathlib

from PIL import Image
from playwright.sync_api import sync_playwright

ROOT = pathlib.Path(__file__).resolve().parent.parent
DRAW = """async () => {
    const s = new loveParisDebug.Scene({ name: ' ', deep: [.42, .01, .22], dark: [.12, 0, .06], word: [1, .18, .37], pale: [1, .76, .84] });
    document.body.appendChild(s.canvas);
    for (const _ of s.steps());
    s.turned = 0.5;
    await new Promise(done => requestAnimationFrame(() => { s.draw(-1, 9.3); requestAnimationFrame(done); }));
}"""

with sync_playwright() as p:
    browser = p.chromium.launch(channel="chrome", args=["--enable-gpu"])
    page = browser.new_page(viewport={"width": 390, "height": 780}, device_scale_factor=2)
    page.set_content("<style>body { margin: 0 }</style>")
    page.add_script_tag(path=ROOT / "web/paris.js")
    page.evaluate(DRAW)
    image = Image.open(io.BytesIO(page.screenshot())).convert("RGB")
    browser.close()
image.crop((0, 300, 780, 885)).resize((520, 390), Image.LANCZOS).save(ROOT / "assets/stories/paris.webp", quality=76, method=6)
