"""Pictures for smoke, fire, flashes and marks: grown from noise, four different ones to a sheet.
    python3 tools/make_fx.py"""
import math
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "fx")
os.makedirs(OUT, exist_ok=True)
N = 192
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
U, V = (xx + 0.5) / N * 2 - 1, (yy + 0.5) / N * 2 - 1
R = np.hypot(U, V)


def noise(seed, base=3, octaves=5):
    r = np.random.default_rng(seed)
    out, amp = np.zeros((N, N), np.float32), 1.0
    for o in range(octaves):
        k = base * 2 ** o + 3
        g = r.normal(size=(k, k)).astype(np.float32)
        out += amp * map_coordinates(g, [yy / N * (k - 3) + 1, xx / N * (k - 3) + 1], order=3)
        amp *= 0.52
    return out / out.std()


def warp(a, seed, by):
    return map_coordinates(a, [yy + noise(seed, 3, 3) * by, xx + noise(seed + 1, 3, 3) * by], order=1, mode="nearest")


def sheet(name, cells, quality=None):
    top, low = np.concatenate(cells[:2], 1), np.concatenate(cells[2:], 1)
    a = np.clip(np.concatenate([top, low], 0), 0, 1)
    Image.fromarray((a * 255 + 0.5).astype(np.uint8), "RGBA").save(f"{OUT}/{name}.png", optimize=True)
    print("FX", name, a.shape)


def puff(seed):
    """A ball of smoke: lumps that catch the light from the upper right, as the sun stands in the valley."""
    n = noise(seed)
    lumps = np.clip(1.05 - R * 1.25 + n * 0.17, 0, None)
    high = gaussian_filter(np.sqrt(lumps) + n * 0.05, 1.6)
    gy, gx = np.gradient(high * 26)
    light = np.clip(0.66 + (-gx * 0.55 + gy * 0.5) * 0.55, 0.28, 1.15)
    alpha = np.clip((lumps - 0.04) * 2.1, 0, 1) ** 1.15 * np.clip((1 - R) * 5, 0, 1)
    return np.dstack([light, light, light, alpha])


def flame(seed):
    n = warp(noise(seed, 4), seed + 5, 9)
    body = np.clip(1.0 - np.hypot(U * 1.5, (V + 0.05) * 1.05) * 1.05 + n * 0.24, 0, None) * np.clip((1 - R) * 5, 0, 1)
    hot = np.clip(body * 1.9, 0, 1)
    return np.dstack([np.clip(hot * 1.5, 0, 1), hot ** 1.6, hot ** 3.4, np.clip(body * 2.4, 0, 1)])


def flash(seed):
    r = np.random.default_rng(seed)
    a = np.arctan2(V, U)
    spikes = np.zeros_like(R)
    for _ in range(7):
        at, wide, far = r.uniform(-math.pi, math.pi), r.uniform(0.05, 0.13), r.uniform(0.5, 0.98)
        d = np.abs((a - at + math.pi) % (2 * math.pi) - math.pi)
        spikes = np.maximum(spikes, np.exp(-(d / wide) ** 2) * np.clip(1 - R / far, 0, 1))
    core = np.exp(-(R / 0.24) ** 2) * 1.3
    b = np.clip(spikes * 1.2 + core, 0, 1.4) * np.clip(0.85 + noise(seed, 5, 3) * 0.16, 0, 1.3)
    return np.dstack([np.clip(b * 1.4, 0, 1), np.clip(b * 1.05, 0, 1) ** 1.3, np.clip(b, 0, 1) ** 2.6, np.clip(b * 1.5, 0, 1)])


def mark(seed):
    """Burnt ground after a grenade."""
    n = warp(noise(seed, 5), seed + 3, 6)
    a = np.arctan2(V, U)
    rays = np.interp((a + math.pi) / (2 * math.pi) * 40, np.arange(41), np.r_[np.random.default_rng(seed).uniform(0.55, 1.0, 40), 0.8])
    d = np.clip(1.15 - R / rays * 1.15 + n * 0.12, 0, 1)
    g = 0.05 + 0.10 * np.clip(R, 0, 1)
    return np.dstack([g * 1.1, g, g * 0.92, np.clip(d * 1.7, 0, 0.92) * np.clip((1 - R) * 8, 0, 1)])


def hole(seed):
    n = noise(seed, 5, 4)
    core = np.clip((0.26 + n * 0.03 - R) * 18, 0, 1)
    chip = np.clip((0.66 + n * 0.13 - R) * 5, 0, 1)
    c = 0.62 * (1 - core) + 0.03 * core
    return np.dstack([c, c * 0.95, c * 0.88, np.maximum(core, chip * 0.75)])


def blood(seed):
    r = np.random.default_rng(seed)
    n = warp(noise(seed, 4), seed + 9, 7)
    d = np.clip((0.56 + n * 0.13 - R) * 9, 0, 1)
    for _ in range(26):
        a, q, s = r.uniform(0, 2 * math.pi), r.uniform(0.45, 0.92), r.uniform(0.015, 0.06)
        d = np.maximum(d, np.clip((s - np.hypot(U - math.cos(a) * q, V - math.sin(a) * q)) * 40, 0, 1))
    k = 0.55 + 0.45 * np.clip(gaussian_filter(d, 9), 0, 1)
    return np.dstack([k, k, k, d])


sheet("smoke", [puff(s) for s in (3, 14, 25, 36)])
sheet("flame", [flame(s) for s in (4, 15, 26, 37)])
sheet("flash", [flash(s) for s in (5, 16, 27, 38)])
sheet("scorch", [mark(s) for s in (6, 17, 28, 39)])
sheet("hole", [hole(s) for s in (7, 18, 29, 40)])
sheet("blood", [blood(s) for s in (8, 19, 30, 41)])
