"""The open world's houses, town, airfield and vehicles.

    python3 tools/blender/build_town.py [name ...]
A house is two models: <name> is what you walk through, <name>_top what is lifted off while you are inside.
tools/land/buildings.json says where the walls, doors and finds are; tools/land/make_land.py and the game read it.
Rules: walls stand on whole metres from the middle, doors are 1.7 m wide and centred on a whole metre,
so the one-metre map of free ground runs through every door. In the lists, x is right and z is out of the front door.
"""
import json
import math
import os
import sys
import bpy
from mathutils import Matrix, Vector, noise
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_places import ROOT, Kit, blob as _blob

INFO = os.path.join(ROOT, "tools", "land", "buildings.json")
H = 2.7
DOOR = 0.85


def blob(k, at, size, m, turn=None, rows=4, n=8, shade=1.0, dark=0.0):
    """Like the valley's, but the shade may be a colour."""
    n0 = len(k.bm.faces)
    _blob(k, at, size, m, turn, rows, n, 1.0 if isinstance(shade, tuple) else shade, dark)
    if isinstance(shade, tuple):
        for f in list(k.bm.faces)[n0:]:
            for l in f.loops:
                q = l[k.col]
                l[k.col] = (q[0] * shade[0], q[1] * shade[1], q[2] * shade[2], 1)


def tone(c, k=1.0):
    return (c[0] * k, c[1] * k, c[2] * k)


LIME, CREAM, OCHRE, ROSE, BLUE, GREY, EARTH = (1.10, 1.08, 1.02), (1.06, 0.97, 0.80), (1.02, 0.80, 0.53), (1.04, 0.80, 0.68), (0.70, 0.88, 1.0), (0.80, 0.82, 0.82), (0.86, 0.72, 0.56)


