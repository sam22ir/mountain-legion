"""The ground: CC0 photographs from Poly Haven with the valley's own sun already laid on them.

    python3 tools/blender/fetch_ground.py
The sun never moves in the game and the ground lies flat, so the light and shade of every pebble is worked out
here once, and the phone reads one picture where a normal map would cost it a second one. The alpha channel holds
how high each dot stands: where two layers meet, the stones of one stick out of the soil of the other.
"""
import math
import os
import sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fetch_textures import OUT, files, get

SIDE = 1024
# Toward the sun in the picture (right, down) and its height: as Stage._light turns it.
SUN = np.array([math.sin(math.radians(52)) * math.cos(math.radians(40)), math.cos(math.radians(52)) * math.cos(math.radians(40)), math.sin(math.radians(40))])
# our name: (poly haven id, how many dots of height, brightness wanted, keep of the colour, tint)
GROUND = {
    "g_soil": ("grass_path_2", 16, 0.42, 0.75, (1.05, 0.98, 0.88)),
    "g_grass": ("rocky_terrain_02", 14, 0.33, 0.62, (1.12, 1.02, 0.80)),
    "g_path": ("rocky_trail", 16, 0.47, 0.55, (1.05, 0.98, 0.90)),
    "g_stones": ("rocks_ground_02", 34, 0.34, 0.70, (1.02, 0.98, 0.92)),
    "g_bed": ("ganges_river_pebbles", 30, 0.42, 0.85, (1.0, 1.0, 0.98)),
    "g_pave": ("cobblestone_floor_08", 18, 0.40, 0.55, (1.04, 0.99, 0.92)),
    "g_sand": ("coast_sand_01", 10, 0.52, 0.60, (1.06, 0.99, 0.88)),
    # The regions of the open land: under pines, red earth of the dry hills, dead grass, a meadow by the river.
    "g_needles": ("mud_forest", 16, 0.28, 0.52, (1.03, 0.98, 0.88)),
    "g_red": ("red_mud_stones", 18, 0.44, 0.44, (1.07, 0.98, 0.84)),
    "g_straw": ("withered_grass", 14, 0.50, 0.90, (1.06, 0.98, 0.74)),
    "g_meadow": ("leafy_grass", 14, 0.36, 0.90, (0.92, 1.06, 0.74)),
    "g_burnt": ("burned_ground_01", 18, 0.13, 0.55, (0.98, 1.0, 1.04)),
}


def lin(a):
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def gam(a):
    a = np.clip(a, 0, 1)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)


def make(name, pid, deep, bright, colour, tint):
    f = files(pid)
    key = "Diffuse" if "Diffuse" in f else next(k for k in f if "diff" in k.lower() or "col" in k.lower())
    pic = lambda k: np.asarray(get(f[k]["2k"]["jpg"]["url"]).resize((SIDE, SIDE), Image.LANCZOS)).astype(np.float32) / 255
    c = lin(pic(key))
    n = pic("nor_gl") * 2 - 1
    h = pic("Displacement")[..., 0]
    if name in ("g_needles", "g_red", "g_straw", "g_meadow"):
        # Some lie on a slope from one edge of the picture to the other: where it repeats there would be a step, and a straight line on the ground.
        h = h - gaussian_filter(h, 70, mode="nearest")
    h = (h - np.percentile(h, 1)) / max(np.percentile(h, 99) - np.percentile(h, 1), 1e-3)
    h = np.clip(h, 0, 1)
    # Wide patches of light and dark would show how often the picture repeats.
    g = c @ np.array([0.3, 0.59, 0.11])
    wide = gaussian_filter(g, 90, mode="wrap")
    c *= ((g.mean() / wide) ** 0.75)[..., None]
    n[..., :2] *= 1.25
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    lit = np.clip(n[..., 0] * SUN[0] - n[..., 1] * SUN[1] + n[..., 2] * SUN[2], 0, None) / SUN[2]
    # Its own little shadows: walk from every dot toward the sun and see what stands in the way.
    step, slope = 1.5, SUN[2] / math.hypot(SUN[0], SUN[1])
    flat = SUN[:2] / math.hypot(SUN[0], SUN[1])
    dark = np.zeros((SIDE, SIDE), np.float32)
    top = h * deep
    for i in range(1, 22):
        d = i * step
        other = np.roll(top, (-round(flat[1] * d), -round(flat[0] * d)), (0, 1))
        dark = np.maximum(dark, np.clip((other - top - d * slope) / 2.0, 0, 1))
    # And the dirt that gathers in what lies low.
    low = np.clip((gaussian_filter(h, 7, mode="wrap") - h) * 2.2, 0, 0.55)
    light = (0.36 + 0.64 * np.clip(lit, 0, 1.7) * (1 - 0.8 * dark)) * (1 - low)
    c *= light[..., None]
    g = (c @ np.array([0.3, 0.59, 0.11]))[..., None]
    c = (g + (c - g) * colour) * np.array(tint)
    c *= lin(np.float32(bright)) / (c @ np.array([0.3, 0.59, 0.11])).mean()
    out = np.concatenate([gam(c), h[..., None]], 2)
    if name in ("g_needles", "g_red", "g_straw", "g_meadow"):
        # And some do not close at all. Round the rim the picture's own middle is laid over it, the higher dots first.
        other = np.roll(out, (SIDE // 2, SIDE // 2), (0, 1))
        t = np.abs(np.linspace(-1, 1, SIDE))
        rim = np.clip((np.maximum(t[:, None], t[None, :]) - 0.70) / 0.24, 0, 1)
        k = np.clip((rim * 2 - 1) * 1.5 + 0.5 + (other[..., 3] - out[..., 3]) * 0.8, 0, 1) * (rim > 0)
        k = np.where(rim >= 1, 1, k)[..., None]
        out = out * (1 - k) + other * k
    Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA").save(f"{OUT}/{name}.webp", quality=88, exact=True)
    print("GROUND", name, np.round(out[..., :3].reshape(-1, 3).mean(0), 2))


if __name__ == "__main__":
    for k, v in GROUND.items():
        if len(sys.argv) < 2 or k in sys.argv[1:]:
            make(k, *v)
