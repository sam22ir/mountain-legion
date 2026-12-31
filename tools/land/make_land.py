"""Draws the open land: one square kilometre of hills, a river, a coast, a town, five villages and an airfield.

    python3 tools/land/make_land.py            # then: godot --headless -s tools/godot/bake_land.gd
Everything is worked out here with numpy, where a million squares take a second; Godot only packs it.
x runs east, z runs south, the middle is 0, 0. Change a place in the lists below and run both again.
"""
import json
import math
import os
import numpy as np
from PIL import Image
from scipy.interpolate import CubicSpline
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "build", "land")
os.makedirs(OUT, exist_ok=True)
N, O, CHUNK = 1025, -512, 64
R = np.random.default_rng(1957)
B = json.load(open(os.path.join(ROOT, "tools", "land", "buildings.json")))
X, Z = np.meshgrid(np.arange(N) + O, np.arange(N) + O)
X, Z = X.astype(np.float32), Z.astype(np.float32)


def soft(s, seed):
    n = gaussian_filter(np.random.default_rng(seed).normal(size=(N, N)).astype(np.float32), s, mode="reflect")
    return (n - n.mean()) / n.std()


def step(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---- Where things are ----
TOWN = (-16, 252, 136, 398)
BASE = (124, -352, 396, -268)
GATE = (255, -268)
VILLAGES = {  # name: middle, height it is levelled to is taken from the land
    "harbour": (-330, 384), "west": (-300, -16), "cross": (-44, -44), "east": (332, 64), "high": (-270, -334),
}
RIVER = CubicSpline([-513, -470, -380, -250, -120, -30, 80, 200, 340, 420, 513], [-150, -146, -130, -168, -140, -150, -172, -142, -160, -166, -168])
ROADS = [  # points, half width, how deep the wheels have cut
    ("main", [(60, 384), (60, 330), (60, 285), (60, 250), (52, 205), (24, 150), (0, 96), (-12, 40), (-22, -4), (-22, -60), (-2, -110), (50, -160), (110, -200), (190, -228), (240, -244), (255, -262), (255, -284)], 3.2),
    ("coast", [(60, 330), (-10, 330), (-60, 322), (-110, 334), (-148, 340), (-172, 340), (-215, 346), (-262, 358), (-300, 366), (-330, 366)], 2.6),
    ("west", [(-22, -30), (-70, -26), (-118, -26), (-138, -30), (-162, -30), (-205, -34), (-250, -10), (-295, 3), (-326, 40), (-344, 120), (-352, 200), (-346, 290), (-330, 366)], 2.4),
    ("north", [(-295, 3), (-322, -60), (-318, -150), (-290, -230), (-270, -300), (-270, -316)], 2.2),
    ("east", [(60, 285), (128, 285), (170, 250), (225, 200), (280, 140), (318, 84), (332, 82), (356, 50), (352, -30), (338, -110), (318, -180), (285, -236), (255, -258)], 2.6),
    ("ridge", [(-270, -316), (-228, -330), (-175, -340), (-119, -340), (-70, -318), (-10, -276), (50, -238), (110, -200)], 1.7),
    ("light", [(225, 200), (290, 262), (340, 330), (380, 388), (396, 412)], 1.5),
    ("middle", [(0, 96), (60, 100), (130, 84), (200, 96), (264, 92), (318, 84)], 1.8),
    ("quay", [(-10, 385), (130, 385)], 3.4),
    ("back", [(24, 285), (60, 285)], 3.0),
    ("runway", [(140, -330), (380, -330)], 0.1),
]
STREETS = [((60, 252), (60, 388), 4.0), ((-12, 330), (132, 330), 4.0), ((18, 285), (130, 285), 3.6), ((-12, 385), (134, 385), 5.0)]
SQUARE = (46, 317, 74, 343)
BRIDGES = [(-160, 340), (-150, -30), (-147, -340)]
BRIDGES = [(round(float(RIVER(z))), z) for _, z in BRIDGES]

HOUSES = []  # name, x, z, turn, zone


def house(n, x, z, deg, zone=""):
    HOUSES.append((n, int(x), int(z), int(deg), zone))


for i, z in enumerate((262, 274, 297, 309, 354)):
    house(["town_a", "town_b", "shop", "town_c", "town_a"][i], 51 if i != 2 else 51, z, 90, "town")
    house(["town_c", "shop", "town_a", "town_b", "town_c"][i], 69, z, -90, "town")
for n, x, z, d in (("town_b", 41, 320, 90), ("clinic", 40, 343, 90), ("town_a", 79, 320, -90), ("town_b", 79, 341, -90),
                   ("town_c", 26, 321, 0), ("town_a", 14, 321, 0), ("home_b", 2, 321, 0), ("shop", 26, 339, 180), ("town_b", 13, 339, 180), ("home_b", 0, 339, 180),
                   ("town_a", 94, 321, 0), ("town_c", 107, 321, 0), ("home_b", 120, 321, 0), ("town_b", 94, 339, 180), ("shop", 106, 339, 180), ("town_a", 118, 339, 180),
                   ("town_c", 36, 276, 0), ("home_b", 34, 294, 180), ("town_b", 86, 276, 0), ("town_a", 100, 276, 0), ("home_b", 88, 294, 180), ("town_c", 102, 294, 180),
                   ("warehouse", 24, 374, 0), ("warehouse", 96, 374, 0), ("warehouse", 114, 374, 0)):
    house(n, x, z, d, "town")
PLANS = [
    [(-8, -17, "home_b", 0), (7, -18, "home_a", 0), (-20, -5, "home_a", 90), (-21, 9, "home_b", 90), (-6, 19, "home_a", 180), (9, 18, "home_b", 180), (21, -7, "home_a", -90), (22, 6, "home_a", -90)],
    [(-10, -18, "home_a", 0), (4, -17, "home_b", 0), (18, -14, "home_a", 0), (-20, -4, "home_b", 90), (-21, 10, "home_a", 90), (-4, 19, "home_b", 180), (12, 17, "home_a", 180), (22, 4, "home_b", -90)],
]
for i, (n, (cx, cz)) in enumerate(VILLAGES.items()):
    for dx, dz, what, deg in PLANS[i % 2]:
        if n == "harbour" and dz > 15:
            continue
        if n == "cross" and (dx, dz) == (-21, 9):
            what = "clinic"
        if n in ("cross", "east") and (dx, dz) in ((7, -18), (12, 17)):
            what = "shop"
        if n == "cross" and dx > 18:
            continue
        house(what, cx + dx, cz + dz, deg, n)
for n, x, z, d in (("hangar", 176, -299, 180), ("hangar", 204, -299, 180), ("control", 228, -300, 180), ("barracks", 284, -302, 180), ("barracks", 304, -302, 180), ("barracks", 294, -286, 180), ("warehouse", 330, -300, 180), ("warehouse", 350, -300, 180), ("post", 263, -276, 180), ("clinic", 372, -300, 180)):
    house(n, x, z, d, "base")
FARMS = [(-60, 200), (110, 150), (-230, 250), (240, 20), (-90, -130), (60, -60), (-380, 120), (190, 330), (-200, -160), (400, 200)]
for i, (x, z) in enumerate(FARMS):
    house("home_b" if i % 3 else "home_a", x, z, [0, 90, 180, -90][i % 4], "farm")
POSTS = [(6, 118, 90), (150, 272, 0), (-206, 336, 180), (-196, -42, 180), (344, -94, -90), (92, -200, 0)]
for x, z, d in POSTS:
    house("post", x, z, d, "post")

# ---- Heights ----
h = 3 + 26 * step(430, -420, Z) + 10 * step(150, -400, Z) * step(-60, 300, np.abs(X + 40))
wild = step(420, 120, Z) * 0.75 + 0.25
h += soft(58, 1) * 6.5 * wild + soft(24, 2) * 2.6 * wild + soft(9, 3) * 0.42 + soft(3.5, 4) * 0.07
edge = np.minimum(np.minimum(X + 512, 512 - X), Z + 512) + soft(20, 5) * 9
h += 58 * step(62, 2, edge) ** 1.15 + 7 * step(110, 50, edge)
coast = 442 + 12 * np.sin(X * 0.017) + 8 * np.sin(X * 0.041 + 1) + soft(14, 6)[N // 2][None, :] * 4
coast = np.where(X > 330, coast + 26 * step(330, 390, X), coast)
port = step(-40, -14, X) * step(162, 138, X)
coast = coast * (1 - port) + 399.5 * port
shore = coast - Z
beach = np.where(shore > 0, 0.5 + shore * 0.10, shore * 0.11)
beach = np.where((port > 0.5) & (shore <= 0), -2.4, beach)
k = step(6, 60, shore)
h = beach * (1 - k) + np.maximum(h, 2.0) * k
h = np.where(shore < 0, beach, h)


def level(x0, z0, x1, z1, blend, y=None):
    """Makes a rectangle flat, and leads the land gently up to it."""
    global h
    d = np.hypot(np.maximum(np.maximum(x0 - X, X - x1), 0), np.maximum(np.maximum(z0 - Z, Z - z1), 0))
    y = float(h[d < 0.5].mean()) if y is None else y
    k = step(blend, 0, d)
    h = h * (1 - k) + y * k
    return y


level(*TOWN, 34, 2.2)
level(*BASE, 46)
MID = {"town": (60, 330), "base": (255, -310)}
for n, (cx, cz) in VILLAGES.items():
    level(cx - 24, cz - 22, cx + 25, cz + (22 if n != "harbour" else 12), 24)
    MID[n] = (cx, cz)
h = np.where((port > 0.5) & (Z > 399.4), -2.4, h)
# The river: its water only ever runs down.
rz = np.arange(N) + O
rx = RIVER(rz)
along = map_coordinates(h, [rz - O, rx - O], order=1)
lvl = np.minimum.accumulate(gaussian_filter(along, 14)) - 1.3
lvl = np.maximum(gaussian_filter(lvl, 6), 0.02)
off = np.abs(X - rx[:, None])
slant = np.sqrt(1 + np.gradient(rx) ** 2)[:, None]
off = off / slant
water = lvl[:, None]
bed = np.where(off < 4, water - 0.55 + 0.012 * off ** 2, water - 0.36 + (off - 4) * 0.52)
k = step(26, 7, off)
bank = np.minimum(h, water + 1.4 + (off - 7).clip(0) * 0.28) * k + h * (1 - k)
h = np.where(off < 8, np.minimum(bed, bank), bank)
wet_river = (off < 4.4) & (h < water + 0.02) & (Z < 445)
# Roads lie level from side to side and never climb steeply.
road, road_d = np.zeros((N, N), np.float32), np.full((N, N), 99.0, np.float32)
LINES = {}


def round_houses(q, wide):
    """Bends a road out of the way of the houses: nobody builds in the middle of one, and a convoy must come through."""
    was = q.copy()
    for turn in range(400):
        push = np.zeros_like(q)
        for n, x, z, deg, zone in HOUSES:
            w, d = (B[n]["w"], B[n]["d"]) if deg % 180 == 0 else (B[n]["d"], B[n]["w"])
            r = wide + (0.6 if n == "post" else 1.3)
            a, b = w / 2 + r - np.abs(q[:, 0] - x), d / 2 + r - np.abs(q[:, 1] - z)
            m = (a > 0) & (b > 0)
            if not m.any():
                continue
            # The whole house on one side of the road: the side where it bends least.
            i = np.flatnonzero(m); t = q[min(i[-1] + 3, len(q) - 1)] - q[max(i[0] - 3, 0)]
            across = np.array([-t[1], t[0]]) / (np.hypot(*t) + 1e-6)
            side = np.sign(((q[m] - (x, z)) @ across).mean()) or 1.0
            push[m] += across * side * 0.25
        if not push.any():
            break
        push[:4] = push[-4:] = 0
        q = q + push
        k = q.copy(); k[1:-1] = q[1:-1] * 0.4 + (q[:-2] + q[2:]) * 0.3
        moved = gaussian_filter((np.hypot(*(q - was).T) > 0.05).astype(float), 6)[:, None].clip(0, 1)
        q = q * (1 - moved) + k * moved
    return q


for name, pts, wide in ROADS:
    p = np.array(pts, float)
    t = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])
    s = np.arange(0, t[-1], 1.0)
    if len(p) > 3 and name not in ("quay", "back"):
        q = np.stack([CubicSpline(t, p[:, 0], bc_type="natural")(s), CubicSpline(t, p[:, 1], bc_type="natural")(s)], 1)
        lin = np.stack([np.interp(s, t, p[:, 0]), np.interp(s, t, p[:, 1])], 1)
        q = lin * 0.45 + q * 0.55 if name != "main" else np.where((lin[:, 1] > 245)[:, None], lin, lin * 0.45 + q * 0.55)
    else:
        q = np.stack([np.interp(s, t, p[:, 0]), np.interp(s, t, p[:, 1])], 1)
    if name not in ("runway", "quay", "back"):
        n0 = q.copy(); q = round_houses(q, wide)
        if np.hypot(*(q - n0).T).max() > 0.3:
            print("bent", name, round(float(np.hypot(*(q - n0).T).max()), 1), "m")
    LINES[name] = q
    if name == "runway":
        continue
    y = map_coordinates(h, [q[:, 1] - O, q[:, 0] - O], order=1)
    near_bridge = np.min([np.hypot(q[:, 0] - bx, q[:, 1] - bz) for bx, bz in BRIDGES], axis=0)
    for bx, bz in BRIDGES:
        over = np.hypot(q[:, 0] - bx, q[:, 1] - bz) < 11
        if over.any():
            y[over] = lvl[bz - O] + 1.75
    y = gaussian_filter(y, 9, mode="nearest")
    mask = np.ones((N, N), bool)
    owner = np.zeros((N, N), np.int32)
    ix, iz = np.clip(np.rint(q[:, 0] - O).astype(int), 0, N - 1), np.clip(np.rint(q[:, 1] - O).astype(int), 0, N - 1)
    mask[iz, ix] = False
    yy = np.zeros((N, N), np.float32)
    yy[iz, ix] = y
    d, (jz, jx) = distance_transform_edt(mask, return_indices=True)
    fy = gaussian_filter(yy[jz, jx], 1.5)
    k = step(wide + 9, wide + 0.8, d) * np.where(off < 9, 0, 1)
    h = h * (1 - k) + fy * k
    if name not in ("quay", "back"):
        road = np.maximum(road, step(wide + 1.1, wide - 0.4, d + soft(4, 8) * 0.35))
    road_d = np.minimum(road_d, d - wide)
