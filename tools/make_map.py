"""Turns the photograph of tools/godot/draw_map.tscn (/tmp/map_raw.png) into the paper map ui/map.jpg.
    python3 tools/make_map.py [mountain]"""
import re
import sys
from PIL import Image, ImageOps, ImageEnhance, ImageDraw, ImageFilter
import numpy as np
S = 4
M = "mountain" in sys.argv
im = Image.open("/tmp/map_raw_mountain.png" if M else "/tmp/map_raw.png").convert("RGB").resize((221 * S, 261 * S), Image.LANCZOS)
g = np.asarray(ImageEnhance.Contrast(ImageOps.grayscale(im)).enhance(1.2)).astype(float) / 255
c = np.asarray(im).astype(float) / 255
rng = np.random.default_rng(1)
n = np.asarray(Image.fromarray((rng.random((60, 51)) * 255).astype("uint8")).resize(im.size, Image.BICUBIC)).astype(float) / 255
paper, ink = np.array([0.93, 0.84, 0.65]), np.array([0.20, 0.13, 0.07])
k = (0.16 + 0.98 * g)[..., None]
out = (ink * (1 - k) + paper * k) * 0.74 + c * 0.26
# Roads as a mapmaker would draw them: pale, with a thin dark edge.
src = open("tools/godot/bake_mountain.gd" if M else "tools/godot/bake_world.gd").read()
road, edge = Image.new("L", im.size, 0), Image.new("L", im.size, 0)
for name, w in ((("MULE", 8), ("UPROAD", 8), ("FALLS", 4), ("LEDGE", 4), ("BEYOND", 5)) if M else (("ROAD", 17), ("TRACK", 9), ("TRAIL", 5), ("TRAIL_CAVE", 5))):
    p = [tuple(map(float, a.split(","))) for a in re.findall(r"Vector2\(([^)]*)\)", re.search(rf"const {name} := \[(.*?)\]\n", src).group(1))]
    p = [((x + 110) * S, (z + 130) * S) for x, z in p]
    for img, extra in ((edge, 4), (road, 0)):
        d = ImageDraw.Draw(img)
        d.line(p, fill=255, width=w + extra, joint="curve")
road = np.asarray(road.filter(ImageFilter.GaussianBlur(1.2))).astype(float)[..., None] / 255
edge = np.asarray(edge.filter(ImageFilter.GaussianBlur(1.2))).astype(float)[..., None] / 255
out = out * (1 - edge * 0.45) + np.array([0.30, 0.20, 0.11]) * edge * 0.45
out = out * (1 - road * 0.62) + np.array([0.95, 0.87, 0.68]) * road * 0.62
y, x = np.mgrid[0:im.size[1], 0:im.size[0]]
e = np.minimum(np.minimum(x, im.size[0] - 1 - x) / 60, np.minimum(y, im.size[1] - 1 - y) / 60).clip(0, 1)
out *= (0.74 + 0.26 * e)[..., None] * (0.93 + 0.1 * n)[..., None]
Image.fromarray((out.clip(0, 1) * 255).astype("uint8")).save("ui/map_mountain.jpg" if M else "ui/map.jpg", quality=86)
