"""Writes lib/love/land_data.dart: where there is land on the earth, as a small map.
Takes ne_110m_land.geojson from https://www.naturalearthdata.com (public domain).
Needs Pillow."""
import base64, json, pathlib, sys
from PIL import Image, ImageDraw

WIDE, HIGH, FINE = 256, 128, 4
image = Image.new("L", (WIDE * FINE, HIGH * FINE))
draw = ImageDraw.Draw(image)
for f in json.loads(pathlib.Path(sys.argv[1]).read_text("utf-8"))["features"]:
    shape = f["geometry"]
    for polygon in [shape["coordinates"]] if shape["type"] == "Polygon" else shape["coordinates"]:
        for i, ring in enumerate(polygon):
            draw.polygon([((x + 180) / 360 * WIDE * FINE, (90 - y) / 180 * HIGH * FINE) for x, y, *_ in ring], fill=0 if i else 255)
land = image.resize((WIDE, HIGH), Image.BOX).point(lambda v: 255 if v > 110 else 0).convert("1")
text = base64.b64encode(land.tobytes()).decode()
rows = "\n".join(f"    '{text[i:i + 150]}'" for i in range(0, len(text), 150))
(pathlib.Path(__file__).parent.parent / "lib/love/land_data.dart").write_text(f"""// Made by tool/land.py from Natural Earth, public domain.

/// A map {WIDE} wide and {HIGH} high, from the north pole down and from 180 degrees west
/// on: a bit for each place, set where there is land.
const landData =
{rows};
""", "utf-8", newline="\n")