class House:
    def __init__(self, name, w, d, seed, out=LIME, inner=LIME, m="lime", m_in="lime", h=H, foot=None, floor="tiles_floor"):
        self.name, self.w, self.d, self.h = name, w, d, h
        self.k, self.top = Kit(seed), Kit(seed + 50)
        self.out, self.inner, self.m, self.m_in, self.foot = out, inner, m, m_in, foot
        self.boxes, self.doors, self.loot, self.stuff, self.lamps = [], [], [], [], []
        x, y = w / 2, d / 2
        k = self.k
        fl = {"tiles_floor": ("concrete", (1.15, 0.98, 0.82)), "earth": ("earth", (1.15, 1.1, 1.0)), "wood": ("wood", (0.85, 0.80, 0.75)), "concrete": ("concrete", (1.0, 1.0, 0.98))}[floor]
        n, q = max(int(w / 2), 1), max(int(d / 2), 1)
        for i in range(n):
            for j in range(q):
                x0, x1, y0, y1 = -x + w * i / n, -x + w * (i + 1) / n, -y + d * j / q, -y + d * (j + 1) / q
                k.face([k.bm.verts.new(p) for p in ((x0, y0, 0.05), (x1, y0, 0.05), (x1, y1, 0.05), (x0, y1, 0.05))], fl[0], shade=fl[1])

    def wall(self, a, b, holes=(), thick=0.30, h=None, both=False, kit=None, z0=-0.5):
        """From a to b (whole metres), the outside on the right. holes: (middle, 'door' | 'win' | 'wide' | (from, to, sill, top))."""
        k = kit or self.k
        h = h or self.h
        A, B = Vector((*a, 0)), Vector((*b, 0))
        L = (B - A).length
        d = (B - A) / L
        n = Vector((-d.y, d.x, 0))
        w = thick / 2
        cut = []
        for c in holes:
            if len(c) == 2:
                m, what = c
                cut.append({"door": (m - DOOR, m + DOOR, -0.5, 2.15), "win": (m - 0.5, m + 0.5, 1.0, 2.05), "wide": (m - 1.5, m + 1.5, -0.5, 2.3)}[what])
                if what != "win" and kit is None:
                    p = A + d * m
                    self.doors.append([round(p.x, 2), round(-p.y, 2)])
            else:
                cut.append(c)
                if c[2] <= 0 and kit is None:
                    p = A + d * ((c[0] + c[1]) / 2)
                    self.doors.append([round(p.x, 2), round(-p.y, 2)])
        ext = w if not both else 0.0
        xs = sorted(set([-ext, L + ext] + [float(i) for i in range(1, int(L))] + [c[0] for c in cut] + [c[1] for c in cut]))
        P = lambda x, s, z: A + d * x + n * (s * w) + Vector((0, 0, z))
        def quad(p, m, uv, shade):
            k.face([k.bm.verts.new(q) for q in p], m, uv, shade=shade)
        mi, ti = (self.m_in, self.inner)
        mo, to = (self.m_in, self.inner) if both else (self.m, self.out)
        for x0, x1 in zip(xs, xs[1:]):
            if x1 - x0 < 0.02:
                continue
            spans = [(z0, h)]
            for c in cut:
                if x0 >= c[0] - 1e-3 and x1 <= c[1] + 1e-3:
                    spans = [s for s in ((z0, c[2]), (c[3], h)) if s[1] > s[0] + 0.02]
            for lo, hi in spans:
                bands = [lo] + [z for z in (0.45, 1.5) if lo < z < hi] + [hi]
                for z, zz in zip(bands, bands[1:]):
                    wear = 0.94 + 0.10 * noise.noise(Vector((x0 * 0.5 + a[0], z * 0.6, a[1] + 3)))
                    foot = zz <= 0.46 and self.foot and not both
                    quad((P(x0, -1, z), P(x1, -1, z), P(x1, -1, zz), P(x0, -1, zz)), "stone" if foot else mo, ((x0, z), (x1, z), (x1, zz), (x0, zz)), tone((1, 1, 1) if foot else to, wear))
                    quad((P(x1, 1, z), P(x0, 1, z), P(x0, 1, zz), P(x1, 1, zz)), mi, ((x1, z), (x0, z), (x0, zz), (x1, zz)), tone(ti, 0.92))
                quad((P(x0, -1, hi), P(x1, -1, hi), P(x1, 1, hi), P(x0, 1, hi)), mo, ((x0, 0), (x1, 0), (x1, thick), (x0, thick)), tone(to, 0.85))
                if lo > 0:
                    quad((P(x0, 1, lo), P(x1, 1, lo), P(x1, -1, lo), P(x0, -1, lo)), mo, ((x0, 0), (x1, 0), (x1, thick), (x0, thick)), tone(to, 0.6))
        turn = math.atan2(d.y, d.x)
        for x in ([-ext, L + ext] if not both else []) + [e for c in cut for e in c[:2]]:
            c = next((c for c in cut if x in c[:2]), None)
            lo, hi = (max(c[2], z0), c[3]) if c else (z0, h)
            s = 1 if (c and x == c[0]) or (not c and x > 0) else -1
            p = [P(x, -1, lo), P(x, 1, lo), P(x, 1, hi), P(x, -1, hi)]
            quad(p if s > 0 else p[::-1], mo, [(0, lo), (thick, lo), (thick, hi), (0, hi)][::s], tone(to, 0.8))
        # Frames, shutters thrown open, and a leaf of the door against the wall.
        for c in cut:
            mid, wide = (c[0] + c[1]) / 2, c[1] - c[0]
            at = lambda x, s, z: tuple(P(x, 0, z) + n * s)
            if c[2] > 0:
                k.box((wide + 0.16, 0.10, 0.08), at(mid, -w - 0.03, c[2] - 0.03), "stone", (0, 0, turn), shade=1.0)
                if not both:
                    for s in (-1, 1):
                        k.box((0.46, 0.05, c[3] - c[2] + 0.04), at(mid + s * (wide / 2 + 0.27), -w - 0.04, (c[2] + c[3]) / 2), "painted", (0, 0, turn), shade=self.shut)
            elif wide < 2.0:
                k.box((wide + 0.24, thick + 0.06, 0.12), at(mid, 0, c[3] + 0.05), "wood", (0, 0, turn), shade=0.8)
                for s in (-1, 1):
                    k.box((0.09, thick + 0.05, c[3]), at(mid + s * (wide / 2 + 0.03), 0, c[3] / 2), "wood", (0, 0, turn), shade=0.75)
                if not both:
                    k.box((0.07, wide - 0.1, 2.05), at(c[0] - 0.02, w + wide / 2 - 0.1, 1.05), "painted", (0, 0, turn), shade=self.shut)
        if kit is None:
            # Doors are open, windows are only a sill: bullets and eyes pass over it, people do not.
            run = [(-ext, L + ext, h)]
            for c in sorted(cut):
                run = run[:-1] + [(run[-1][0], c[0], h)] + ([(c[0], c[1], c[2])] if c[2] > 0 else []) + [(c[1], run[-1][1], h)]
            for r0, r1, high in run:
                if r1 - r0 > 0.05:
                    m = A + d * ((r0 + r1) / 2)
                    across = abs(d.x) > 0.5
                    self.boxes.append([round(m.x, 2), round(-m.y, 2), round((r1 - r0) if across else thick, 2), round(thick if across else (r1 - r0), 2), high])

    shut = (0.30, 0.48, 0.62)

    def around(self, front=(), right=(), back=(), left=(), **o):
        x, y = self.w / 2, self.d / 2
        self.wall((-x, -y), (x, -y), front, **o)
        self.wall((x, -y), (x, y), right, **o)
        self.wall((x, y), (-x, y), back, **o)
        self.wall((-x, y), (-x, -y), left, **o)

    def put(self, what, x, z, deg=0.0, y=0.05, solid=None, holds=None):
        """Furniture. solid: half sizes that stand in the way. holds: it can be opened, and this table of scripts/loot.gd says what is in it."""
        self.stuff.append([what, x, z, deg, y] + ([holds] if holds else []))
        if solid:
            self.boxes.append([x, z, solid[0] * 2, solid[1] * 2, solid[2] if len(solid) > 2 else 0.9])

    def find(self, x, z, kind, y=0.05):
        """One thing that lies in the open, on a table or a shelf."""
        self.loot.append([x, z, kind, y])

    # Roofs
    def flat(self, z=None, m="roof_clay", rim=0.45, tint=None):
        k, z = self.top, z or self.h
        x, y = self.w / 2 + 0.12, self.d / 2 + 0.12
        tint = tint or tone(self.out, 0.9)
        k.sheet(lambda u, v: Vector(((u - 0.5) * 2 * x, (v - 0.5) * 2 * y, z + 0.14 + noise.noise(Vector((u * 4, v * 4, self.w))) * 0.04)), 5, 4, m, 4)
        for a, b in (((-x, -y), (x, -y)), ((x, -y), (x, y)), ((x, y), (-x, y)), ((-x, y), (-x, -y))):
            L = math.hypot(b[0] - a[0], b[1] - a[1])
            k.box((L + 0.2, 0.22, rim + 0.2), ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, z + rim / 2), self.m, (0, 0, math.atan2(b[1] - a[1], b[0] - a[0])), shade=tint)
        self.high = z + rim

    def beams(self, z=None):
        z = z or self.h
        for i in range(int(self.w)):
            self.top.tube([(-self.w / 2 + 0.5 + i, -self.d / 2 - 0.35, z - 0.1), (-self.w / 2 + 0.5 + i, self.d / 2 + 0.35, z - 0.1)], 0.07, "wood", 5, True, 0.7)

    def upper(self, wins, z=None, h=2.6, balcony=None):
        """A second floor nobody walks in: only its face."""
        z = z or self.h
        keep, self.foot = self.foot, None
        x, y = self.w / 2, self.d / 2
        n = len(wins)
        for (a, b), ws in zip((((-x, -y), (x, -y)), ((x, -y), (x, y)), ((x, y), (-x, y)), ((-x, y), (-x, -y))), wins + [[]] * (4 - n)):
            before = len(self.boxes)
            self.wall(a, b, [(m - 0.45, m + 0.45, z + 0.7, z + 2.0) for m in ws], kit=self.top, z0=z, h=z + h)
            for m in ws:
                A, B = Vector((*a, 0)), Vector((*b, 0))
                d = (B - A).normalized()
                p = A + d * m
                self.top.box((0.92, 0.04, 1.34), (p.x, p.y, z + 1.35), "glass", (0, 0, math.atan2(d.y, d.x)))
            del self.boxes[before:]
        self.top.box((self.w + 0.42, self.d + 0.42, 0.14), (0, 0, z), self.m, shade=tone(LIME, 0.95))
        self.foot = keep
        if balcony is not None:
            k = self.top
            k.box((2.4, 1.0, 0.12), (balcony, -y - 0.5, z + 0.05), "stone")
            for i in range(9):
                k.tube([(balcony - 1.15 + i * 0.2875, -y - 0.95, z + 0.1), (balcony - 1.15 + i * 0.2875, -y - 0.95, z + 0.95)], 0.013, "dark", 4)
            k.box((2.4, 0.05, 0.05), (balcony, -y - 0.95, z + 0.97), "dark")
        return z + h

    def gable(self, z=None, m="tiles", rise=1.5, over=0.45, along="x", ends=True):
        k, z = self.top, z or self.h
        x, y = (self.w / 2, self.d / 2) if along == "x" else (self.d / 2, self.w / 2)
        turn = (lambda p: Vector(p)) if along == "x" else (lambda p: Vector((-p[1], p[0], p[2])))
        slope = rise / y
        for s in (-1, 1):
            f = lambda u, v, s=s: turn(((u - 0.5) * 2 * (x + over) * s * -1, s * (y + over) * (1 - v), z - over * slope + (rise + over * slope) * v + 0.10))
            k.sheet(f, 6, 3, m, 1, False)
            for fc in list(k.bm.faces)[-18:]:
                for l in fc.loops:
                    p = l.vert.co if along == "x" else Vector((l.vert.co.y, -l.vert.co.x, l.vert.co.z))
                    l[k.uv].uv = (p.x, p.y * math.hypot(1, slope))
            g = lambda u, v, s=s: f(1 - u, v) - Vector((0, 0, 0.07))
            k.sheet(g, 3, 1, "wood", 3, False)
        k.tube([turn((-x - over, 0, z + rise + 0.12)), turn((x + over, 0, z + rise + 0.12))], 0.09, m, 6, True)
        if ends:
            for s in (-1, 1):
                p = [turn((s * (x + 0.02), -y * s, z)), turn((s * (x + 0.02), y * s, z)), turn((s * (x + 0.02), 0, z + rise))]
                k.face([k.bm.verts.new(q) for q in p], self.m, [(-y, 0), (y, 0), (0, rise)], shade=tone(self.out, 0.95))
        self.high = z + rise

    def done(self):
        if not os.environ.get("PLAN_ONLY"):
            self.k.save(self.name)
            self.top.save(self.name + "_top")
        info = json.load(open(INFO)) if os.path.exists(INFO) else {}
        info[self.name] = {"w": self.w, "d": self.d, "h": self.h, "high": round(self.high, 2), "walls": self.boxes, "doors": self.doors, "loot": self.loot, "stuff": self.stuff}
        json.dump(info, open(INFO, "w"), indent=0, sort_keys=True)


BED, SHELF, CAB, TABLE, DESK = (0.45, 1.0, 0.7), (0.65, 0.3, 2.0), (0.6, 0.32, 1.1), (0.6, 0.6, 0.8), (0.95, 0.45, 0.8)
SAFE = (0.31, 0.26, 0.8)
DRESS, DRAW, NIGHT, LOCK, FOOT = (0.42, 0.28, 2.0), (0.58, 0.32, 0.8), (0.24, 0.24, 0.6), (0.47, 0.25, 1.9), (0.41, 0.26, 0.4)


# The houses of each village: what the walls are made of, their colour, their shutters, and the roof.
STYLES = {
    "": None,
    "_s": {"m": "stone", "out": (0.98, 0.95, 0.90), "shut": (0.34, 0.24, 0.16), "roof": "gable", "of": "tiles"},
    "_m": {"m": "roof_clay", "out": (0.98, 0.74, 0.52), "shut": (0.30, 0.46, 0.44), "roof": "mud"},
    "_b": {"m": "lime", "out": LIME, "shut": (0.09, 0.26, 0.62), "roof": "blue"},
}


