"""The places worth finding: a fort with cells, a quarry, a watermill, a cave, shepherds' huts, and what belongs to the villages.

    python3 tools/blender/build_town.py [name ...]        # these names too
The same rules as in build_town.py: walls on whole metres, doors centred on a whole metre, x right and z out of the front door.
"""
import math
import os
import sys
import bpy
from mathutils import Matrix, Vector, noise
_t = sys.modules["__main__"] if hasattr(sys.modules["__main__"], "townhouse") else __import__("build_town")
House, Kit, blob, tone = _t.House, _t.Kit, _t.blob, _t.tone
LIME, CREAM, GREY, EARTH = _t.LIME, _t.CREAM, _t.GREY, _t.EARTH
BED, DESK, SAFE, FOOT, LOCK, SHELF = _t.BED, _t.DESK, _t.SAFE, _t.FOOT, _t.LOCK, _t.SHELF
OLD = (0.93, 0.86, 0.74)


# ---- The fort ----
def cells():
    """Three cells behind iron bars, and the room before them. Their doors are models of their own: the game opens them."""
    b = House("cells", 12, 6, 31, OLD, GREY, "stone", "concrete", h=2.9, floor="concrete")
    b.shut = (0.25, 0.22, 0.18)
    b.around([(6, "door"), (2, "win"), (10, "win")], [(1.4, 2.6, 1.7, 2.3)], [(1.5, 2.5, 1.9, 2.4), (5.5, 6.5, 1.9, 2.4), (9.5, 10.5, 1.9, 2.4)], [(3.4, 4.6, 1.7, 2.3)])
    for x in (-2, 2):
        b.wall((x, 0), (x, 3), both=True, thick=0.24)
    for m in (-4, 0, 4):
        # Bars from wall to wall; the gap is as wide as a door.
        for i in range(14):
            x = m - 1.88 + i * 0.29
            if abs(x - m) > 0.86:
                b.k.tube([(x, 0, 0.0), (x, 0, 2.75)], 0.022, "dark", 5)
        for z in (0.12, 1.3, 2.7):
            for s in (-1, 1):
                b.k.box((1.04, 0.05, 0.05), (m + s * 1.38, 0, z), "dark")
        b.k.box((4.0, 0.08, 0.10), (m, 0, 2.78), "dark")
        for s in (-1, 1):
            b.boxes.append([m + s * 1.44, 0.0, 1.12, 0.14, 2.9])
        b.put("sack_bag", m - 1.4, -2.5, 80); b.put("bucket", m + 1.5, -2.6, 20)
    b.put("desk", -4.2, 2.35, 180, solid=DESK, holds="army_desk"); b.put("locker", 5.72, 0.8, -90, solid=(0.25, 0.47, 1.9), holds="locker"); b.put("crate_old", 5.2, 2.5, 180, solid=(0.41, 0.26, 0.4), holds="footlocker"); b.put("chair", -4.2, 1.5, 10)
    b.find(-3.7, 2.35, "army_desk", 0.78)
    b.flat(m="roof_clay", rim=0.7, tint=OLD); b.done()


def jail_door():
    k = Kit(32)
    # Its hinge is at x = 0.
    for i in range(6):
        k.tube([(0.06 + i * 0.316, 0, 0.06), (0.06 + i * 0.316, 0, 2.12)], 0.022, "dark", 5)
    for z in (0.08, 1.1, 2.1):
        k.box((1.66, 0.05, 0.06), (0.85, 0, z), "dark")
    k.box((0.22, 0.09, 0.26), (1.52, 0, 1.1), "steel", shade=0.8)
    k.save("jail_door")


