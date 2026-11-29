"""Rebuild the original seamless albedo tiles. Offline only: python + Pillow."""
from math import cos, sin, tau
from pathlib import Path
from random import Random
from PIL import Image

out = Path(__file__).resolve().parents[1] / 'assets' / 'surfaces'
out.mkdir(exist_ok=True)
n = 128
rng = Random(414)
tiles = {name: Image.new('RGB', (n, n)) for name in ('schist', 'ash', 'wool')}
for y in range(n):
    for x in range(n):
        u, v = x * tau / n, y * tau / n
        fold = 2 * v + u + .48 * sin(2 * u) + .24 * sin(v - u)
        vein = max(0, cos(4 * fold)) ** 12
        fault = sin(3*u+v + 1.2*cos(u-2*v)) + .48*sin(4*v+3*u) + .26*sin(9*u-5*v)
        shale = 201 + 8 * sin(fold) + 9 * fault + 14 * vein * max(0, sin(v-u)) + rng.uniform(-8, 8)
        grain = 214 + 13 * sin(6*u + .8*sin(v)) - 37 * max(0, cos(13*u + sin(v))) ** 8
        yarn = 227 + 9 * sin(16*u) + 8 * cos(16*v) + 7 * cos(8*(u-v)) + rng.uniform(-3, 3)
        for name, values in [('schist', (shale, shale+2, shale+3)), ('ash', (grain+6, grain, grain-9)),
                             ('wool', (yarn, yarn, yarn))]:
            tiles[name].putpixel((x, y), tuple(int(max(0, min(255, c))) for c in values))
for name, image in tiles.items():
    image.save(out / f'{name}.png')