def _style(b, how, rise):
    """The roof, by the ways of the village."""
    q = STYLES[how]
    if q is None:
        b.beams(); b.flat()
    elif q["roof"] == "gable":
        b.gable(m=q["of"], rise=rise, over=0.5)
        # A chimney.
        b.top.box((0.6, 0.6, 1.5), (b.w * 0.28, b.d * 0.18, b.h + rise + 0.1), "stone", shade=0.9); b.top.box((0.76, 0.76, 0.12), (b.w * 0.28, b.d * 0.18, b.h + rise + 0.88), "stone")
    elif q["roof"] == "mud":
        b.beams(); b.flat(rim=0.22, m="roof_clay", tint=tone(q["out"], 0.95))
        for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            b.top.tube([(x * b.w / 2, y * b.d / 2, b.h - 0.1), (x * b.w / 2, y * b.d / 2, b.h + 0.75)], [0.30, 0.10], "roof_clay", 6, True, q["out"])
    else:
        b.flat(rim=0.5, tint=LIME)
        # A blue band under the roof and one along the ground.
        for z, t in ((b.h + 0.30, 0.22), (0.24, 0.44)):
            for a in range(4):
                w = b.w if a % 2 == 0 else b.d
                o = (b.d if a % 2 == 0 else b.w) / 2 + (0.25 if z > 1 else 0.158)
                r = a * math.pi / 2
                if z > 1:
                    b.top.box((w + 0.55, 0.05, t), (math.sin(r) * o, -math.cos(r) * o, z), "painted", (0, 0, r), shade=(0.30, 0.52, 0.92))
                elif a:
                    b.k.box((w + 0.30, 0.02, t), (math.sin(r) * o, -math.cos(r) * o, z), "painted", (0, 0, r), shade=(0.30, 0.52, 0.92))
    b.done()


def home_a(how=""):
    q = STYLES[how]
    b = House("home_a" + how, 6, 6, 1, q["out"] if q else LIME, CREAM, q["m"] if q else "lime", foot=how in ("", "_s"), floor="earth")
    b.shut = q["shut"] if q else (0.26, 0.44, 0.62)
    b.around([(3, "door")], [(3, "win")], [], [(3, "win")])
    b.put("bed", -2.2, -1.6, 0, solid=BED); b.put("cabinet", 2.0, -2.55, 0, solid=CAB, holds="kitchen"); b.put("nightstand", -1.35, -2.6, 0, solid=NIGHT, holds="bedroom"); b.put("jar", 2.4, 2.4); b.put("basket", -2.3, 2.2, 60, holds="basket")
    b.find(1.75, -2.5, "kitchen", 1.23)
    _style(b, how, 1.5)


def home_b(how=""):
    q = STYLES[how]
    b = House("home_b" + how, 10, 8, 2, q["out"] if q else EARTH, CREAM, q["m"] if q else "lime", foot=how in ("", "_s"), floor="earth")
    b.shut = q["shut"] if q else (0.42, 0.52, 0.34)
    b.around([(3, "door"), (8, "win")], [(4, "win")], [(2, "win"), (7, "win")], [(4, "win")])
    b.wall((1, -4), (1, 4), [(4, "door")], both=True, thick=0.22)
    b.put("bed", 4.2, -2.4, 0, solid=BED); b.put("drawers", 2.2, -3.5, 0, solid=DRAW, holds="bedroom"); b.put("stove", -4.2, -3.2, 0, solid=(0.3, 0.3)); b.put("table", -2.0, -2.2, 0, solid=(0.8, 0.8)); b.put("dresser", 0.3, -3.52, 0, solid=DRESS, holds="kitchen"); b.put("suitcase", 4.55, 0.4, -90, holds="suitcase"); b.put("jar", -4.4, 3.2); b.put("sack_bag", 4.3, 2.8, 30); b.put("sack_bag", 3.9, 3.2, 80); b.put("bench", -4.4, 0.6, 90)
    b.find(-2.1, -1.8, "kitchen", 0.80)
    _style(b, how, 1.9)


def townhouse(name, out, shut, seed, roof):
    b = House(name, 10, 8, seed, out, CREAM, foot=True)
    b.shut = shut
    b.around([(5, "door"), (2, "win"), (8, "win")], [(3, "win")], [(5, "door"), (8, "win")], [(4, "win")])
    b.wall((-1, 4), (-1, -1), [(2, "door")], both=True, thick=0.2)
    b.wall((-5, -1), (-1, -1), [], both=True, thick=0.2)
    b.put("cabinet", 4.55, 2.6, -90, solid=(0.32, 0.6, 1.1), holds="hall"); b.put("dresser", 2.4, -3.52, 0, solid=DRESS, holds="kitchen"); b.put("nightstand", -3.35, -3.6, 0, solid=NIGHT, holds="bedroom"); b.put("table", 3.0, -0.2, 90, solid=(0.8, 0.8)); b.put("chair", 4.3, -0.4, 200); b.put("bed", -4.2, -2.4, 0, solid=BED); b.put("drawers", -2.3, -3.5, 0, solid=DRAW, holds="bedroom"); b.put("shelf", -4.0, 3.4, 180, solid=SHELF); b.put("suitcase", 4.4, -3.5, 10, holds="suitcase")
    b.find(2.8, 0.1, "kitchen", 0.80); b.find(-3.8, 3.35, "hall", 0.96)
    z = b.upper([[2, 5, 8], [2, 6], [2, 5, 8], [2, 6]], balcony=0.0)
    if roof == "tiles":
        b.gable(z)
    else:
        b.flat(z, rim=0.55)
    b.done()


def shop():
    b = House("shop", 8, 8, 7, OCHRE, LIME, foot=True)
    b.shut = (0.30, 0.42, 0.28)
    b.around([(4, "wide")], [(4, "win")], [(2, "door")], [])
    b.k.box((3.0, 0.7, 1.0), (1.5, 0.0, 0.52), "wood", shade=0.9); b.boxes.append([1.5, 0.0, 3.0, 0.7, 1.0])
    b.k.sheet(lambda u, v: Vector((-2.0 + u * 4.0, -4.1 - v * 1.3, 2.65 - v * 0.5 - 0.05 * math.sin(u * math.pi * 6) * v)), 12, 2, "cloth_red", 3)
    for i, zz in ((-3.4, 1), (-3.4, 3)):
        b.put("shelf", i, -zz + 1.0, 90, solid=(0.3, 0.65, 2.0), holds="shop")
        for y in (0.39, 0.67, 0.96, 1.27):
            for q in (-0.42, 0.05, 0.40):
                if (q * 100 + y * 10 + zz) % 3 < 1.7:
                    b.put("it_can", i - 0.05, -zz + 1.0 + q, 60 + q * 200 + y * 90, y + 0.01)
    b.put("shelf", 0.1, -3.5, 0, solid=SHELF, holds="shop"); b.put("shelf", -1.4, -3.5, 0, solid=SHELF); b.put("sack_bag", 3.3, 2.8, 20); b.put("sack_bag", 3.2, 2.4, 75, 0.2); b.put("crate_wood", -3.2, 3.2, 186, solid=(0.4, 0.3, 0.6), holds="crate"); b.put("it_can", 1.0, 0.0, 30, 1.03)
    b.find(2.2, 0.0, "shop", 1.03); b.find(-1.4, -3.45, "shop", 0.96)
    z = b.upper([[2, 6], [4], [2, 6], [4]])
    b.gable(z, along="y"); b.done()