def _course(k, x0, x1, y, z0, z1, thick, seed, m="stone", c=OLD):
    """A thick wall of dressed stone along x, both faces, and its top."""
    n = max(int((x1 - x0) / 1.0), 1)
    for i in range(n):
        a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
        zs = [z0, 0.5, 1.6, z1]
        for z, zz in zip(zs, zs[1:]):
            w = 0.90 + 0.14 * noise.noise(Vector((a * 0.5 + seed, z, 2.0))) + 0.05 * (z > 1)
            sh = tone(c, w * (0.86 if z < 0 else 1.0))
            t, tt = thick / 2 + 0.10 * (1 - max(z, 0) / z1), thick / 2 + 0.10 * (1 - zz / z1)
            for s in (-1, 1):
                p = [(a, y + s * t, z), (b, y + s * t, z), (b, y + s * tt, zz), (a, y + s * tt, zz)]
                q = [(a, z), (b, z), (b, zz), (a, zz)]
                k.face([k.bm.verts.new(e) for e in (p if s < 0 else p[::-1])], m, q if s < 0 else q[::-1], shade=sh)
        k.face([k.bm.verts.new(e) for e in ((a, y - thick / 2, z1), (b, y - thick / 2, z1), (b, y + thick / 2, z1), (a, y + thick / 2, z1))], m, shade=tone(c, 0.96))
    for x, s in ((x0, -1), (x1, 1)):
        p = [(x, y - thick / 2, z0), (x, y + thick / 2, z0), (x, y + thick / 2, z1), (x, y - thick / 2, z1)]
        k.face([k.bm.verts.new(e) for e in (p if s > 0 else p[::-1])], m, shade=tone(c, 0.9))


def fort_wall():
    k = Kit(33)
    _course(k, -3.0, 3.0, 0, -1.2, 2.7, 1.0, 3)
    for i in range(4):
        # Teeth on the side that looks out (front).
        k.box((0.86, 0.36, 0.62), (-2.25 + i * 1.5, -0.32, 2.98), "stone", jitter=0.03, shade=tone(OLD, k.r.uniform(0.88, 1.06)))
    for _ in range(16):
        k.stone((k.r.uniform(0.3, 0.6), 0.12, k.r.uniform(0.18, 0.3)), (k.r.uniform(-2.7, 2.7), -0.56, k.r.uniform(0.1, 2.3)), 0, ("back",), m="stone")
    k.save("fort_wall")


def fort_broken():
    """Where the wall has fallen: low at both ends, and a heap one walks over in the middle."""
    k = Kit(34)
    _course(k, -3.0, -1.7, 0, -1.2, 1.7, 1.0, 5); _course(k, 1.9, 3.0, 0, -1.2, 2.0, 1.0, 6)
    for i in range(46):
        x = k.r.gauss(0.1, 1.0)
        y = k.r.gauss(0, 0.8)
        s = k.r.uniform(0.22, 0.52)
        far = max(0.0, 1 - abs(x) / 2.6)
        edge = abs(x) > 1.2
        k.stone((s * 1.3, s, s * 0.8), (x, y, (0.35 if edge else 0.0) * far + s * 0.12), k.r.uniform(0, 3), ("bottom",), m="stone", tilt=k.r.uniform(-0.3, 0.3))
    k.save("fort_broken")


def round_wall(k, pts, n, m, shade, jag=0.0):
    """A round wall whose stones are as large as everywhere else: (radius, height) from the foot up."""
    for (r0, z0), (r1, z1) in zip(pts, pts[1:]):
        for i in range(n):
            a, b = i * math.tau / n, (i + 1) * math.tau / n
            w = 0.92 + 0.16 * noise.noise(Vector((math.cos(a) * 2, math.sin(a) * 2, z0)))
            p = [(math.cos(a) * r0, math.sin(a) * r0, z0), (math.cos(b) * r0, math.sin(b) * r0, z0), (math.cos(b) * r1, math.sin(b) * r1, z1), (math.cos(a) * r1, math.sin(a) * r1, z1)]
            R = pts[0][0]
            k.face([k.bm.verts.new(q) for q in p], m, [(a * R, z0), (b * R, z0), (b * R, z1), (a * R, z1)], smooth=False, shade=tone(shade, w))


