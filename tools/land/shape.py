"""The bones of the open land: five regions, and hills that water has worked on. make_land.py builds on it.

The eye of the game looks from the south, 54 degrees down. So rock faces look south, east and west, where the player sees them;
towards the north every hill runs out gently. That way no cliff ever hides the hero, and every height can be climbed from behind."""
import math
import numpy as np
from numba import njit
from scipy.ndimage import gaussian_filter

# Names, places and heights of the hills one can see and climb: x, z, how much higher, how wide.
PEAKS = {
    "eagle": (-400, -232, 30, 62), "cedar": (-62, -416, 24, 58), "wolf": (-26, -196, 17, 44), "twins": (-218, -232, 15, 40),
    "table": (262, -112, 15, 52), "red": (408, -8, 17, 46), "thorn": (212, 26, 10, 36), "lone": (92, 22, 11, 34), "olive": (-60, 92, 9, 40), "shepherd": (-392, 176, 16, 50),
    "watch": (396, 380, 11, 40),
}
REGIONS = ["mountain", "dry", "farm", "river", "coast"]


def step(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def regions(X, Z, off, coast, soft):
    """How much of each region a spot has; the five always add up to one."""
    wx, wz = X + soft(38, 60) * 16 + soft(11, 61) * 4, Z + soft(38, 62) * 16 + soft(11, 63) * 4
    sea = step(78, 44, coast - wz)
    river = step(58, 34, off + soft(20, 64) * 9) * (1 - sea)
    dry = step(168, 196, wx) * step(176, 148, wz) * step(-392, -360, wz) * (1 - sea) * (1 - river)
    high = np.maximum(step(-150, -182, wz), step(-222, -250, wx) * step(236, 206, wz)) * (1 - sea) * (1 - river) * (1 - dry)
    farm = np.clip(1 - sea - river - dry - high, 0, 1)
    return np.stack([high, dry, farm, river, sea]).astype(np.float32)


@njit(cache=True)
def _rain(h, hard, seed, drops, life):
    """Drops run down, take earth where they are fast and leave it where they slow down."""
    np.random.seed(seed)
    n = h.shape[0]
    for _ in range(drops):
        x, z = np.random.random() * (n - 3) + 1, np.random.random() * (n - 3) + 1
        dx, dz, v, w, load = 0.0, 0.0, 1.0, 1.0, 0.0
        if hard[int(z), int(x)] < 0.05:
            continue
        for _ in range(life):
            i, j = int(z), int(x)
            u, q = x - j, z - i
            a, b, c, d = h[i, j], h[i, j + 1], h[i + 1, j], h[i + 1, j + 1]
            gx = (b - a) * (1 - q) + (d - c) * q
            gz = (c - a) * (1 - u) + (d - b) * u
            here = a * (1 - u) * (1 - q) + b * u * (1 - q) + c * (1 - u) * q + d * u * q
            dx, dz = dx * 0.10 - gx * 0.90, dz * 0.10 - gz * 0.90
            m = math.sqrt(dx * dx + dz * dz)
            if m < 1e-6:
                break
            dx /= m; dz /= m
            x += dx; z += dz
            if x < 1 or z < 1 or x >= n - 2 or z >= n - 2:
                break
            i2, j2 = int(z), int(x)
            u2, q2 = x - j2, z - i2
            there = h[i2, j2] * (1 - u2) * (1 - q2) + h[i2, j2 + 1] * u2 * (1 - q2) + h[i2 + 1, j2] * (1 - u2) * q2 + h[i2 + 1, j2 + 1] * u2 * q2
            fall = there - here
            can = max(-fall, 0.01) * v * w * 5.0
            if load > can or fall > 0:
                put = min(fall, load) if fall > 0 else (load - can) * 0.25
                load -= put
            else:
                put = -min((can - load) * 0.30, -fall) * hard[i, j]
                load -= put
            h[i, j] += put * (1 - u) * (1 - q); h[i, j + 1] += put * u * (1 - q)
            h[i + 1, j] += put * (1 - u) * q; h[i + 1, j + 1] += put * u * q
            v = math.sqrt(max(v * v - fall * 4.0, 0.01))
            w *= 0.985
    return h


def shape(X, Z, off, reg, soft):
    """The hills, before the coast, the river, the roads and the houses."""
    high, dry, farm, river, sea = reg
    wide = [gaussian_filter(r, 22) for r in reg]
    h = 3 + 18 * step(430, -420, Z)
    ridge = 1 - np.abs(soft(44, 1)) * 0.9 + (1 - np.abs(soft(20, 71))) * 0.35
    h = h + wide[0] * (6 + 13 * np.clip(ridge, -0.6, 1.4) + 3.0 * soft(17, 2))
    h = h + wide[1] * (5 + 6.5 * soft(36, 72) + 2.4 * soft(16, 73))
    h = h + wide[2] * (3.2 * soft(52, 74) + 1.3 * soft(22, 75))
    h = h + wide[3] * 1.2 * soft(24, 76)
    for x, z, up, r in PEAKS.values():
        d = np.hypot(X - x + soft(16, 77) * 6, (Z - z) * 1.12 + soft(16, 78) * 6) / r
        h = h + up * np.exp(-d ** 2.2 * 1.1)
    # The river has made itself a valley.
    h = 2.0 + (h - 2.0) * (0.30 + 0.70 * step(14, 120, off))
    hard = np.clip(wide[0] * 1.0 + wide[1] * 0.9 + wide[2] * 0.12, 0, 1).astype(np.float64)
    h = _rain(h.astype(np.float64), hard, 5, 420000, 60).astype(np.float32)
    return gaussian_filter(h, 0.9)


def cliffs(h, reg, soft, keep):
    """Steps of rock: only on faces the eye can see. keep: 0 where nothing may be stepped."""
    high, dry, farm, river, sea = [gaussian_filter(r, 8) for r in reg]
    wide = gaussian_filter(h, 7)
    gz, gx = np.gradient(wide)
    g = np.hypot(gx, gz) + 1e-6
    # The ground falls towards the south, east or west: seen from the front.
    face = step(-0.35, 0.15, -gz / g)
    out = h.copy()
    for part, tall, gate, sharp, seed in ((high, 7.5, step(-0.55, 0.15, soft(26, 80)), 0.030, 81), (dry, 5.2, step(-0.9, -0.2, soft(24, 82)), 0.030, 83), (river, 4.0, step(0.0, 0.6, soft(20, 84)), 0.035, 85)):
        t = h / tall + soft(15, seed) * 0.16
        lift = t - h / tall
        f = t - np.floor(t)
        k = step(0.5 - sharp, 0.5 + sharp, f)
        stepped = tall * (np.floor(t) + 0.34 * f + 0.66 * k - lift)
        a = np.clip(part * gate * face * keep * step(0.05, 0.11, g), 0, 1)
        out = out * (1 - a) + stepped * a
    return out


def terraces(h, mask, soft):
    """Fields on a slope: low steps, each as wide as the slope leaves it. Gives back the heights and where a step is."""
    tall = 1.25
    t = h / tall + soft(20, 90) * 0.12
    f = t - np.floor(t)
    k = step(0.86, 1.0, f)
    out = h * (1 - mask) + tall * (np.floor(t) + 0.10 * f + 0.90 * k - (t - h / tall)) * mask
    return out, (f > 0.86) & (mask > 0.6)