def clinic():
    b = House("clinic", 12, 8, 9, LIME, LIME, foot=True)
    b.shut = (0.75, 0.75, 0.72)
    b.around([(6, "door"), (2, "win"), (10, "win")], [(4, "win")], [(2, "win"), (6, "win"), (10, "win")], [(4, "win")])
    b.wall((2, -4), (2, 4), [(4, "door")], both=True, thick=0.2)
    b.wall((-2, 4), (-2, -4), [(4, "door")], both=True, thick=0.2)
    for y, z in ((-2.4, 0), (1.9, 0)):
        b.put("bed", 5.2, y, 0, solid=BED)
    b.put("bed", 3.2, -2.4, 0, solid=BED); b.put("nightstand", 4.2, 3.55, 180, solid=NIGHT, holds="medical"); b.put("desk", -4.4, -0.2, 0, solid=DESK, holds="desk"); b.put("cabinet", -5.6, 1.6, 90, solid=(0.32, 0.6, 1.1), holds="medical"); b.put("drawers", -3.0, -3.5, 0, solid=DRAW, holds="medical"); b.put("bench", 0.0, -3.4, 0, solid=(0.55, 0.25, 0.8)); b.put("medical_box", -4.8, -0.15, 12, 0.78, holds="medbox")
    # A red mark over the door, so it is read from far away.
    b.top.box((0.9, 0.06, 0.28), (0, -4.2, 3.35), "fruit"); b.top.box((0.28, 0.06, 0.9), (0, -4.2, 3.35), "fruit")
    b.find(0.2, -3.35, "medical", 0.52)
    b.flat(rim=1.15); b.done()


def barracks():
    b = House("barracks", 14, 6, 11, GREY, LIME, foot=True, floor="wood")
    b.shut = (0.30, 0.34, 0.22)
    b.around([(7, "door"), (3, "win"), (11, "win")], [(3, "door")], [(3, "win"), (7, "win"), (11, "win")], [(3, "win")])
    for x in (-6.0, -4.0, -2.0, 2.0, 4.0):
        b.put("bed", x, -1.85, 0, solid=BED)
    b.put("desk", -5.0, 2.2, 180, solid=DESK, holds="army_desk"); b.put("crate_ammo", 3.4, 2.45, 180, solid=(0.65, 0.28, 0.5), holds="ammo")
    b.put("locker", 5.35, -2.58, 0, solid=LOCK, holds="locker"); b.put("locker", 6.33, -2.58, 0, solid=LOCK, holds="locker")
    for x in (-4.0, 2.0):
        b.put("crate_old", x, -0.52, 0, solid=FOOT, holds="footlocker")
    b.put("strongbox", 0.0, -2.62, 0, solid=SAFE, holds="strongbox")
    b.find(-5.4, 2.2, "army_desk", 0.78)
    b.gable(m="tin", rise=1.3); b.done()


def hangar():
    b = House("hangar", 20, 18, 13, GREY, GREY, "concrete", "concrete", h=4.2, floor="concrete")
    b.shut = (0.3, 0.34, 0.22)
    b.around([(4.0, 16.0, -0.5, 4.0)], [(9, "door")], [(5, 8, 2.2, 3.2), (12, 15, 2.2, 3.2)], [(9, "door")])
    k = b.top
    f = lambda u, v: Vector((math.cos(math.pi * (1 - u)) * 10.5, -9.5 + v * 19, 4.0 + math.sin(math.pi * u) * 4.2))
    k.sheet(f, 16, 6, "tin", 10); k.sheet(lambda u, v: f(1 - u, v) - Vector((0, 0, 0.1)), 10, 3, "dark", 4)
    for s in (-1, 1):
        for i in range(10):
            p = [(-10 + i * 2, 9.0 * s, 4.1), (-8 + i * 2, 9.0 * s, 4.1)]
            z = lambda x: 4.0 + math.sqrt(max(1 - (x / 10.3) ** 2, 0)) * 4.1
            q = [(*p[0],), (*p[1],), (p[1][0], p[1][1], z(p[1][0])), (p[0][0], p[0][1], z(p[0][0]))]
            k.face([k.bm.verts.new(e) for e in (q if s < 0 else q[::-1])], "tin", shade=0.8)
    for s in (-1, 1):
        b.k.box((3.9, 0.12, 4.0), (s * 7.9, -9.35, 2.0), "army_paint", shade=0.9)
    b.high = 8.4
    b.put("crate_wood", 8.4, -7.4, -10, solid=(0.45, 0.45, 0.7), holds="crate"); b.put("crate_ammo", 9.2, -5.4, -90, solid=(0.28, 0.65, 0.5), holds="ammo"); b.put("locker", 9.5, -2.6, -90, solid=(0.25, 0.47, 1.9), holds="locker"); b.put("toolbox", 6.5, 4.2, 30, holds="tools"); b.put("barrel", -8.6, -7.6, 0, solid=(0.35, 0.35)); b.put("barrel", -7.8, -8.0, 50, solid=(0.35, 0.35)); b.put("barrel", -8.7, -6.6, 90, solid=(0.35, 0.35), holds="barrel"); b.put("barrel", -9.2, 4.0, 40, solid=(0.35, 0.35), holds="barrel"); b.put("compressor", 7.6, 3.0, 40, solid=(0.8, 0.8)); b.put("jerrycan", -8.8, -5.4, 20); b.put("jerrycan", -8.5, -5.1, 50); b.put("tyre", -8.6, 2.0); b.put("ladder", 8.8, 0.4, 90)
    b.find(-8.4, 2.4, "tools")
    b.done()


def warehouse():
    b = House("warehouse", 14, 10, 15, OCHRE, GREY, foot=True, floor="concrete", h=3.4)
    b.shut = (0.36, 0.26, 0.18)
    b.around([(7, "wide")], [(5, "win")], [(4, "door"), (10, 12, 1.6, 2.5)], [(5, "win")])
    for x, z, t, holds in ((-5.6, -3.6, 10, None), (-3.6, -3.9, 5, "crate"), (-5.4, -2.2, 80, "crate"), (5.4, -3.9, -5, None), (5.8, -1.0, -85, "crate"), (5.6, 3.2, -90, "crate")):
        b.put("crate_wood", x, z, t, solid=(0.45, 0.45, 0.7), holds=holds)
    b.put("toolbox", 5.35, -3.85, -8, 0.42, holds="tools")
    b.put("crate_wood", -5.6, -3.6, 40, 0.62); b.put("sack_bag", 2.0, -4.0, 10); b.put("sack_bag", 2.5, -4.1, 80); b.put("sack_bag", 2.2, -4.0, 45, 0.2); b.put("barrel", -5.8, 3.4, 0, solid=(0.35, 0.35), holds="barrel"); b.put("jerrycan", -4.9, 3.6, 30); b.put("ladder", 6.4, 0.6, 90)
    b.put("strongbox", -6.55, 0.4, 90, solid=(0.26, 0.31, 0.8), holds="strongbox")
    b.find(1.0, -4.0, "crate")
    b.gable(m="tiles", rise=1.9); b.done()


def control():
    b = House("control", 6, 6, 17, LIME, LIME, foot=True, floor="concrete")
    b.shut = (0.3, 0.34, 0.22)
    b.around([(3, "door")], [(3, "win")], [(3, "win")], [])
    b.put("desk", -1.4, -2.3, 0, solid=DESK, holds="army_desk"); b.put("locker", -2.2, 2.6, 180, solid=LOCK, holds="locker"); b.put("radio", -1.4, -2.4, 180, 0.78); b.put("shelf", 2.0, -2.55, 0, solid=(0.65, 0.3, 2.0)); b.put("chair", -1.2, -1.2, 190)
    b.put("strongbox", 0.4, -2.6, 0, solid=SAFE, holds="strongbox")
    b.find(1.8, -2.5, "locker", 0.96)
    z = b.upper([[1.5, 4.5], [3], [3], [3]], h=2.8)
    z = b.upper([[], [], [], []], z, 1.0)
    k = b.top
    for a in range(4):
        t = a * math.pi / 2
        k.box((6.0, 0.05, 1.7), (math.sin(t) * 2.98, -math.cos(t) * 2.98, z + 0.85), "glass", (0.0, 0, t))
        for i in range(5):
            x = -3 + i * 1.5
            k.box((0.10, 0.10, 1.7), (math.cos(t) * x + math.sin(t) * 3.0, math.sin(t) * x - math.cos(t) * 3.0, z + 0.85), "painted", shade=LIME)
    k.box((7.2, 7.2, 0.22), (0, 0, z + 1.8), "concrete", shade=1.2)
    k.tube([(1.5, 1.5, z + 1.8), (1.5, 1.5, z + 5.0)], [0.05, 0.02], "steel", 5)
    b.high = z + 5; b.done()