def fort_tower():
    k = Kit(35)
    R = 2.1
    round_wall(k, [(R + 0.35, -1.4), (R + 0.2, 0.4), (R + 0.1, 1.5), (R + 0.05, 2.6), (R, 4.35), (R + 0.22, 4.6)], 18, "stone", OLD)
    k.tube([(0, 0, 4.6), (0, 0, 4.601)], [R + 0.22, R - 0.25], "stone", 18, shade=OLD)
    k.tube([(0, 0, 4.6), (0, 0, 4.2), (0, 0, 4.19)], [R - 0.25, R - 0.28, 0.01], "stone", 18, shade=tone(OLD, 0.75))
    for i in range(8):
        a = i * math.tau / 8 + 0.2
        k.box((0.85, 0.36, 0.62), (math.cos(a) * (R + 0.02), math.sin(a) * (R + 0.02), 4.9), "stone", (0, 0, a + math.pi / 2), 0.03, tone(OLD, k.r.uniform(0.88, 1.05)))
    for i in range(4):
        a = i * math.tau / 4 + 0.8
        k.box((0.16, 0.10, 0.8), (math.cos(a) * (R + 0.05), math.sin(a) * (R + 0.05), 2.7), "dark", (0, 0, a + math.pi / 2))
    for _ in range(26):
        a, z = k.r.uniform(0, 6.3), k.r.uniform(0.1, 4.0)
        k.stone((k.r.uniform(0.3, 0.6), 0.14, k.r.uniform(0.2, 0.3)), (math.cos(a) * (R + 0.08), math.sin(a) * (R + 0.08), z), a + math.pi / 2, ("back",), m="stone")
    k.save("fort_tower")


def fort_gate():
    """Six metres of wall with a way through, 3.4 m wide. Its doors have been gone for a hundred years."""
    k = Kit(36)
    _course(k, -3.0, -1.7, 0, -1.2, 3.5, 1.4, 8); _course(k, 1.7, 3.0, 0, -1.2, 3.5, 1.4, 9)
    n = 9
    for i in range(n):
        a = math.pi * (i + 0.5) / n
        k.box((0.72, 1.5, 0.66), (math.cos(a) * 1.72, 0, 2.35 + math.sin(a) * 1.05), "stone", (0, -a + math.pi / 2, 0), 0.02, tone(OLD, 0.88 + 0.14 * (i % 2)))
    k.box((6.0, 1.4, 0.4), (0, 0, 3.65), "stone", shade=OLD)
    for i in range(5):
        k.box((0.75, 0.4, 0.6), (-2.6 + i * 1.3, -0.5, 4.12), "stone", jitter=0.03, shade=tone(OLD, 1.0))
    k.save("fort_gate")


# ---- The quarry ----
def shed():
    b = House("shed", 6, 4, 41, EARTH, GREY, "planks", "planks", floor="earth")
    b.shut = (0.30, 0.28, 0.20)
    b.around([(3, "door")], [(2, "win")], [], [])
    b.put("crate_ammo", -2.2, -1.5, 0, solid=(0.65, 0.28, 0.5), holds="blast"); b.put("crate_ammo", 2.2, -1.5, 0, solid=(0.65, 0.28, 0.5), holds="blast"); b.put("toolbox", 0.4, -1.55, 5, holds="tools"); b.put("barrel", 2.55, 1.5, 40); b.put("sack_bag", -2.4, 1.2, 60)
    b.find(0.9, -1.5, "tools")
    b.gable(m="tin", rise=0.9); b.done()


def derrick():
    k = Kit(42)
    k.tube([(0, 0, -0.4), (0, 0, 7.2)], [0.20, 0.13], "wood", 7, True)
    for a in (0.6, 2.7, 4.8):
        k.tube([(math.cos(a) * 2.6, math.sin(a) * 2.6, -0.2), (0, 0, 4.6)], 0.09, "wood", 6)
    end = (4.6, -1.2, 5.6)
    k.tube([(0.1, 0, 1.4), end], [0.14, 0.09], "wood", 6, True)
    k.tube([(0, 0, 7.1), end], 0.018, "dark", 4); k.tube([(0, 0, 7.1), (-3.4, 1.4, 0.1)], 0.018, "dark", 4)
    k.tube([end, (end[0], end[1], 1.75)], 0.018, "dark", 4)
    k.box((1.15, 0.8, 0.75), (end[0], end[1], 1.30), "concrete", (0, 0, 0.4), 0.02, (1.36, 1.10, 0.78))
    for y in (-0.42, 0.42):
        k.tube([(end[0] - 0.4, end[1] + y, 1.0), (end[0], end[1], 1.78), (end[0] + 0.4, end[1] + y, 1.0)], 0.02, "dark", 4)
    k.tube([(-0.35, -0.45, 0.8), (0.35, -0.45, 0.8)], 0.2, "wood", 8, True); k.box((0.9, 0.9, 0.12), (0, -0.4, 0.5), "wood")
    k.save("derrick")


