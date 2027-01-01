"""Makes the pictures in assets/stories/ of the live scenes, by which one chooses these stories.
Run it when their scenes look different. Needs Chrome, Playwright and Pillow."""
import io
import pathlib

from PIL import Image
from playwright.sync_api import sync_playwright

ROOT = pathlib.Path(__file__).resolve().parent.parent
DRAW = """async ([scene, turned, t]) => {
    document.body.replaceChildren();
    const s = new lovePlaces[scene].Scene({ name: ' ', glow: [.77, .04, .37], deep: [.42, .01, .22], dark: [.12, 0, .06], word: [1, .18, .37], pale: [1, .76, .84] });
    document.body.appendChild(s.canvas);
    for (const _ of s.steps());
    s.turned = turned;
    await new Promise(done => requestAnimationFrame(() => { s.draw(t, 9.3); requestAnimationFrame(done); }));
}"""

with sync_playwright() as p:
    browser = p.chromium.launch(channel="chrome", args=["--enable-gpu"])
    page = browser.new_page(viewport={"width": 390, "height": 780}, device_scale_factor=2)
    page.set_content("<style>body { margin: 0 }</style>")
    for file in "paris", "seasons", "sands", "knight", "yours", "thread":
        page.add_script_tag(path=ROOT / f"web/{file}.js")
    for scene, turned, t, box in ("paris", 0.5, -1, (0, 300, 780, 885)), ("seasons", 2, 9, (30, 380, 750, 920)), ("sands", 0, -1, (30, 480, 750, 1020)), ("knight", 0, -1, (0, 600, 780, 1185)), ("yours", 0, 17, (0, 385, 780, 970)), ("thread", 0, 24, (0, 420, 780, 1005)):
        page.evaluate(DRAW, [scene, turned, t])
        image = Image.open(io.BytesIO(page.screenshot())).convert("RGB")
        image.crop(box).resize((520, 390), Image.LANCZOS).save(ROOT / f"assets/stories/{scene}.webp", quality=76, method=6)
    browser.close()