def post():
    b = House("post", 4, 4, 19, GREY, GREY, "concrete", "concrete", floor="concrete")
    b.shut = (0.3, 0.34, 0.22)
    b.around([(2, "door")], [(2, "win")], [], [(2, "win")])
    b.put("desk", 0.0, -1.38, 0, solid=(0.92, 0.42, 0.8), holds="army_desk"); b.put("ammo_box", 0.5, -1.4, 20, 0.78); b.put("crate_old", -1.5, 0.9, 90, solid=(0.26, 0.41, 0.4), holds="footlocker")
    b.put("strongbox", 1.55, 0.95, -90, solid=(0.26, 0.31, 0.8), holds="strongbox")
    b.find(-0.3, -1.4, "army_desk", 0.78)
    b.flat(m="concrete", rim=0.1, tint=GREY); b.done()


# ---- What stands outside ----
def fountain():
    k = Kit(1)
    k.tube([(0, 0, -0.3), (0, 0, 0.55), (0, 0, 0.60)], [2.1, 2.0, 2.05], "stone", 16)
    k.tube([(0, 0, 0.60), (0, 0, 0.601)], [2.05, 1.72], "stone", 16)
    k.tube([(0, 0, 0.60), (0, 0, 0.3)], [1.72, 1.70], "stone", 16, shade=0.7)
    k.tube([(0, 0, 0.45), (0, 0, 0.451)], [1.71, 0.01], "water", 16)
    k.tube([(0, 0, 0.3), (0, 0, 1.3), (0, 0, 1.42), (0, 0, 1.6)], [0.28, 0.17, 0.75, 0.80], "stone", 12)
    k.tube([(0, 0, 1.52), (0, 0, 1.521)], [0.74, 0.01], "water", 12)
    k.tube([(0, 0, 1.5), (0, 0, 2.2)], [0.12, 0.05], "stone", 8, True)
    k.save("fountain")


def stall(name, cloth, seed):
    k = Kit(seed)
    for x in (-1.3, 1.3):
        for y in (-0.8, 0.8):
            k.tube([(x, y, 0), (x, y, 2.15 if y < 0 else 2.55)], 0.035, "wood", 5)
    k.sheet(lambda u, v: Vector((-1.5 + u * 3.0, -1.1 + v * 2.1, 2.10 + v * 0.45 - 0.10 * math.sin(u * math.pi) - 0.05 * math.sin(v * math.pi))), 6, 4, cloth, 3)
    k.box((2.6, 1.1, 0.07), (0, 0, 0.85), "wood")
    k.sheet(lambda u, v: Vector((-1.3 + u * 2.6, -0.56 - 0.02 * math.sin(u * 30), 0.15 + v * 0.7)), 10, 1, "sack", 2)
    for i in range(4):
        x = -0.95 + i * 0.63
        k.box((0.52, 0.7, 0.16), (x, 0, 0.96), "wood", (0.12, 0, 0), 0.01, 0.9)
        c = [("fruit", 1.0), ("cactus", 1.2), ("straw", 1.2), ("fruit", (2.0, 4.0, 0.6))][i]
        for _ in range(12):
            blob(k, (x + k.r.uniform(-0.19, 0.19), k.r.uniform(-0.27, 0.27), 1.06 + k.r.uniform(0, 0.03)), (0.06, 0.06, 0.055), c[0], None, 3, 5, c[1])
    k.save(name)


def palm(name, h, seed):
    k = Kit(seed)
    r = k.r
    lean = r.uniform(0.3, 0.8)
    pts = [(math.sin(q * 1.3) * lean, 0.1 * math.sin(q * 3), h * q) for q in (0, 0.15, 0.35, 0.6, 0.85, 1.0)]
    k.tube([(0, 0, -0.3)] + pts, [0.30, 0.26, 0.20, 0.17, 0.155, 0.16, 0.20], "bark", 8)
    top = Vector(pts[-1])
    for i in range(17):
        a = i * 2.39996 + r.uniform(-0.2, 0.2)
        up = 0.95 - i * 0.085
        L = r.uniform(2.3, 2.9)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0))
        bend = lambda q: top + d * (L * q * (1 - 0.18 * q)) + Vector((0, 0, 0.1 + L * (up * q - (0.75 + 0.25 * up) * q * q)))
        old = i > 13
        g = (1.3, 0.95, 0.65) if old else (r.uniform(0.75, 1.05), 1.0, 0.8)
        n = 9
        for j in range(n):
            q0, q1 = (j + 0.4) / n, min((j + 1.35) / n, 1.0)
            p0, p1 = bend(q0), bend(q1)
            wide = 0.62 * math.sin(math.pi * min(q0 * 0.92 + 0.12, 1.0)) ** 0.7
            for s in (-1, 1):
                tip = bend(min(q0 + 0.17, 1.05)) + side * (s * wide) - Vector((0, 0, wide * 0.42))
                v = [p0, p1, tip]
                k.face([k.bm.verts.new(p) for p in (v if s < 0 else v[::-1])], "palm", smooth=True, shade=tone(g, 0.75 + 0.35 * q0))
    for i in range(5):
        a = i * 1.3
        blob(k, top + Vector((math.cos(a) * 0.28, math.sin(a) * 0.28, -0.25)), (0.13, 0.13, 0.22), "fruit", None, 3, 6, (1.6, 2.2, 0.4))
    k.save(name, corners=False)


def fuel():
    k = Kit(4)
    k.box((2.6, 1.3, 0.16), (0, 0, 0.08), "concrete", shade=1.3)
    for x in (-0.7, 0.7):
        k.box((0.55, 0.42, 1.35), (x, 0, 0.8), "painted", shade=(0.95, 0.22, 0.14))
        k.box((0.45, 0.44, 0.32), (x, 0, 1.2), "painted", shade=LIME)
        k.tube([(x, 0, 1.45), (x, 0, 1.62)], 0.2, "lamp_glass", 10, True)
        k.tube([(x + 0.28, 0, 1.1), (x + 0.42, -0.1, 0.7), (x + 0.36, -0.05, 0.3), (x + 0.3, 0, 0.6)], 0.02, "dark", 5)
    k.save("fuel")


def water_tower():
    k = Kit(5)
    for x in (-1, 1):
        for y in (-1, 1):
            k.tube([(x * 1.5, y * 1.5, -0.3), (x * 1.1, y * 1.1, 6.0)], 0.09, "steel", 6)
    for z in (1.6, 3.6, 5.2):
        q = 1.5 - 0.4 * z / 6
        for a, b in (((-q, -q), (q, -q)), ((q, -q), (q, q)), ((q, q), (-q, q)), ((-q, q), (-q, -q))):
            k.tube([(*a, z), (*b, z)], 0.04, "steel", 4)
    k.tube([(0, 0, 5.9), (0, 0, 6.0), (0, 0, 8.4), (0, 0, 8.45), (0, 0, 9.2)], [0.1, 1.75, 1.75, 1.85, 0.05], "tin", 14)
    k.save("water_tower")


def lighthouse():
    k = Kit(6)
    k.tube([(0, 0, -1), (0, 0, 0.8), (0, 0, 0.81)], [3.0, 2.9, 2.2], "stone", 16)
    for i in range(6):
        z = 0.8 + i * 1.7
        rr = lambda q: 2.0 - q * 0.075
        k.tube([(0, 0, z), (0, 0, z + 1.7)], [rr(z), rr(z + 1.7)], "painted", 16, shade=LIME if i % 2 == 0 else (0.95, 0.34, 0.24))
    k.box((1.1, 0.3, 2.0), (0, -1.95, 1.8), "wood", shade=0.7)
    k.tube([(0, 0, 11.0), (0, 0, 11.2)], [1.9, 1.9], "stone", 16, True)
    k.tube([(0, 0, 11.2), (0, 0, 12.7)], 0.95, "lamp_glass", 12)
    k.tube([(0, 0, 12.7), (0, 0, 13.6)], [1.25, 0.05], "painted", 12, shade=(0.95, 0.34, 0.24))
    k.save("lighthouse")