def blocks():
    k = Kit(43)
    c = (1.12, 1.05, 0.92)
    for (x, y, z, t) in ((-0.9, 0, 0.42, 0.04), (0.55, 0.1, 0.42, -0.08), (-0.15, 0.05, 1.27, 0.12)):
        k.box((1.35, 1.0, 0.85), (x, y, z), "concrete", (0, 0, t), 0.025, tone((1.36, 1.10, 0.78), k.r.uniform(0.9, 1.08)))
    k.save("blocks")


def rails():
    k = Kit(44)
    for i in range(9):
        k.box((1.3, 0.2, 0.1), (0, -3.6 + i * 0.9, 0.02), "wood", (0, 0, k.r.uniform(-0.05, 0.05)), 0.01, k.r.uniform(0.7, 1.0))
    for x in (-0.42, 0.42):
        k.box((0.06, 8.0, 0.09), (x, 0, 0.11), "rusted")
    k.save("rails")


def minecart():
    k = Kit(45)
    for s in (-1, 1):
        k.box((0.05, 1.5, 0.62), (s * 0.48, 0, 0.72), "rusted", (0, s * 0.2, 0)); k.box((1.0, 0.05, 0.62), (0, s * 0.74, 0.72), "rusted")
        for y in (-0.45, 0.45):
            k.tube([(s * 0.36, y, 0.32), (s * 0.44, y, 0.32)], 0.17, "dark", 10, True)
    k.box((0.86, 1.46, 0.06), (0, 0, 0.44), "rusted")
    for _ in range(9):
        k.stone((0.4, 0.34, 0.3), (k.r.uniform(-0.25, 0.25), k.r.uniform(-0.5, 0.5), k.r.uniform(0.85, 1.05)), k.r.uniform(0, 3), ("bottom",), m="stone")
    k.save("minecart")


# ---- The mill, the huts ----
def mill():
    b = House("mill", 6, 6, 51, OLD, CREAM, "stone", "lime", foot=True, floor="wood")
    b.shut = (0.30, 0.42, 0.30)
    b.around([(3, "door")], [(3, "win")], [(3, "win")], [])
    # The stones that grind, and the shaft that comes through the wall from the wheel.
    k = b.k
    k.tube([(-1.1, 0.4, 0.05), (-1.1, 0.4, 0.55), (-1.1, 0.4, 0.551)], [0.85, 0.85, 0.01], "stone", 16)
    k.tube([(-1.1, 0.4, 0.60), (-1.1, 0.4, 0.86), (-1.1, 0.4, 0.861)], [0.78, 0.78, 0.10], "stone", 16, shade=1.1)
    k.tube([(-3.4, 0.4, 1.05), (-1.1, 0.4, 1.05)], 0.11, "wood", 8, True); k.tube([(-1.1, 0.4, 0.8), (-1.1, 0.4, 1.9)], 0.08, "wood", 6)
    b.boxes.append([-1.1, -0.4, 1.7, 1.7, 0.9])
    b.put("bed", 2.3, -1.8, 0, solid=BED); b.put("cabinet", 0.7, -2.6, 0, solid=(0.6, 0.32, 1.1), holds="kitchen"); b.put("sack_bag", -2.4, 2.3, 30); b.put("sack_bag", -1.9, 2.5, 80); b.put("sack_bag", -2.2, 2.4, 50, 0.2); b.put("basket", 2.4, 1.0, -90, holds="basket")
    b.find(1.0, -2.55, "kitchen", 1.23)
    b.gable(m="tiles", rise=1.9)
    b.top.box((0.6, 0.6, 1.4), (1.6, 1.2, b.h + 1.7), "stone", shade=0.9)
    b.done()


def mill_wheel():
    """Turns round the x axis."""
    k = Kit(52)
    R = 2.0
    for x in (-0.42, 0.42):
        n = 20
        for i in range(n):
            a, c = i * math.tau / n, (i + 1) * math.tau / n
            m = (a + c) / 2
            k.box((0.07, 0.68, 0.16), (x, math.cos(m) * R, math.sin(m) * R), "wood", (m + math.pi / 2, 0, 0), 0.0, k.r.uniform(0.65, 0.95))
        for i in range(8):
            a = i * math.tau / 8
            k.tube([(x, 0, 0), (x, math.cos(a) * R, math.sin(a) * R)], 0.045, "wood", 5, shade=0.8)
    for i in range(16):
        a = i * math.tau / 16
        k.box((0.86, 0.06, 0.52), (0, math.cos(a) * (R + 0.02), math.sin(a) * (R + 0.02)), "wood", (a + math.pi / 2, 0, 0), 0.0, k.r.uniform(0.6, 0.9))
    k.tube([(-0.6, 0, 0), (0.9, 0, 0)], 0.13, "wood", 8, True)
    k.save("mill_wheel")