for bx, bz in BRIDGES:
    y = lvl[bz - O] + 1.7
    near = (np.abs(Z - bz) < 3.2) & (np.abs(X - bx) < 13) & (np.abs(X - bx) > 5.6)
    h = np.where(near, y, h)
    side = (np.abs(X - bx) < 13) & (np.abs(X - bx) > 5.6) & (np.abs(Z - bz) >= 3.2) & (np.abs(Z - bz) < 9)
    k = step(9, 3.2, np.abs(Z - bz))
    h = np.where(side, h * (1 - k) + y * k, h)
FLOOR = []
for n, x, z, deg, zone in HOUSES:
    b = B[n]
    w, d = (b["w"], b["d"]) if deg % 180 == 0 else (b["d"], b["w"])
    y = float(h[int(z - O), int(x - O)])
    level(x - w / 2 - 1.2, z - d / 2 - 1.2, x + w / 2 + 1.2, z + d / 2 + 1.2, 7, None if zone in ("farm", "post") else y)
    FLOOR.append(float(h[int(z - O), int(x - O)]))
h = h.astype(np.float32)

gz, gx = np.gradient(h)
up = 1 / np.sqrt(1 + gx ** 2 + gz ** 2)
at = lambda x, z: float(map_coordinates(h, [[z - O], [x - O]], order=1)[0])