def pier():
    k = Kit(7)
    for i in range(30):
        k.box((3.0, 0.37, 0.09), (k.r.uniform(-0.04, 0.04), -5.8 + i * 0.4, 0), "wood", (0, 0, k.r.uniform(-0.01, 0.01)), 0.01, k.r.uniform(0.75, 1.05))
    for y in (-5.5, -2.0, 1.5, 5.0):
        for x in (-1.4, 1.4):
            k.tube([(x, y, -4), (x, y, 0.55)], 0.11, "bark", 6, True, 0.8)
        k.box((3.0, 0.14, 0.16), (0, y, -0.14), "wood", shade=0.7)
    k.save("pier")


def boat(name, tint, seed):
    k = Kit(seed)
    def hull(u, v, s, inn=0.0):
        t = u * 2 - 1
        wide = (1 - abs(t) ** 2.6) * (0.85 - inn) + 0.02
        z = 0.05 + inn + (0.62 + 0.42 * t * t) * v
        return Vector((s * wide * (0.35 + 0.65 * v ** 0.6), t * (2.5 - inn), z))
    for s in (-1, 1):
        f = lambda u, v, s=s: hull(u if s < 0 else 1 - u, v, s)
        k.sheet(lambda u, v: f(u, v * 0.7), 12, 2, "painted", 1); k.sheet(lambda u, v: f(u, 0.7 + v * 0.3), 12, 1, "painted", 1)
        fs = list(k.bm.faces)
        for q in fs[-12:]:
            for l in q.loops:
                l[k.col] = (*LIME, 1)
        for q in fs[-36:-12]:
            for l in q.loops:
                l[k.col] = (*tint, 1)
        g = lambda u, v, s=s: hull(1 - u if s < 0 else u, v, s, 0.06)
        k.sheet(g, 10, 2, "wood", 3)
    for y in (-1.2, 0.2, 1.4):
        k.box((1.4, 0.28, 0.05), (0, y, 0.52), "wood")
    k.tube([(-0.5, -0.9, 0.62), (0.4, 1.8, 0.66)], 0.03, "wood", 5)
    k.save(name)


def wheel(k, x, y, r, w, hub="army_paint", n=16):
    k.tube([(x - w / 2, y, r), (x + w / 2, y, r)], r, "tyre", n, True)
    s = 1 if x > 0 else -1
    k.tube([(x + s * w / 2, y, r), (x + s * (w / 2 + 0.02), y, r)], r * 0.52, hub, 10, True)


def jeep(name="jeep", P="army_paint", tint=1.0):
    k = Kit(8)
    k.box((1.42, 3.1, 0.16), (0, 0, 0.52), "dark")
    k.box((1.22, 1.05, 0.46), (0, -1.10, 0.88), P, taper=0.95, shade=tint)
    k.box((1.26, 0.05, 0.50), (0, -1.66, 0.86), P, shade=tint)
    for i in range(7):
        k.box((0.05, 0.03, 0.36), (-0.27 + i * 0.09, -1.69, 0.88), "dark")
    for s in (-1, 1):
        k.tube([(s * 0.47, -1.66, 0.93), (s * 0.47, -1.72, 0.93)], 0.10, "lamp_glass", 10, True)
        k.box((0.36, 0.92, 0.06), (s * 0.72, -1.12, 0.86), P, shade=tint); k.box((0.36, 0.06, 0.26), (s * 0.72, -1.57, 0.75), P, (0.4, 0, 0), shade=tint)
        k.box((0.05, 1.05, 0.34), (s * 0.70, 0.0 - 0.02, 0.72), P, shade=tint); k.box((0.06, 1.15, 0.62), (s * 0.70, 1.02, 0.88), P, shade=tint)
        k.box((0.44, 0.44, 0.12), (s * 0.34, 0.08, 0.80), "canvas"); k.box((0.44, 0.10, 0.50), (s * 0.34, 0.32, 1.06), "canvas", (-0.15, 0, 0))
        for y in (-1.10, 1.05):
            wheel(k, s * 0.66, y, 0.36, 0.20)
        k.tube([(s * 0.66, -0.52, 1.0), (s * 0.64, -0.42, 1.62)], 0.022, P, 5)
    k.box((1.36, 0.06, 0.40), (0, -0.55, 1.0), P, shade=tint)
    k.tube([(-0.64, -0.42, 1.62), (0.64, -0.42, 1.62)], 0.022, P, 5); k.box((1.22, 0.02, 0.44), (0, -0.46, 1.38), "glass", (0.16, 0, 0))
    k.box((1.36, 1.7, 0.06), (0, 0.75, 0.62), P, shade=tint); k.box((1.40, 0.06, 0.62), (0, 1.60, 0.88), P, shade=tint)
    k.box((1.20, 0.34, 0.12), (0, 1.12, 0.92), "canvas"); k.box((1.2, 0.09, 0.4), (0, 1.32, 1.12), "canvas", (-0.15, 0, 0))
    k.tube([(0.0, 1.64, 0.95), (0.0, 1.80, 0.95)], 0.34, "tyre", 14, True); k.box((0.3, 0.16, 0.44), (0.52, 1.72, 0.92), P)
    k.tube([(0.34, -0.52, 0.98), (0.34, -0.28, 1.12)], 0.02, "dark", 5)
    ring = [(0.34 + math.cos(a / 10 * math.tau) * 0.19, -0.27 + math.sin(a / 10 * math.tau) * 0.09, 1.13 + math.sin(a / 10 * math.tau) * 0.17) for a in range(11)]
    k.tube(ring, 0.018, "dark", 5)
    k.box((1.5, 0.10, 0.12), (0, -1.76, 0.52), P, shade=tint); k.box((1.5, 0.10, 0.12), (0, 1.72, 0.52), P, shade=tint)
    k.save(name)


def motorbike():
    k = Kit(9)
    ring = lambda y, r: [(0, y + math.cos(a / 16 * math.tau) * r, 0.32 + math.sin(a / 16 * math.tau) * r) for a in range(17)]
    for y in (-0.66, 0.62):
        k.tube(ring(y, 0.28), 0.052, "tyre", 6)
        k.tube([(-0.06, y, 0.32), (0.06, y, 0.32)], 0.07, "steel", 8, True)
        for a in range(8):
            t = a * math.pi / 8
            k.tube([(0, y - math.cos(t) * 0.26, 0.32 - math.sin(t) * 0.26), (0, y + math.cos(t) * 0.26, 0.32 + math.sin(t) * 0.26)], 0.006, "steel", 3)
        k.sheet(lambda u, v, y=y: Vector(((v - 0.5) * 0.15, y - math.cos(0.4 + u * 2.2) * 0.37, 0.32 + math.sin(0.4 + u * 2.2) * 0.37)), 8, 1, "painted", 1)
        for q in list(k.bm.faces)[-8:]:
            for l in q.loops:
                l[k.col] = (0.30, 0.36, 0.20, 1)
    for s in (-1, 1):
        k.tube([(s * 0.08, -0.66, 0.32), (s * 0.08, -0.50, 0.66), (s * 0.08, -0.38, 0.95)], 0.022, "steel", 6)
        k.tube([(s * 0.07, 0.62, 0.32), (s * 0.10, 0.10, 0.36), (s * 0.05, -0.35, 0.72)], 0.018, "dark", 5)
        k.tube([(s * 0.07, 0.62, 0.32), (s * 0.09, 0.35, 0.72)], 0.016, "steel", 5)
        k.tube([(s * 0.05, -0.38, 0.97), (s * 0.24, -0.36, 1.03), (s * 0.36, -0.24, 0.99)], 0.016, "steel", 5); k.tube([(s * 0.30, -0.29, 1.01), (s * 0.40, -0.19, 0.98)], 0.024, "dark", 6, True)
        k.tube([(s * 0.12, 0.05, 0.30), (s * 0.15, 0.55, 0.30), (s * 0.15, 0.92, 0.34)], [0.025, 0.035, 0.035], "steel", 6, True)
    k.box((0.20, 0.36, 0.30), (0, 0.02, 0.42), "steel", jitter=0.02); k.tube([(0, -0.02, 0.5), (0, -0.06, 0.70)], [0.10, 0.08], "steel", 9, True)
    blob(k, (0, -0.10, 0.82), (0.13, 0.28, 0.12), "painted", None, 5, 10, (0.30, 0.36, 0.20))
    blob(k, (0, 0.27, 0.80), (0.15, 0.20, 0.06), "canvas", None, 4, 9); blob(k, (0, 0.62, 0.78), (0.12, 0.16, 0.05), "canvas", None, 4, 9)
    k.tube([(0, -0.44, 0.86), (0, -0.55, 0.86)], [0.07, 0.09], "lamp_glass", 9, True)
    k.save("motorbike")