def hut():
    b = House("hut", 4, 4, 53, (0.92, 0.90, 0.86), GREY, "stone", "stone", h=2.4, floor="earth")
    b.shut = (0.36, 0.28, 0.20)
    b.around([(2, "door")], [(1.6, 2.4, 1.1, 1.8)], [], [])
    b.put("bed", -1.35, -0.75, 0, solid=BED); b.put("crate_old", 1.3, -1.5, 0, solid=FOOT, holds="hall"); b.put("basket", 1.5, 0.5, -90, holds="basket"); b.put("jar", -1.5, 1.4)
    b.gable(m="straw", rise=1.25, over=0.45); b.done()


# ---- The cave ----
def cave():
    """A room in the rock, eight metres wide. The hill above it is lifted off while he is inside; what is left is the cut edge."""
    b = House("cave", 8, 8, 61, floor="earth", h=3.0)
    for f in b.k.bm.faces:
        for l in f.loops:
            l[b.k.col] = (0.44, 0.52, 0.62, 1)
    k, top = b.k, b.top
    N, Z0, CUT = 56, -0.8, 2.7
    way = 1.15
    def ring(a, z, inner):
        c, s = math.cos(a), math.sin(a)
        e = 3.4
        r = (abs(c) ** e + abs(s) ** e) ** (-1 / e)
        n = noise.noise(Vector((c * 2.4, s * 2.4, z * 0.45 + (7 if inner else 0)))) * 1.3 + noise.noise(Vector((c * 4, s * 4, z * 1.1 + 3))) * 0.35
        if inner:
            q = r * (3.75 - 0.10 * max(z, 0)) + min(n * 0.32, 0.12)
        else:
            q = r * (5.7 - 0.22 * max(z, 0)) + n * 0.7
        return Vector((c * q, s * q, z))
    def shade(p, dark=1.0):
        g = (0.80 + 0.22 * noise.noise(p * 0.7)) * dark
        return (g * 1.04, g, g * 0.94)
    def door(a0, a1, z):
        m = (a0 + a1) / 2
        p = ring(m, z, True)
        return p.y < 0 and abs(p.x) < way and z < 2.15
    def uv(p):
        # The picture of rock is made for single stones: on a whole hill it must be larger.
        n = (Vector(p[1]) - Vector(p[0])).cross(Vector(p[2]) - Vector(p[0]))
        q = max(range(3), key=lambda i: abs(n[i]))
        a, b = [(1, 2), (0, 2), (0, 1)][q]
        return [(v[a] * 0.30, v[b] * 0.30) for v in p]
    zs = [Z0, 0.0, 0.7, 1.45, 2.15, CUT]
    A = [i * math.tau / N + math.tau / N * 0.5 for i in range(N + 1)]
    for a0, a1 in zip(A, A[1:]):
        for z0, z1 in zip(zs, zs[1:]):
            if door(a0, a1, (z0 + z1) / 2):
                continue
            p = [ring(a0, z0, False), ring(a1, z0, False), ring(a1, z1, False), ring(a0, z1, False)]
            k.face([k.bm.verts.new(q) for q in p], "cave_rock", uv(p), smooth=True, shade=shade(p[0]))
            p = [ring(a1, z0, True), ring(a0, z0, True), ring(a0, z1, True), ring(a1, z1, True)]
            k.face([k.bm.verts.new(q) for q in p], "cave_rock", uv(p), smooth=True, shade=shade(p[0], 0.72))
        p = [ring(a0, CUT, True), ring(a0, CUT, False), ring(a1, CUT, False), ring(a1, CUT, True)]
        k.face([k.bm.verts.new(q) for q in p], "dark", shade=0.7)
        # The mass of the hill.
        q = [1.0, 0.86, 0.62, 0.34, 0.0]
        hh = [CUT, 3.9, 4.9, 5.5, 5.7]
        dome = lambda a, i: (Vector((ring(a, CUT, False).x * q[i], ring(a, CUT, False).y * q[i], hh[i] + 0.7 * q[i] * noise.noise(Vector((math.cos(a) * 2 * q[i], math.sin(a) * 2 * q[i], i * 0.8))))) if i else ring(a, CUT, False))
        for i in range(4):
            if i == 3:
                p = [dome(a0, 3), dome(a1, 3), Vector((0, 0, 5.7))]
            else:
                p = [dome(a0, i), dome(a1, i), dome(a1, i + 1), dome(a0, i + 1)]
            top.face([top.bm.verts.new(v) for v in p], "cave_rock", uv(p), smooth=True, shade=shade(p[0], 1.05))
    # The sides and the ceiling of the way in.
    for s in (-1, 1):
        for y0, y1 in ((-5.9, -4.8), (-4.8, -3.6)):
            for z0, z1 in ((-0.3, 1.1), (1.1, 2.15)):
                x = lambda y, z: s * (way + 0.12 * noise.noise(Vector((y, z, s))) + 0.05)
                p = [(x(y0, z0), y0, z0), (x(y1, z0), y1, z0), (x(y1, z1), y1, z1), (x(y0, z1), y0, z1)]
                for q in (p, p[::-1]):
                    k.face([k.bm.verts.new(v) for v in q], "cave_rock", uv(q), smooth=True, shade=0.55)
    p = [(-way - 0.1, -5.9, 2.15), (-way - 0.1, -3.6, 2.15), (way + 0.1, -3.6, 2.15), (way + 0.1, -5.9, 2.15)]
    k.face([k.bm.verts.new(v) for v in p], "rock", shade=0.4)
    for x, y, r in ((-2.3, -6.0, 0.8), (2.2, -5.9, 0.95), (-3.5, -5.6, 1.1), (3.6, -5.4, 0.9), (2.9, 2.9, 0.5), (-3.2, 2.6, 0.45)):
        for q in range(2):
            k.stone((r * 1.5, r * 1.2, r * 1.1), (x + q * r * 0.8, y + q * 0.2, r * 0.25 - q * 0.1), k.r.uniform(0, 3), ("bottom",))
    b.boxes += [[-4.9, 0.0, 2.2, 11.0, 3.0], [4.9, 0.0, 2.2, 11.0, 3.0], [0.0, -4.9, 11.0, 2.2, 3.0], [-3.4, 4.7, 4.3, 2.0, 3.0], [3.4, 4.7, 4.3, 2.0, 3.0]]
    b.doors.append([0.0, 4.7])
    b.put("bed", -2.7, -1.9, 0, solid=BED); b.put("crate_wood", 2.9, 1.9, 15, solid=(0.45, 0.45, 0.7), holds="crate"); b.put("jar", 3.1, -0.4); b.put("sack_bag", 2.6, 2.8, 40)
    b.put("suitcase", -3.0, 0.5, 80, holds="suitcase")
    b.high = 6.0; b.done()