# ---- What stands in the way ----
blocked = np.zeros((N, N), np.uint8)
blocked[up < 0.72] = 1
blocked[:5], blocked[-5:], blocked[:, :5], blocked[:, -5:] = 1, 1, 1, 1
blocked[h < -0.55] = 1
quay = (port > 0.5) & (Z > 398.2)
blocked[quay] = 1
COVER, HIDES, THINGS = [], [], []


def block(x, z, hx, hz, deg=0.0, grow=0.35, v=1):
    r = int(math.hypot(hx, hz) + 2)
    x0, z0 = int(round(x - O)), int(round(z - O))
    a, b = slice(max(z0 - r, 0), min(z0 + r + 1, N)), slice(max(x0 - r, 0), min(x0 + r + 1, N))
    dx, dz = X[a, b] - x, Z[a, b] - z
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    lx, lz = dx * c - dz * s, dx * s + dz * c
    blocked[a, b][(np.abs(lx) < hx + grow) & (np.abs(lz) < hz + grow)] = v


def turned(x, z, deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return x * c + z * s, -x * s + z * c


FOOT = {"well": (1.1, 1.1), "wall_a": (2.1, 0.4), "wall_b": (2.1, 0.4), "bags_a": (1.5, 0.45), "tower": (1.6, 1.6), "tent_a": (1.9, 2.6), "tent_b": (2.4, 3.3), "mast": (0.5, 0.5), "flag": (0.6, 0.6),
        "haystack": (1.3, 1.3), "woodpile": (0.95, 0.65), "washing": (2.3, 0.2), "cart": (1.2, 1.7), "pen": (2.1, 0.2), "fountain": (2.1, 2.1), "stall_a": (1.4, 0.9), "stall_b": (1.4, 0.9),
        "fuel": (1.3, 0.65), "water_tower": (1.7, 1.7), "lighthouse": (3.0, 3.0), "barrier": (0, 0), "plane": (0, 0), "boat_a": (0.8, 2.4), "boat_b": (0.8, 2.4), "truck": (1.3, 3.5), "bridge": (0, 0), "pier": (0, 0),
        "house_ruin_a": (3.9, 3.2), "house_ruin_b": (3.1, 2.9), "house_ruin_c": (4.4, 2.9), "street_lamp": (0.2, 0.2), "bench": (0.55, 0.25), "crate_wood": (0.45, 0.45), "crate_ammo": (0.7, 0.4), "barrel": (0.35, 0.35), "boulder_a": (0.9, 0.8), "boulder_c": (0.9, 0.8), "cactus_a": (1.0, 0.8), "cactus_b": (0.8, 0.6), "grave": (0.6, 1.2), "runway": (0, 0), "runway_line": (0, 0), "cliff_a": (0, 0), "wreck_a": (0.95, 1.8), "wreck_b": (1.25, 3.3)}
LOW = {"wall_a": 1.0, "wall_b": 0.9, "bags_a": 1.0, "well": 0.85, "crate_wood": 0.7, "crate_ammo": 0.5, "stall_a": 0.9, "stall_b": 0.9}


def thing(n, x, z, deg=0.0, scale=1.0, lift=0.0, y=None, lean=False):
    f = FOOT.get(n, (0, 0))
    y = at(x, z) if y is None else y
    roll = 0.0
    if n in ("wall_a", "wall_b", "bags_a", "pen", "washing"):
        a, b = turned(f[0], 0, deg)
        roll = math.degrees(math.atan2(at(x + a, z + b) - at(x - a, z - b), 2 * f[0]))
    THINGS.append([n, round(x, 2), round(y + lift, 3), round(z, 2), round(deg, 1), round(scale, 3), round(roll, 2)])
    if f[0]:
        block(x, z, f[0] * scale, f[1] * scale, deg)
    if n in LOW and up[int(z - O), int(x - O)] > 0.9:
        COVER.append([round(x, 2), round(y, 2), round(z, 2), f[0] * scale, f[1] * scale, math.radians(deg)])


for (n, x, z, deg, zone), y in zip(HOUSES, FLOOR):
    THINGS.append([n, x, round(y, 3), z, deg, 1.0, 0.0])
    b = B[n]
    w, d = (b["w"], b["d"]) if deg % 180 == 0 else (b["d"], b["w"])
    a = (slice(int(z - d / 2 - O - 1), int(z + d / 2 - O + 2)), slice(int(x - w / 2 - O - 1), int(x + w / 2 - O + 2)))
    blocked[a] = 0
    for wx, wz, ww, wd, wh in b["walls"]:
        px, pz = turned(wx, wz, deg)
        block(x + px, z + pz, ww / 2, wd / 2, deg)

# ---- Streets, the airfield, and what lies about ----
pave = np.zeros((N, N), np.float32)
rect = lambda x0, z0, x1, z1: np.hypot(np.maximum(np.maximum(x0 - X, X - x1), 0), np.maximum(np.maximum(z0 - Z, Z - z1), 0))
for (ax, az), (bx, bz), wide in STREETS:
    pave = np.maximum(pave, step(1.0, 0.0, rect(min(ax, bx) - (wide if ax == bx else 0), min(az, bz) - (wide if az == bz else 0), max(ax, bx) + (wide if ax == bx else 0), max(az, bz) + (wide if az == bz else 0))))
pave = np.maximum(pave, step(1.0, 0.0, rect(*SQUARE)))
thing("fountain", 60, 330)
for x, z, d in ((52, 322, 0), (68, 322, 0), (52, 338, 180), (68, 338, 180)):
    thing("stall_a" if (x + z) % 4 else "stall_b", x, z, d)
for x in range(-8, 134, 16):
    thing("street_lamp", x, 390.6, 180)
    if abs(x - 60) > 9:
        thing("palm_a" if x % 32 else "palm_b", x + 8, 391.4, x * 7)
for z in (258, 291.5, 303, 348, 360):
    thing("street_lamp", 55.4, z, 90); thing("street_lamp", 64.6, z + 5, -90)
for x, z in ((48, 319), (72, 319), (48, 341), (72, 341)):
    thing("palm_a", x, z, x)
for x, z, d in ((55, 341.5, 0), (65, 341.5, 0), (74, 390.8, 180), (40, 390.8, 180)):
    thing("bench", x, z, d)
for x, z, d in ((34, 383, 0), (36, 366.5, 30), (86, 367, 60), (105, 382, 10), (124, 368, 0), (12, 367, 40), (13.2, 367.4, 10), (105.6, 366.6, 30)):
    thing("crate_wood", x, z, d)
for x, z in ((8, 380.6), (9, 380.2), (126, 381), (83.4, 381.2)):
    thing("barrel", x, z, x * 13)
PIERS = [(20, 404), (60, 404), (100, 404)]
for x, z in PIERS:
    thing("pier", x, z, 0, 1.0, 0, 2.12)
    blocked[int(396 - O):int(410 - O), int(x - 1 - O):int(x + 2 - O)] = 0
for n, x, z, d in (("boat_a", 23.4, 402, 4), ("boat_b", 23.5, 408, -6), ("boat_b", 56.4, 403, 176), ("boat_a", 103.6, 405, 8), ("boat_a", 96.4, 402, 184), ("boat_b", 78, 407, 60)):
    thing(n, x, z, d, 1.0, 0, -0.32)
for x, z, d in ((49.5, 281, 0), (70, 289.5, 0), (108, 330, 90), (4, 333.4, 90)):
    thing("bags_a", x, z, d)
thing("flag", 72, 333)
thing("water_tower", 122, 262)
thing("fuel", 118, 290, 0)
for x in range(140, 381, 20):
    thing("runway", x, -330, 0, 1, 0)
for x in range(134, 390, 12):
    thing("runway_line", x, -330, 90, 1, 0)
for x in (166, 186, 206, 226):
    thing("runway", x, -316 + 6, 0, 1, -0.004)
thing("plane", 156, -308, 160); block(156, -308, 2, 8, 160); block(156, -304.6, 11, 1.6, 160)
thing("plane", 352, -334, -80); block(352, -334, 2, 8, -80); block(348.4, -334.6, 11, 1.6, -80)
thing("fuel", 244, -284, 90)
for x, z in ((240, -288), (241, -288.4), (240.4, -289.2), (212, -286), (320, -290), (340, -290.6), (190, -287)):
    thing("barrel", x, z, x * 17)
for x, z, d in ((280, -292, 10), (281.4, -292.6, 40), (330, -291, 0), (332, -291.4, 80), (365, -291, 15), (188, -288.6, 30)):
    thing("crate_ammo", x, z, d)
for x, z, d in ((249, -273, 0), (261, -273, 0), (300, -322, 0), (230, -318, 0), (200, -318, 10), (270, -300, 90), (320, -318, 0), (340, -318, 0)):
    thing("bags_a", x, z, d)
thing("tower", 268, -271, 0); thing("tower", 130, -346, 0); thing("tower", 390, -346, 0); thing("tower", 390, -274, 0); thing("tower", 130, -274, 0)
thing("truck", 318, -284, 80); thing("tent_b", 270, -288, 90); thing("tent_a", 262, -290, 0); thing("flag", 250, -290); thing("mast", 236, -304)
WIRE = []
for a, b in (((126, -350), (394, -350)), ((394, -350), (394, -270)), ((394, -270), (260, -270)), ((250, -270), (126, -270)), ((126, -270), (126, -350))):
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    n = max(int(L / 4), 1)
    for i in range(n):
        q = (i + 0.5) / n
        x, z = a[0] + (b[0] - a[0]) * q, a[1] + (b[1] - a[1]) * q
        deg = 0 if a[1] == b[1] else 90
        WIRE.append([round(x, 2), round(at(x, z), 2), round(z, 2), deg])
        block(x, z, 2.1, 0.5, deg)
thing("barrier", 255, -270)
thing("lighthouse", 400, 424)
for bx, bz in BRIDGES:
    thing("bridge", bx, bz, 90, 1, 0, lvl[bz - O] + 1.75)
    blocked[bz - O - 9:bz - O + 10, bx - O - 7:bx - O + 8] = np.maximum(blocked[bz - O - 9:bz - O + 10, bx - O - 7:bx - O + 8], 0)
    blocked[bz - O - 1:bz - O + 2, bx - O - 8:bx - O + 9] = 0
    blocked[bz - O - 2, bx - O - 5:bx - O + 6] = 1
    blocked[bz - O + 2, bx - O - 5:bx - O + 6] = 1
free = lambda x, z: blocked[int(round(z - O)), int(round(x - O))] == 0
clear = lambda x, z, r: not (blocked[int(z - O) - r:int(z - O) + r + 1, int(x - O) - r:int(x - O) + r + 1] == 1).any()
for i, (n, (cx, cz)) in enumerate(VILLAGES.items()):
    thing("well", cx + (0 if n != "cross" else -4), cz, 20)
    thing("flag", cx + 5, cz - 4)
    for what, dx, dz, d in (("cart", 8, 5, 40), ("woodpile", -12, -12, 0), ("washing", -11, 3, 70), ("haystack", 12, -11, 0), ("bench", -4, -11.6, 0), ("wall_a", 15, 13, 90), ("wall_b", -14, 15.4, 0), ("bags_a", 1, 8, 0), ("barrel", 9, -12, 0), ("stall_b", -7, -5, 90), ("crate_wood", -3, 11, 20)):
        m = -1 if i % 2 else 1
        if clear(cx + dx * m, cz + dz, 1) and road_d[int(cz + dz - O), int(cx + dx * m - O)] > 1.0:
            thing(what, cx + dx * m, cz + dz, d)
for x, z, d in ((-352, 402, 30), (-340, 405, 80), (-318, 404, 120)):
    thing("boat_a" if x % 4 else "boat_b", x, z, d, 1.0, -0.1)
for i, (x, z) in enumerate(FARMS):
    for what, dx, dz, d in (("haystack", 9, 2, 0), ("haystack", 11, -2, 40), ("pen", -9, 4, 0), ("pen", -9, 8, 0), ("pen", -11.2, 6, 90), ("woodpile", 3, -7, 10), ("cart", -6, -9, 60), ("wall_a", 12, 9, 0), ("wall_b", 16, 9, 0), ("well", 6, 9, 0)):
        if clear(x + dx, z + dz, 1):
            thing(what, x + dx, z + dz, d)
for x, z, d in POSTS:
    q = LINES[min((l for l in LINES if l not in ("runway", "quay", "back")), key=lambda l: np.hypot(LINES[l][:, 0] - x, LINES[l][:, 1] - z).min())]
    i = int(np.hypot(q[:, 0] - x, q[:, 1] - z).argmin())
    dirn = q[min(i + 2, len(q) - 1)] - q[max(i - 2, 0)]
    deg = -math.degrees(math.atan2(dirn[1], dirn[0])) + 90
    thing("barrier", q[i][0], q[i][1], deg)
    for s in (-1, 1):
        a, b = turned(3.6 * s, 2.5 * s, deg)
        if clear(q[i][0] + a, q[i][1] + b, 1):
            thing("bags_a", q[i][0] + a, q[i][1] + b, deg)
    a, b = turned(3.0, -4.0, d)
    if clear(x + a, z + b, 0):
        thing("barrel", x + a, z + b)
RUINS = [(-250, 130), (90, 20), (-20, -210), (250, -120), (-390, -230), (140, 220), (-110, 90), (380, -40)]
for i, (x, z) in enumerate(RUINS):
    thing(["house_ruin_a", "house_ruin_b", "house_ruin_c"][i % 3], x, z, i * 47)
    thing("house_ruin_b", x + 11, z + 5, i * 80 + 30); thing("wall_b", x - 7, z + 5, 20); thing("grave", x + 4, z + 10, 10)

# ---- Fields, woods, stones ----
nb = distance_transform_edt(blocked != 1)
houses = np.ones((N, N), bool)
for (n, x, z, deg, zone) in HOUSES:
    w, d = (B[n]["w"], B[n]["d"]) if deg % 180 == 0 else (B[n]["d"], B[n]["w"])
    houses[int(z - d / 2 - O):int(z + d / 2 - O + 1), int(x - w / 2 - O):int(x + w / 2 - O + 1)] = False
house_d = distance_transform_edt(houses)
field = np.zeros((N, N), np.float32)
FIELDS = []
for i, (x, z) in enumerate(FARMS):
    for j, (dx, dz) in enumerate(((26, -4), (-28, 0), (4, 27))):
        fx, fz, w, d = x + dx, z + dz, 10 + (i * 7 + j * 3) % 5, 9 + (i * 5 + j) % 6
        a = (slice(int(fz - d - O), int(fz + d - O)), slice(int(fx - w - O), int(fx + w - O)))
        if up[a].min() > 0.86 and road_d[a].min() > 1.5 and house_d[a].min() > 3 and off[a].min() > 12 and shore[a].min() > 14 and nb[a].min() > 0.9:
            field[a] = 1
            FIELDS.append((fx, fz, w, d, (i + j) % 3))
builtup = np.minimum(rect(*TOWN), rect(*BASE))
for n, (cx, cz) in VILLAGES.items():
    builtup = np.minimum(builtup, np.hypot(X - cx, Z - cz) - 24)
wood = np.clip(soft(34, 21) * 0.55 + soft(12, 22) * 0.32 + 0.25 * step(-100, -400, Z) + 0.35 * step(-120, -420, X) - 0.10, 0, 1.2)
wood *= step(6, 26, builtup) * step(8, 24, shore) * step(0.80, 0.9, up)
wood[field > 0] = 0
green = np.clip(0.50 + soft(20, 30) * 0.16 + soft(6, 31) * 0.07 + 0.20 * wood, 0, 1)
PLANTS = {}
taken = {}


def put(key, x, z, s, lift=0.0, tall=None, turn=None):
    y = at_fast(x, z)
    PLANTS.setdefault(key, []).append((x, y + lift, z, s, tall or s, R.uniform(0, math.tau) if turn is None else turn))


def at_fast(x, z):
    fx, fz = x - O, z - O
    ix, iz = int(fx), int(fz)
    tx, tz = fx - ix, fz - iz
    return float((h[iz, ix] * (1 - tx) + h[iz, ix + 1] * tx) * (1 - tz) + (h[iz + 1, ix] * (1 - tx) + h[iz + 1, ix + 1] * tx) * tz)


def apart(x, z, gap):
    c = (int(x // 4), int(z // 4))
    for i in range(-1, 2):
        for j in range(-1, 2):
            for (a, b) in taken.get((c[0] + i, c[1] + j), ()):
                if (a - x) ** 2 + (b - z) ** 2 < gap * gap:
                    return False
    taken.setdefault(c, []).append((x, z))
    return True


TRUNKS = []
for x, z in zip(R.uniform(-500, 500, 90000), R.uniform(-500, 460, 90000)):
    i, j = int(round(z - O)), int(round(x - O))
    if blocked[i, j] or road_d[i, j] < 1.8 or house_d[i, j] < 4.5 or off[i, j] < 6.5 or field[i, j] or h[i, j] < 1.2 or pave[i, j] > 0.1 or up[i, j] < 0.80:
        continue
    w = wood[i, j]
    u = R.random()
    if u < w * 0.34 and apart(x, z, 2.9 - w * 0.5):
        kind = "pine" if h[i, j] > 14 or R.random() < 0.6 else "olive"
        key = "places/" + (["pine_a", "pine_b", "pine_c"][R.integers(3)] if kind == "pine" else ["olive_a", "olive_b"][R.integers(2)])
        put(key, x, z, R.uniform(0.8, 1.2)); TRUNKS.append((x, z)); blocked[i, j] = 1
    elif u < 0.012 + 0.02 * (builtup[i, j] < 10) and builtup[i, j] > -40 and rect(*BASE)[i, j] > 2 and apart(x, z, 5.5):
        key = "places/" + (["olive_a", "olive_b"][R.integers(2)] if h[i, j] > 5 else ["palm_a", "palm_b"][R.integers(2)])
        put(key, x, z, R.uniform(0.85, 1.2)); TRUNKS.append((x, z)); blocked[i, j] = 1
    elif u < 0.035 + w * 0.05 and rect(*TOWN)[i, j] > 0 and rect(*BASE)[i, j] > 0 and apart(x, z, 1.8):
        s = R.uniform(1.0, 1.55)
        put("places/" + ["bush_a", "bush_b"][R.integers(2)], x, z, s, -0.12 * s); HIDES.append([round(x, 2), round(z, 2), round(1.05 * s, 2)])
    elif u > 0.9945 and apart(x, z, 3):
        s = R.uniform(0.8, 1.6)
        thing(["boulder_a", "boulder_c"][R.integers(2)], x, z, R.uniform(0, 360), s, -0.08 * s)
        COVER.append([round(x, 2), round(at(x, z), 2), round(z, 2), 0.8 * s, 0.7 * s, 0.0])
    elif 0.985 < u < 0.988 and h[i, j] < 16 and apart(x, z, 3):
        thing(["cactus_a", "cactus_b"][R.integers(2)], x, z, R.uniform(0, 360), R.uniform(0.8, 1.2))
    elif 0.95 < u < 0.965:
        put("props/" + ["rock_a", "rock_b"][R.integers(2)], x, z, R.uniform(0.2, 0.75), -0.04)
# Hedges of bushes along the roads and fields: somewhere to disappear.
for name, q in LINES.items():
    if name in ("runway", "quay", "back"):
        continue
    for i in range(0, len(q), 5):
        for s in (-1, 1):
            if R.random() < 0.20:
                d = q[min(i + 1, len(q) - 1)] - q[max(i - 1, 0)]
                n = np.array([-d[1], d[0]]) / (np.hypot(*d) + 1e-6)
                x, z = q[i] + n * s * R.uniform(5.5, 9)
                a, b = int(round(z - O)), int(round(x - O))
                if not blocked[a, b] and builtup[a, b] > 0 and off[a, b] > 6 and road_d[a, b] > 1.2 and house_d[a, b] > 3 and apart(x, z, 1.6):
                    t = R.uniform(1.1, 1.6)
                    put("places/" + ["bush_a", "bush_b"][R.integers(2)], x, z, t, -0.1 * t); HIDES.append([round(x, 2), round(z, 2), round(1.05 * t, 2)])
# Corn that hides a man, stubble, and rows of vines.
for fx, fz, w, d, kind in FIELDS:
    if kind < 2:
        for x in np.arange(fx - w + 0.4, fx + w, 0.62):
            for z in np.arange(fz - d + 0.4, fz + d, 0.62):
                put("places/tuft_a", x + R.uniform(-0.2, 0.2), z + R.uniform(-0.2, 0.2), R.uniform(1.35, 1.8), -0.02, R.uniform(1.7, 2.2))
        for x in np.arange(fx - w + 1.5, fx + w - 1, 2.6):
            for z in np.arange(fz - d + 1.5, fz + d - 1, 2.6):
                HIDES.append([round(float(x), 2), round(float(z), 2), 1.7])
    else:
        for x in np.arange(fx - w + 1, fx + w, 2.4):
            for z in np.arange(fz - d + 0.6, fz + d, 1.15):
                put("places/bush_b", x, z, R.uniform(0.5, 0.68), -0.1)
        blocked[int(fz - d - O):int(fz + d - O), :][:, :0] = 0
grass = np.clip(green - 0.34, 0, 1) * step(0.3, -0.5, road) * step(0.82, 0.9, up) * step(1.0, 3.5, shore) * (pave < 0.1) * (field == 0) * (off > 5) * (house_d > 1.2)
grass *= np.where(rect(*BASE) < 2, 0.15, 1.0)
clump = np.clip(soft(2.2, 40) * 0.8 + 0.35, 0, 1.6)
m = 1300000
gx_, gz_ = R.uniform(-506, 506, m), R.uniform(-506, 452, m)
gi, gj = np.rint(gz_ - O).astype(int), np.rint(gx_ - O).astype(int)
pick = R.random(m) < grass[gi, gj] * clump[gi, gj] * 1.5
for x, z in zip(gx_[pick], gz_[pick]):
    put("places/tuft_b" if R.random() < 0.8 else "places/tuft_c", x, z, R.uniform(0.8, 1.5))
print("tufts", int(pick.sum()))
for i in range(5200):
    x, z = R.uniform(-490, 490), R.uniform(-490, 440)
    a, b = int(round(z - O)), int(round(x - O))
    if grass[a, b] > 0.05 and builtup[a, b] > 4 and clump[a, b] > 0.7:
        for _ in range(7):
            put("places/tuft_a", x + R.normal(0, 0.55), z + R.normal(0, 0.55), R.uniform(0.9, 1.4), 0, R.uniform(1.2, 1.7))
        HIDES.append([round(x, 2), round(z, 2), 1.25])
    elif grass[a, b] > 0.1 and R.random() < 0.5:
        put("places/flower", x, z, R.uniform(0.8, 1.3))
blocked[(blocked == 0) & wet_river] = 2

# ---- Pictures ----
side = 2048
big = lambda a: map_coordinates(a, np.meshgrid((np.arange(side) + 0.5) / side * (N - 1), (np.arange(side) + 0.5) / side * (N - 1), indexing="ij"), order=1).clip(0, 1)
beds = np.maximum(step(5.6, 3.6, off + soft(3, 50) * 0.5) * (Z < 446), step(9, 1, shore) * (port < 0.5))
vill = np.zeros((N, N), np.float32)
for n, (cx, cz) in VILLAGES.items():
    vill = np.maximum(vill, step(26, 10, np.hypot(X - cx, Z - cz) + soft(5, 51) * 3) * 0.8)
vill = np.maximum(vill, step(6, 0, rect(*TOWN)) * 0.72 * (0.8 + 0.2 * soft(5, 52)))
vill = np.maximum(vill, step(8, 0, rect(*BASE)) * (0.42 + 0.25 * soft(7, 53)))
r = np.maximum(road, vill).clip(0, 1) * (1 - beds)
g = green * (1 - r * 0.9) * (1 - field * 0.7) * (1 - beds)
splat = np.stack([big(r), big(g), big(pave), big(beds)], 2)
Image.fromarray((splat * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(ROOT, "world", "splat_land.png"))
near = np.zeros((N, N), np.float32)
near[~houses] = 1.0
trunk = np.zeros((N, N), np.float32)
for x, z in TRUNKS:
    trunk[int(round(z - O)), int(round(x - O))] += 1
sky = 1 - 0.55 * np.clip(gaussian_filter(near, 1.1) * 1.5, 0, 1) - np.clip(gaussian_filter(trunk, 1.4) * 5.0, 0, 0.42)
for key, k in (("places/bush_a", 3.2), ("places/bush_b", 3.2), ("places/tuft_a", 0.6)):
    q = np.zeros((N, N), np.float32)
    for p in PLANTS.get(key, ()):
        q[int(round(p[2] - O)), int(round(p[0] - O))] += 1
    sky -= np.clip(gaussian_filter(q, 0.8) * k, 0, 0.4)
q = np.zeros((N, N), np.float32)
for t in THINGS:
    f = FOOT.get(t[0])
    if f and f[0]:
        q[int(round(t[3] - O)), int(round(t[1] - O))] += min(f[0] * f[1], 4) * 1.2
sky -= np.clip(gaussian_filter(q, 1.0), 0, 0.45)
curve = gaussian_filter(h, 5) - h
sky -= np.clip(curve * 0.35, 0, 0.35)
wetness = np.maximum(step(6.4, 4.2, off) * (Z < 446), step(4.0, 0.4, shore) * (port < 0.5) * (shore > -30))
ruts = np.zeros((N, N), np.float32)
detail = np.stack([big(sky.clip(0.25, 1)), big(wetness * 0.75), big(np.where(field > 0, 0.55 + 0.45 * np.sin(X * 2.6), 0) * 0.5)], 2)
# Two wheel lines on every road, drawn on the fine picture itself.
yy, xx = np.meshgrid((np.arange(side) + 0.5) / 2 + O, (np.arange(side) + 0.5) / 2 + O, indexing="ij")
for name, pts, wide in ROADS:
    if name in ("runway", "quay", "back") or wide < 1.6:
        continue
    mask = np.ones((side, side), bool)
    q = LINES[name]
    s = np.linspace(0, len(q) - 1, len(q) * 3)
    qx, qz = np.interp(s, np.arange(len(q)), q[:, 0]), np.interp(s, np.arange(len(q)), q[:, 1])
    mask[np.clip(((qz - O) * 2).astype(int), 0, side - 1), np.clip(((qx - O) * 2).astype(int), 0, side - 1)] = False
    d = distance_transform_edt(mask) / 2
    k = np.exp(-((d - 0.85) / 0.36) ** 2) * (1 - big(pave)) * 0.8
    detail[..., 2] = np.maximum(detail[..., 2], k)
Image.fromarray((detail.clip(0, 1) * 255 + 0.5).astype(np.uint8), "RGB").save(os.path.join(ROOT, "world", "detail_land.png"))

# ---- The banks reach under the first planks of the bridges ----
# The planks end 5.36 m from the middle. Where the earth stops before that there is a hole before a wall, and nobody comes across: tests/bridge.tscn.
# Done after the plants, so that no tree moves because of it.
for bx, bz in BRIDGES:
    h = np.where((np.abs(Z - bz) < 3.2) & (np.abs(X - bx) < 13) & (np.abs(X - bx) > 4.6), lvl[bz - O] + 1.73, h).astype(np.float32)
    gz2, gx2 = np.gradient(h)
    steep = (gx2 ** 2 + gz2 ** 2 > 1 / 0.72 ** 2 - 1) & (np.abs(X - bx) < 8) & (np.abs(Z - bz) < 5) & (np.abs(Z - bz) > 1.5)
    blocked[steep] = 1

# ---- Burnt out cars beside the roads. After the plants, so that no tree moves because of them. ----
W = np.random.default_rng(77)
wrecks = []
for name in [n for n in LINES if n not in ("runway", "quay", "back")]:
    q = LINES[name]
    for i in W.permutation(np.arange(12, max(len(q) - 12, 13)))[:60]:
        if i >= len(q) - 2 or len(q) < 60:
            break
        d = q[i + 1] - q[i - 1]; d = d / (np.hypot(*d) + 1e-6)
        side = -1 if W.random() < 0.5 else 1
        x, z = q[i] + np.array([-d[1], d[0]]) * side * W.uniform(4.6, 6.2)
        a, b = int(round(z - O)), int(round(x - O))
        if (blocked[a - 4:a + 5, b - 4:b + 5] == 1).any() or builtup[a, b] < 14 or house_d[a, b] < 12 or off[a, b] < 9 or shore[a, b] < 9 or up[a, b] < 0.93 or (road_d[a - 2:a + 3, b - 2:b + 3] < 0.4).any() or any(math.hypot(x - u, z - v) < 170 for u, v in wrecks):
            continue
        wrecks.append((x, z))
        thing("wreck_b" if len(wrecks) % 3 == 0 else "wreck_a", x, z, -math.degrees(math.atan2(d[1], d[0])) + 90 + W.uniform(-28, 28))
        break
print("wrecks", len(wrecks))

# ---- For the rules ----
h.tofile(os.path.join(OUT, "heights.bin"))
blocked.tofile(os.path.join(OUT, "blocked.bin"))
on_road = (road_d < 0.4) | (pave > 0.4) | (rect(140, -340, 392, -286) < 1)
(np.array(Image.fromarray(on_road[:1024, :1024].astype(np.uint8) * 255).resize((256, 256), Image.BOX)) > 90).astype(np.uint8).tofile(os.path.join(OUT, "road.bin"))
lvl.astype(np.float32).tofile(os.path.join(OUT, "river.bin"))
rx.astype(np.float32).tofile(os.path.join(OUT, "river_x.bin"))
index = {}
raw = []
n = 0
for key, list_ in PLANTS.items():
    a = np.array(list_, np.float32)
    # A picture on fingers of the rules' 4x3 numbers for each plant.
    c, s = np.cos(a[:, 5]), np.sin(a[:, 5])
    zero = np.zeros(len(a), np.float32)
    buf = np.stack([c * a[:, 3], zero, s * a[:, 3], a[:, 0], zero, a[:, 4], zero, a[:, 1], -s * a[:, 3], zero, c * a[:, 3], a[:, 2]], 1).astype(np.float32)
    cx, cz = ((a[:, 0] - O) // CHUNK).astype(int), ((a[:, 2] - O) // CHUNK).astype(int)
    for ch in sorted(set(zip(cx.tolist(), cz.tolist()))):
        m = (cx == ch[0]) & (cz == ch[1])
        q = buf[m]
        q = q[R.permutation(len(q))]
        index.setdefault("%d_%d" % ch, {})[key] = [n, q.size]
        raw.append(q.ravel()); n += q.size
np.concatenate(raw).tofile(os.path.join(OUT, "plants.bin"))
trunks = {}
for x, z in TRUNKS:
    trunks.setdefault("%d_%d" % ((x - O) // CHUNK, (z - O) // CHUNK), []).append([round(x, 2), round(at_fast(x, z), 2), round(z, 2)])


def spot(x, z):
    """The nearest free square."""
    for r in range(0, 9):
        for a in range(-r, r + 1):
            for b in range(-r, r + 1):
                if max(abs(a), abs(b)) == r and free(x + a, z + b) and house_d[int(z + b - O), int(x + a - O)] > 0.5:
                    return [int(round(x + a)), int(round(z + b))]
    raise SystemExit("no room at %s %s" % (x, z))


ZONES = {}
for n, (cx, cz) in VILLAGES.items():
    ZONES[n] = {"kind": "village", "at": [cx, cz], "r": 34, "spots": [spot(cx + a, cz + b) for a, b in ((4, -9), (-9, 6), (10, 9), (-12, -8), (13, -2), (0, 13), (3, 3))]}
ZONES["harbour"]["spots"] = [spot(-330 + a, 384 + b) for a, b in ((4, -9), (-9, 6), (12, 4))]
ZONES["town"] = {"kind": "town", "at": [60, 330], "r": 82, "spots": [spot(*p) for p in ((60, 256), (57, 280), (63, 300), (30, 285), (100, 285), (52, 330), (68, 326), (60, 340), (20, 330), (100, 330), (124, 330), (60, 366), (30, 385), (90, 385), (60, 390), (120, 386))]}
ZONES["base"] = {"kind": "base", "at": [255, -304], "r": 150, "spots": [spot(*p) for p in ((250, -275), (260, -275), (268, -280), (230, -290), (204, -286), (176, -286), (190, -312), (150, -326), (294, -294), (310, -294), (284, -312), (330, -290), (350, -290), (372, -290), (340, -322), (380, -338), (230, -340), (300, -340))]}
for i, (x, z, d) in enumerate(POSTS):
    a, b = turned(0, 4, d)
    ZONES["post%d" % i] = {"kind": "post", "at": [x, z], "r": 18, "spots": [spot(x + a, z + b), spot(x + a * 1.8 + 2, z + b * 1.8), spot(x - a, z - b)]}
for i, (x, z) in enumerate(FARMS):
    ZONES["farm%d" % i] = {"kind": "farm", "at": [x, z], "r": 14, "spots": [spot(x, z + 7)]}
for i, (x, z) in enumerate(RUINS):
    ZONES["ruin%d" % i] = {"kind": "ruin", "at": [x, z], "r": 14, "spots": [spot(x + 4, z + 6)]}
VEHICLES = [["jeep", *spot(70, 372)], ["jeep", *spot(244, -278)], ["jeep", *spot(216, -290)], ["jeep", *spot(2, 112)], ["truck", *spot(110, 388)], ["truck", *spot(306, -290)], ["truck", *spot(196, -284)], ["motorbike", *spot(46, 345)], ["motorbike", *spot(-28, -40)], ["motorbike", *spot(338, 56)], ["motorbike", *spot(150, 280)],
            ["mule", *spot(-322, 372)], ["mule", *spot(-292, -8)], ["mule", *spot(-262, -326)], ["mule", *spot(-52, 208)], ["mule", *spot(118, 158)], ["mule", *spot(-222, 258)], ["mule", *spot(248, 28)]]
# What can be looked through under the open sky: [what, x, y, z, turn, half its width, half its depth]. Only where a man can get to it.
from scipy.ndimage import label
OUTSIDE = {"well": "well", "boat_a": "boat", "boat_b": "boat", "haystack": "haystack", "house_ruin_a": "ruin", "house_ruin_b": "ruin", "house_ruin_c": "ruin", "cart": "cart", "stall_a": "stall", "stall_b": "stall",
           "tent_a": "tent", "tent_b": "tent", "wreck_a": "wreck", "wreck_b": "wreck", "barrel": "barrel", "crate_ammo": "crate_ammo"}
lab, cnt = label(blocked != 1)
home = lab[300 - O + 0, -392 - O] or lab[ZONES["harbour"]["spots"][0][1] - O, ZONES["harbour"]["spots"][0][0] - O]
OUTDOOR = []
for t in THINGS:
    if t[0] not in OUTSIDE:
        continue
    a, b = FOOT[t[0]]; a, b = a * t[5], b * t[5]
    ok = False
    for u in np.arange(-a - 1.0, a + 1.01, 0.5):
        for v in np.arange(-b - 1.0, b + 1.01, 0.5):
            if abs(u) < a and abs(v) < b:
                continue
            p, q = turned(u, v, t[4])
            ok = ok or lab[int(round(t[3] + q - O)), int(round(t[1] + p - O))] == home
    if ok:
        # A boat beside a pier: he leans over to it.
        lean = 0.6 if t[0].startswith("boat") else 0.0
        OUTDOOR.append([OUTSIDE[t[0]], t[1], t[2], t[3], t[4], round(a + lean, 2), round(b + lean, 2)])
    else:
        print("NOT REACHED OUTSIDE", t[:4])
json.dump({
    "outdoor": OUTDOOR,
    "origin": [O, O], "size": [N, N], "things": THINGS, "wire": WIRE, "index": index, "trunks": trunks, "cover": COVER, "hides": HIDES, "zones": ZONES, "vehicles": VEHICLES,
    "houses": [[n, x, round(y, 3), z, d, zone] for (n, x, z, d, zone), y in zip(HOUSES, FLOOR)], "buildings": B, "roads": {k: np.round(v[::4], 1).tolist() for k, v in LINES.items() if k not in ("quay", "back", "runway")},
    "bridges": [[bx, bz, float(lvl[bz - O] + 1.75)] for bx, bz in BRIDGES], "piers": PIERS, "camp": spot(-392, 300), "crows": [[x + 5, z + 4] for x, z in RUINS] + [[x + 6, z + 5] for x, z in FARMS[::2]], "goats": [[[x - 11, z + 9], 3] for x, z in FARMS[1::2]],
}, open(os.path.join(OUT, "land.json"), "w"), default=float)

# How the free ground hangs together: every place must be reachable on foot from the first camp.
for n, q in ZONES.items():
    for x, z in q["spots"]:
        if lab[z - O, x - O] != home:
            print("CUT OFF", n, x, z)
for n, x, z, deg, zone in HOUSES:
    for l in B[n]["loot"]:
        a, b = turned(l[0], l[1], deg)
        if lab[int(round(z + b - O)), int(round(x + a - O))] != home:
            # On a table or a shelf: from a step before it.
            near = [lab[int(round(z + b + j - O)), int(round(x + a + i - O))] for i in (-1, 0, 1) for j in (-1, 0, 1)]
            if home not in near:
                print("FIND NOT REACHED", n, x, z, l)
    for s in B[n]["stuff"]:
        if len(s) < 6:
            continue
        # Before everything that can be opened there must be room to stand.
        t = math.radians(s[3]); ok = False
        for far in (0.7, 0.9, 1.1, 1.3):
            for side in (0.0, -0.5, 0.5):
                a, b = turned(s[1] + math.sin(t) * far + math.cos(t) * side, s[2] + math.cos(t) * far - math.sin(t) * side, deg)
                ok = ok or lab[int(round(z + b - O)), int(round(x + a - O))] == home
        if not ok:
            print("BOX NOT REACHED", n, x, z, s)
shade = np.clip(0.55 + (-gx * 0.5 - gz * 0.4), 0.2, 1)
view = np.stack([0.55 + 0.25 * r - 0.15 * green, 0.50 + 0.1 * r + 0.05 * green, 0.38 + 0.1 * r], 2) * shade[..., None]
view[h < 0] = (0.2, 0.35, 0.45); view[wet_river] = (0.25, 0.4, 0.5); view[pave > 0.5] = (0.6, 0.6, 0.62); view[~houses] = (0.85, 0.45, 0.3); view[(trunk > 0)] = (0.12, 0.25, 0.1); view[field > 0] = view[field > 0] * 0.6 + np.array((0.4, 0.35, 0.1))
Image.fromarray((view.clip(0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "view.png"))
print("things", len(THINGS), "trees", len(TRUNKS), "hides", len(HIDES), "cover", len(COVER), "plants", n and sum(len(v) for v in PLANTS.values()), "height", h.min(), h.max(), "blocked", (blocked == 1).mean())

print("Now draw the map sheets again: godot --headless -s tools/godot/dump_maps.gd && python3 tools/make_maps.py land")