def mule():
    """Faces +Y like the goat; the same shader walks its legs, so its feet stand at z 0."""
    k = Kit(10)
    c = "mule"
    blob(k, (0, -0.05, 0.98), (0.26, 0.66, 0.29), c, None, 6, 11, 1.0, 0.35)
    blob(k, (0, -0.46, 1.04), (0.25, 0.30, 0.27), c, None, 5, 10, 0.95, 0.3); blob(k, (0, 0.38, 1.02), (0.22, 0.28, 0.28), c, None, 5, 10, 1.0, 0.3)
    k.tube([(0, 0.46, 1.08), (0, 0.72, 1.36), (0, 0.84, 1.55)], [0.20, 0.135, 0.11], c, 9)
    blob(k, (0, 0.88, 1.58), (0.095, 0.15, 0.12), c, None, 5, 8); k.tube([(0, 0.92, 1.58), (0, 1.12, 1.42), (0, 1.24, 1.32)], [0.095, 0.07, 0.065], c, 8, True, 1.05); blob(k, (0, 1.22, 1.33), (0.066, 0.075, 0.066), "mule_pale", None, 4, 7)
    for i in range(7):
        q = i / 6
        k.box((0.03, 0.09, 0.10), (0, 0.42 + q * 0.38, 1.30 + q * 0.38), "mule_dark", (0.7, 0, 0))
    for s in (-1, 1):
        k.tube([(s * 0.05, 0.83, 1.66), (s * 0.09, 0.80, 1.80), (s * 0.10, 0.80, 1.96)], [0.028, 0.042, 0.006], c, 5, False, 0.9)
        k.tube([(s * 0.14, 0.42, 0.92), (s * 0.14, 0.43, 0.50), (s * 0.14, 0.43, 0.10), (s * 0.14, 0.45, 0.0)], [0.10, 0.055, 0.042, 0.062], c, 7, False, 0.85)
        k.tube([(s * 0.15, -0.52, 0.98), (s * 0.15, -0.60, 0.52), (s * 0.15, -0.54, 0.10), (s * 0.15, -0.53, 0.0)], [0.14, 0.058, 0.044, 0.062], c, 7, False, 0.85)
    k.tube([(0, -0.72, 1.12), (0, -0.82, 0.95), (0, -0.82, 0.62)], [0.03, 0.028, 0.05], "mule_dark", 6)
    # Blanket, wooden saddle, two baskets.
    k.sheet(lambda u, v: Vector((math.cos(math.pi * (1 - u)) * 0.29, -0.38 + v * 0.70, 0.96 + math.sin(math.pi * u) ** 0.8 * 0.33)), 8, 3, "cloth_red", 2)
    blob(k, (0, -0.06, 1.30), (0.17, 0.26, 0.06), "canvas", None, 4, 9)
    for s in (-1, 1):
        k.tube([(s * 0.40, -0.12, 0.72), (s * 0.42, -0.12, 1.08)], [0.13, 0.17], "straw", 9, True, 0.8)
    k.save("mule")


def plane():
    """A transport with two engines, parked."""
    k = Kit(11)
    P = "painted"
    c = (0.62, 0.66, 0.60)
    pts = [(0, -8.2, 1.7), (0, -7.6, 1.75), (0, -6.2, 1.85), (0, -4, 1.9), (0, 1, 1.95), (0, 5, 2.25), (0, 8.4, 2.75)]
    k.tube(pts, [0.35, 0.85, 1.15, 1.25, 1.25, 0.85, 0.18], P, 14, True, c)
    wing = lambda s, y0, z0, x0, L, c0, c1, th, dz: None
    for s in (-1, 1):
        for sgn in (1, -1):
            def f(u, v, s=s, sgn=sgn):
                q = v if s * sgn > 0 else 1 - v
                x = 0.8 + q * 11.2
                ch = 3.3 * (1 - q * 0.6)
                return Vector((s * x, -3.6 + q * 0.7 + u * ch, 1.35 + q * 1.0 + sgn * 0.22 * (1 - q * 0.7) * math.sin(math.pi * u ** 0.6)))
            k.sheet(f, 6, 5, P, 1)
            for l in [l for q in list(k.bm.faces)[-30:] for l in q.loops]:
                l[k.col] = (*c, 1)
        k.tube([(s * 3.3, -5.4, 1.65), (s * 3.3, -5.0, 1.65), (s * 3.3, -3.2, 1.7), (s * 3.3, -1.4, 1.75)], [0.35, 0.62, 0.60, 0.15], P, 12, True, c)
        k.tube([(s * 3.3, -5.44, 1.65), (s * 3.3, -5.40, 1.65)], 0.33, "dark", 10, True)
        for a in (0.3, 0.3 + math.tau / 3, 0.3 + 2 * math.tau / 3):
            k.box((0.14, 0.05, 1.5), (s * 3.3 + math.sin(a) * 0.75, -5.52, 1.65 + math.cos(a) * 0.75), "dark", (0, a, 0))
        k.tube([(s * 3.3, -3.9, 1.4), (s * 3.3, -3.9, 0.5)], 0.07, "steel", 6); wheel(k, s * 3.3, -3.9, 0.52, 0.28, "steel")
        k.sheet(lambda u, v, s=s: Vector((s * (0.1 + (v if s > 0 else 1 - v) * 3.6), 7.0 + (v if s > 0 else 1 - v) * 0.5 + u * (1.7 - (v if s > 0 else 1 - v) * 0.8), 2.95)), 2, 3, P, 1, both=True)
        k.sheet(lambda u, v, s=s: Vector((s * (0.1 + (1 - v if s > 0 else v) * 3.6), 7.0 + (1 - v if s > 0 else v) * 0.5 + u * (1.7 - (1 - v if s > 0 else v) * 0.8), 2.88)), 2, 3, P, 1)
        for i in range(6):
            k.box((0.04, 0.42, 0.34), (s * 1.24, -3.6 + i * 1.0, 2.15), "glass")
    for s in (-1, 1):
        k.sheet(lambda u, v, s=s: Vector((s * 0.06, 6.4 + v * 1.3 + (u if s > 0 else 1 - u) * (2.3 - v * 1.1), 2.6 + v * 2.6)), 2, 3, P, 1)
    k.box((1.5, 0.5, 0.42), (0, -6.75, 2.55), "glass", (0.5, 0, 0)); k.box((0.06, 1.0, 1.7), (1.24, 3.0, 2.0), "dark")
    k.tube([(0, 7.4, 2.3), (0, 7.4, 0.3)], 0.05, "steel", 5); wheel(k, 0.02, 7.4, 0.24, 0.14, "steel", 10)
    k.save("plane")


def runway():
    """Twenty by twenty metres of cracked concrete; tiles into a runway."""
    k = Kit(12)
    n = 4
    for i in range(n):
        for j in range(n):
            x, y = -10 + i * 5, -10 + j * 5
            g = k.r.uniform(0.88, 1.10)
            k.face([k.bm.verts.new(p) for p in ((x + 0.03, y + 0.03, 0.05), (x + 4.97, y + 0.03, 0.05), (x + 4.97, y + 4.97, 0.05), (x + 0.03, y + 4.97, 0.05))], "concrete", shade=(g * 1.12, g * 1.08, g))
    k.save("runway", corners=False)
    k = Kit(13)
    k.face([k.bm.verts.new(p) for p in ((-0.35, -3, 0.065), (0.35, -3, 0.065), (0.35, 3, 0.065), (-0.35, 3, 0.065))], "painted", shade=(1.0, 0.98, 0.9))
    k.save("runway_line", corners=False)