# ---- What belongs to the villages and the empty stretches ----
def net_rack():
    k = Kit(71)
    for x in (-1.8, 0, 1.8):
        k.tube([(x, 0, -0.3), (x + 0.05, 0, 1.9)], 0.05, "wood", 5)
    k.tube([(-1.95, 0, 1.75), (1.95, 0, 1.75)], 0.035, "wood", 5)
    for s in (-1, 1):
        k.sheet(lambda u, v, s=s: Vector((-1.7 + u * 3.4, s * (0.06 + 0.22 * v), 1.75 - v * (1.2 + 0.25 * math.sin(u * 7 + s)))), 14, 3, "net" if False else "cloth_blue", 6)
    for i in range(7):
        blob(k, (-1.6 + i * 0.52, -0.30, 0.55 + 0.12 * math.sin(i)), (0.07, 0.07, 0.07), "fruit", None, 3, 6, (1.4, 0.8, 0.3))
    k.save("net_rack")


def granary():
    """A round store of clay on stone feet."""
    k = Kit(72)
    c = (1.0, 0.76, 0.54)
    for a in range(5):
        k.stone((0.4, 0.4, 0.5), (math.cos(a * 1.257) * 0.85, math.sin(a * 1.257) * 0.85, 0.12), a)
    k.tube([(0, 0, 0.35), (0, 0, 0.36), (0, 0, 1.2), (0, 0, 2.2), (0, 0, 2.5)], [0.2, 1.12, 1.25, 1.02, 0.85], "roof_clay", 14, shade=c)
    k.tube([(0, 0, 2.35), (0, 0, 3.5)], [1.35, 0.03], "straw", 14)
    k.box((0.5, 0.1, 0.5), (0, -1.16, 1.75), "wood", (0.15, 0, 0), shade=0.7)
    k.save("granary")


