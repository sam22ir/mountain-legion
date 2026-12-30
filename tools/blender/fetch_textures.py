"""Fetches CC0 surfaces from Poly Haven as small JPEGs: colour, and a normal map where it shows."""
import io
import json
import math
import os
import sys
import urllib.request
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CACHE = os.environ.get("CACHE", "/home/claude/dl/ph")
OUT = os.path.join(ROOT, "art", "surfaces")
os.makedirs(OUT, exist_ok=True)

# poly haven id: (our name, side, with normal map)
SURFACES = {
    "dry_ground_rocks": ("dirt", 512, True),
    "rock_boulder_dry": ("cliff", 1024, True),
    "old_stone_wall": ("stone_wall", 1024, True),
    "rock_05": ("rock", 512, True),
    "rough_plaster_broken": ("plaster", 512, True),
    "green_metal_rust": ("paint", 512, True),
    "rusty_corrugated_iron": ("tin", 512, True),
    "clay_plaster": ("clay", 512, True),
    "weathered_brown_planks": ("planks", 512, True),
    "knotted_pine_bark": ("bark", 512, True),
    "clay_roof_tiles_02": ("tiles", 512, True),
    "concrete_floor_worn_001": ("concrete", 512, True),
}


def get(url):
    path = os.path.join(CACHE, "tex", url.rsplit("/", 1)[1])
    if not os.path.exists(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        req = urllib.request.Request(url, headers={"User-Agent": "mountain-legion-build"})
        data = urllib.request.urlopen(req, timeout=120).read()
        open(path, "wb").write(data)
    return Image.open(path).convert("RGB")


def files(pid):
    req = urllib.request.Request("https://api.polyhaven.com/files/" + pid, headers={"User-Agent": "mountain-legion-build"})
    return json.load(urllib.request.urlopen(req, timeout=60))


# Photographs too strong in colour for the valley: how much of the colour stays, and what they are multiplied with.
CALM = {"stone_wall": (0.62, (1.12, 1.08, 1.02)), "rock": (0.40, (1.25, 1.21, 1.14)), "plaster": (0.45, (1.35, 1.31, 1.22)), "paint": (0.75, (1.12, 1.08, 0.86)), "tin": (0.30, (1.5, 1.45, 1.4))}


def calm(im, name):
    if name not in CALM:
        return im
    import numpy as np
    keep, tint = CALM[name]
    a = np.asarray(im).astype(np.float32)
    g = (a @ np.array([0.3, 0.59, 0.11]))[..., None]
    return Image.fromarray(np.clip((g + (a - g) * keep) * np.array(tint), 0, 255).astype(np.uint8))


def woven(name, side, thread, colour, seam, seed):
    """Cloth nobody photographed for us: a weave, folds, stains, and a seam every seam-th of the width."""
    import numpy as np
    from scipy.ndimage import gaussian_filter
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:side, 0:side]
    k = side // thread
    warp = np.sin(math.tau * x * k / side) * np.where((y * k // side) % 2 == 0, 1, -1)
    weft = np.sin(math.tau * y * k / side)
    soft = lambda s: (lambda n: (n - n.mean()) / n.std())(gaussian_filter(r.normal(size=(side, side)), s, mode="wrap"))
    streak = lambda a, b: (lambda n: (n - n.mean()) / n.std())(gaussian_filter(r.normal(size=(side, side)), (a, b), mode="wrap"))
    high = 0.35 * (warp + weft) + 0.5 * streak(18, 1.2) * 0.3 + 0.5 * streak(1.2, 18) * 0.3 + soft(26) * 3.0 + streak(60, 9) * 2.2
    light = 1 + 0.05 * (warp + weft) + 0.045 * soft(40) + 0.05 * streak(30, 1) + 0.03 * soft(2) - 0.10 * np.clip(soft(30) - 0.9, 0, 1.5)
    if seam:
        d = np.abs((x * seam / side + 0.5) % 1 - 0.5) * side / seam
        light *= 1 - 0.30 * np.exp(-(d / 1.6) ** 2) + 0.10 * np.exp(-((d - 5) / 2.0) ** 2)
        high += 5.0 * np.exp(-(d / 6) ** 2) - 6 * np.exp(-(d / 1.5) ** 2)
        light *= 1 - 0.28 * (np.exp(-((d - 5) / 0.9) ** 2)) * ((y // 5) % 2)
    c = np.array(colour)[None, None] * light[..., None]
    Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).save(f"{OUT}/{name}.jpg", quality=90)
    gx = (np.roll(high, -1, 1) - np.roll(high, 1, 1)) * 0.5
    gy = (np.roll(high, -1, 0) - np.roll(high, 1, 0)) * 0.5
    n = np.stack([-gx, gy, np.full_like(gx, 1.6)], 2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(f"{OUT}/{name}_n.jpg", quality=92)
    print("SURFACE", name)


def creases(name, side, seed):
    """The way a worn coat falls: long soft creases, no threads. For the people."""
    import numpy as np
    from scipy.ndimage import gaussian_filter, map_coordinates
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:side, 0:side].astype(np.float32)
    soft = lambda s: (lambda n: (n - n.mean()) / n.std())(gaussian_filter(r.normal(size=(side, side)), s, mode="wrap"))
    high = np.zeros((side, side))
    for a, b, k in ((26, 5, 3.4), (5, 30, 1.7), (12, 3, 1.5), (3, 14, 0.7)):
        n = soft((a, b))
        n = map_coordinates(n, [y + soft(22) * 16, x + soft(22) * 16], order=1, mode="wrap")
        high += (np.abs(n) ** 0.8) * np.sign(n) * k
    high = gaussian_filter(high, 1.1, mode="wrap")
    gx, gy = (np.roll(high, -1, 1) - np.roll(high, 1, 1)) * 0.5, (np.roll(high, -1, 0) - np.roll(high, 1, 0)) * 0.5
    n = np.stack([-gx, gy, np.full_like(gx, 0.62)], 2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(f"{OUT}/{name}_n.jpg", quality=92)
    print("SURFACE", name)


if __name__ == "__main__":
    if sys.argv[1:2] == ["--sheet"]:
        ids = sys.argv[3:]
        sheet = Image.new("RGB", (6 * 256, (len(ids) + 5) // 6 * 256))
        for i, pid in enumerate(ids):
            f = files(pid)
            key = "Diffuse" if "Diffuse" in f else next(k for k in f if "diff" in k.lower() or "col" in k.lower())
            sheet.paste(get(f[key]["1k"]["jpg"]["url"]).resize((256, 256)), (i % 6 * 256, i // 6 * 256))
        sheet.save(sys.argv[2])
        sys.exit()
    for pid, (name, side, normal) in SURFACES.items():
        if sys.argv[1:] and name not in sys.argv[1:]:
            continue
        f = files(pid)
        key = "Diffuse" if "Diffuse" in f else next(k for k in f if "diff" in k.lower() or "col" in k.lower())
        im = get(f[key]["1k"]["jpg"]["url"]).resize((side, side), Image.LANCZOS)
        calm(im, name).save(f"{OUT}/{name}.jpg", quality=88)
        if normal:
            get(f["nor_gl"]["1k"]["jpg"]["url"]).resize((side // 2, side // 2), Image.LANCZOS).save(f"{OUT}/{name}_n.jpg", quality=90)
        print("SURFACE", name)
    if sys.argv[1:]:
        sys.exit()
    woven("canvas", 512, 6, (118, 116, 84), 2, 1)
    woven("sack", 256, 8, (158, 138, 100), 0, 2)
    woven("cloth", 256, 5, (200, 196, 186), 0, 3)
    creases("folds", 512, 9)