def barrier():
    k = Kit(14)
    k.box((0.35, 0.35, 1.1), (-2.6, 0, 0.55), "concrete", shade=1.2); k.box((0.35, 0.35, 0.95), (2.6, 0, 0.47), "concrete", shade=1.2)
    for i in range(8):
        k.box((0.68, 0.09, 0.11), (-2.4 + i * 0.70, 0, 1.02), "painted", shade=LIME if i % 2 else (0.9, 0.18, 0.12))
    k.save("barrier")


def tent_camp():
    """The hidden camp: a low canvas between two trees' worth of poles, a bed of straw."""
    k = Kit(15)
    for y in (-1.5, 1.5):
        k.tube([(0, y, 0), (0, y, 1.55)], 0.04, "wood", 5)
    k.tube([(0, -1.6, 1.5), (0, 1.6, 1.5)], 0.03, "wood", 5)
    for s in (-1, 1):
        k.sheet(lambda u, v, s=s: Vector((s * v * 1.45, (-1.8 + u * 3.6) * (1 if s > 0 else -1), 1.53 - v * 1.35 + 0.10 * math.sin(v * math.pi) * -1)), 6, 4, "canvas", 2)
    k.box((0.8, 1.9, 0.12), (0.5, 0, 0.06), "straw", jitter=0.03); k.sheet(lambda u, v: Vector((0.1 + u * 0.8, -0.9 + v * 1.7, 0.15 + 0.03 * math.sin(u * 7 + v * 5))), 4, 5, "cloth_blue", 2)
    k.save("tent_camp")


def chest():
    k = Kit(16)
    k.box((0.95, 0.55, 0.42), (0, 0, 0.21), "wood", shade=0.8)
    k.tube([(-0.475, 0, 0.42), (0.475, 0, 0.42)], 0.275, "wood", 12, True, 0.75)
    for x in (-0.36, 0.0, 0.36):
        k.box((0.05, 0.57, 0.44), (x, 0, 0.21), "dark"); k.tube([(x - 0.025, 0, 0.42), (x + 0.025, 0, 0.42)], 0.285, "dark", 12, True)
    k.box((0.10, 0.04, 0.12), (0, -0.29, 0.40), "steel")
    k.save("chest")


def bag():
    """What a dead man leaves: his pack on the ground."""
    k = Kit(17)
    blob(k, (0, 0, 0.17), (0.24, 0.17, 0.19), "canvas", None, 5, 9, 1.0, 0.3); blob(k, (0.02, -0.12, 0.13), (0.15, 0.09, 0.11), "canvas", None, 4, 7, 0.85)
    k.box((0.44, 0.05, 0.05), (0, 0.02, 0.37), "dark"); k.tube([(-0.27, 0.0, 0.36), (0.27, 0.0, 0.36)], 0.075, "cloth_blue", 7, True)
    k.save("bag")


def small():
    """Finds that have no photographed model."""
    k = Kit(18)
    k.tube([(0, 0, 0), (0, 0, 0.17), (0, 0, 0.20), (0, 0, 0.24)], [0.075, 0.075, 0.03, 0.03], "canvas", 9, True); k.tube([(0, 0, 0.24), (0, 0, 0.265)], 0.034, "dark", 7, True)
    k.save("flask")
    k = Kit(19)
    blob(k, (0, 0, 0.055), (0.15, 0.13, 0.055), "clay", None, 7, 14, (0.62, 0.40, 0.20)); blob(k, (0.12, 0.13, 0.05), (0.14, 0.12, 0.05), "clay", None, 7, 14, (0.70, 0.46, 0.24))
    for x, y in ((0, 0), (0.12, 0.13)):
        for i in (-1, 0, 1):
            k.box((0.13, 0.014, 0.012), (x, y + i * 0.05, 0.104), "clay", (0, 0, 0.3), shade=(0.95, 0.75, 0.48))
    k.save("bread")
    k = Kit(25)
    for x, y, h, c in ((-0.05, 0, 0.11, (0.75, 0.24, 0.14)), (0.045, 0.02, 0.075, (0.30, 0.42, 0.24)), (0.01, -0.08, 0.075, (0.85, 0.62, 0.24))):
        k.tube([(x, y, 0), (x, y, 0.004), (x, y, h), (x, y, h + 0.004)], [0.040, 0.042, 0.042, 0.039], "steel", 14, True, 2.2)
        k.tube([(x, y, h * 0.16), (x, y, h * 0.84)], 0.0428, "painted", 14, False, c)
    k.save("tins")
    k = Kit(26)
    k.tube([(0, 0, 0), (0, 0, 0.02), (0, 0, 0.09), (0, 0, 0.095), (0, 0, 0.05)], [0.13, 0.15, 0.20, 0.205, 0.17], "straw", 16, True, (0.80, 0.62, 0.40))
    for i in range(46):
        a, q = i * 2.4, 0.165 * math.sqrt((i + 0.5) / 46)
        blob(k, (math.cos(a) * q, math.sin(a) * q, 0.105 - q * 0.12 + k.r.uniform(0, 0.012)), (0.030, 0.016, 0.015), "fruit", Matrix.Rotation(k.r.uniform(0, 3), 3, "Z"), 3, 6, (0.42 + k.r.uniform(0, 0.2), 0.62, 0.25))
    k.save("dates")
    k = Kit(20)
    for i in range(3):
        k.tube([(-0.05 + i * 0.05, -0.07, 0.03), (-0.05 + i * 0.05, 0.07, 0.03)], 0.026, "cloth_white", 7, True)
    k.save("rags")
    k = Kit(21)
    w = (0.40, 0.42, 0.75); k.box((0.36, 0.46, 0.05), (0, 0, 0.03), "cloth_red", jitter=0.012, shade=w); k.box((0.34, 0.44, 0.05), (0.01, 0, 0.08), "cloth_red", jitter=0.014, shade=(0.46, 0.48, 0.85)); k.box((0.30, 0.20, 0.035), (0, 0.10, 0.12), "cloth_red", jitter=0.012, shade=(0.32, 0.34, 0.60)); k.tube([(-0.15, -0.13, 0.115), (0.15, -0.13, 0.115)], 0.028, "cloth_red", 7, True, w)
    k.save("coat")
    k = Kit(22)
    for i in range(6):
        k.tube([(-0.05 + (i % 3) * 0.035, -0.02 + (i // 3) * 0.04, 0.0), (-0.05 + (i % 3) * 0.035, -0.02 + (i // 3) * 0.04, 0.09)], 0.013, "steel", 6, True, (1.8, 1.3, 0.6))
    k.box((0.15, 0.10, 0.05), (0, 0, 0.025), "canvas")
    k.save("rounds")


ALL = {
    "home_a": home_a, "home_b": home_b, "home_a_s": lambda: home_a("_s"), "home_b_s": lambda: home_b("_s"), "home_a_m": lambda: home_a("_m"), "home_b_m": lambda: home_b("_m"), "home_a_b": lambda: home_a("_b"), "home_b_b": lambda: home_b("_b"),
    "town_a": lambda: townhouse("town_a", CREAM, (0.24, 0.44, 0.36), 3, "tiles"), "town_b": lambda: townhouse("town_b", LIME, (0.22, 0.42, 0.68), 4, "flat"), "town_c": lambda: townhouse("town_c", ROSE, (0.42, 0.30, 0.20), 5, "tiles"),
    "shop": shop, "clinic": clinic, "barracks": barracks, "hangar": hangar, "warehouse": warehouse, "control": control, "post": post,
    "fountain": fountain, "stall_a": lambda: stall("stall_a", "cloth_red", 1), "stall_b": lambda: stall("stall_b", "cloth_blue", 2), "palm_a": lambda: palm("palm_a", 6.5, 1), "palm_b": lambda: palm("palm_b", 5.0, 5),
    "fuel": fuel, "water_tower": water_tower, "lighthouse": lighthouse, "pier": pier, "boat_a": lambda: boat("boat_a", (0.24, 0.46, 0.66), 1), "boat_b": lambda: boat("boat_b", (0.72, 0.30, 0.18), 2),
    "jeep": jeep, "motorbike": motorbike, "mule": mule, "plane": plane, "runway": runway, "barrier": barrier, "tent_camp": tent_camp, "chest": chest, "bag": bag, "small": small,
}

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    from build_sites import SITES
    ALL.update(SITES)
    for n in sys.argv[1:] or ALL:
        ALL[n]()