def hay_rack():
    k = Kit(73)
    for x in (-1.6, 1.6):
        for s in (-1, 1):
            k.tube([(x, s * 0.7, -0.2), (x, -s * 0.12, 2.1)], 0.045, "wood", 5)
    for i, (y, z) in enumerate(((0.52, 0.55), (0.32, 1.1), (0.12, 1.65))):
        for s in (-1, 1):
            k.tube([(-1.8, s * y, z), (1.8, s * y, z)], 0.03, "wood", 4)
    for s in (-1, 1):
        k.sheet(lambda u, v, s=s: Vector(((-1.6 + u * 3.2) * s * -1, s * (0.66 - v * 0.62) + s * 0.06 * noise.noise(Vector((u * 6, v * 4, s))), 0.35 + v * 1.65 + 0.12 * noise.noise(Vector((u * 5, v * 3, 9))))), 10, 4, "straw", 3)
    k.save("hay_rack")


def kiln():
    k = Kit(74)
    round_wall(k, [(1.9, -0.4), (1.75, 0.9), (1.45, 1.7), (1.15, 2.5), (0.55, 2.7)], 14, "stone", (0.86, 0.80, 0.72))
    k.tube([(0, 0, 2.70), (0, 0, 1.6)], [0.55, 0.5], "dark", 14)
    k.box((0.9, 0.5, 1.0), (0, -1.68, 0.5), "dark"); k.box((1.3, 0.4, 0.25), (0, -1.75, 1.1), "stone", shade=0.9)
    for i in range(22):
        a = k.r.uniform(0, 6.3); z = k.r.uniform(0, 2.1); r = 1.86 - z * 0.27
        k.stone((0.42, 0.18, 0.28), (math.cos(a) * r, math.sin(a) * r, z), a + math.pi / 2, ("back",), m="stone")
    k.save("kiln")


def hives():
    k = Kit(75)
    for i in range(4):
        x = -1.5 + i * 1.0
        k.box((0.62, 0.72, 0.10), (x, 0, 0.32), "wood", shade=0.7)
        for a in (-0.22, 0.22):
            k.box((0.08, 0.6, 0.32), (x + a, 0, 0.14), "wood", shade=0.6)
        c = [(1.0, 0.86, 0.42), (0.50, 0.72, 0.86), LIME, (0.62, 0.80, 0.56)][i]
        for j in range(2 + i % 2):
            k.box((0.50, 0.58, 0.28), (x, 0, 0.52 + j * 0.29), "painted", (0, 0, k.r.uniform(-0.05, 0.05)), 0.01, c)
        k.box((0.62, 0.70, 0.06), (x, 0, 0.40 + (2 + i % 2) * 0.29), "rusted")
        k.box((0.26, 0.03, 0.03), (x, -0.30, 0.42), "dark")
    k.save("hives")


def stones_ford():
    """Flat stones to step on, from bank to bank."""
    k = Kit(76)
    for i in range(9):
        x = -4.6 + i * 1.15
        k.stone((k.r.uniform(0.7, 0.95), k.r.uniform(0.6, 0.85), 0.42), (x, 0.35 * math.sin(i * 1.7), -0.12), k.r.uniform(-0.4, 0.4), ("bottom",))
    k.save("stones_ford")


SITES = {"cells": cells, "jail_door": jail_door, "fort_wall": fort_wall, "fort_broken": fort_broken, "fort_tower": fort_tower, "fort_gate": fort_gate, "shed": shed, "derrick": derrick, "blocks": blocks, "rails": rails, "minecart": minecart,
         "mill": mill, "mill_wheel": mill_wheel, "hut": hut, "cave": cave, "net_rack": net_rack, "granary": granary, "hay_rack": hay_rack, "kiln": kiln, "hives": hives, "stones_ford": stones_ford}
