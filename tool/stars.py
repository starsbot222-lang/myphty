"""Writes lib/love/star_data.dart: the stars one can see from Uzbekistan, and the
lines of the constellations. Takes the folder with stars.6.json and
constellations.lines.json from https://github.com/ofrohn/d3-celestial/tree/master/data
(BSD licence, see tool/stars.LICENSE)."""
import base64, json, pathlib, struct, sys

SOUTH = -50  # what is further south never rises there
FAINTEST = 4.8

folder = pathlib.Path(sys.argv[1])
features = lambda name: json.loads((folder / name).read_text("utf-8"))["features"]


def place(at):
    return struct.pack(">HH", round(at[0] % 360 / 360 * 65536) % 65536, round((at[1] + 90) / 180 * 65535))


lines, corners = b"", set()
for f in features("constellations.lines.json"):
    rank = int(f["properties"]["rank"])
    if rank > 2:
        continue  # faint ones, which nobody would miss
    for line in f["geometry"]["coordinates"]:
        if min(at[1] for at in line) < SOUTH:
            continue
        assert len(line) < 64
        lines += bytes([rank << 6 | len(line)]) + b"".join(map(place, line))
        corners |= set(map(tuple, line))

stars = []
for f in features("stars.6.json"):
    at, mag = tuple(f["geometry"]["coordinates"]), f["properties"]["mag"]
    if at[1] > SOUTH and (mag <= FAINTEST or at in corners):
        stars.append((mag, at, float(f["properties"]["bv"] or 0.5)))
stars.sort()
byte = lambda v: max(0, min(255, round(v)))
sky = b"".join(place(at) + bytes([byte((mag + 2) * 30), byte((hue + 0.5) * 100)]) for mag, at, hue in stars)

literal = lambda data: "\n".join(f"    '{text[i:i + 150]}'" for text in [base64.b64encode(data).decode()] for i in range(0, len(text), 150))
(pathlib.Path(__file__).parent.parent / "lib/love/star_data.dart").write_text(f"""// Made by tool/stars.py from d3-celestial, (c) 2015 Olaf Frohn, BSD licence.

/// {len(stars)} stars, the brightest first. Each is its right ascension and declination,
/// two bytes each, then its magnitude and its colour.
const starData =
{literal(sky)};

/// The lines of the constellations: how many corners and, in the upper two bits,
/// how well known it is (1 or 2), then the corners, placed like the stars.
const lineData =
{literal(lines)};
""", "utf-8", newline="\n")
print(len(stars), "stars,", len(lines), "bytes of lines")
