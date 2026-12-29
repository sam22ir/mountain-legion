"""Everything built by hand in the valley: ruins, walls, the outpost, the truck, and the trees.

    python3 tools/blender/build_places.py [name ...]
Meshes only. Materials are names (stone, planks, canvas...) that the game swaps for its own shared
ones, and the texture lies on in metres, so a brick is the same size everywhere.
"""
import math
import os
import random
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector, noise

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "art", "places")
os.makedirs(OUT, exist_ok=True)
MATS = {}


class Kit:
    """Collects boxes, tubes and cards into one mesh, each with a material name."""

    def __init__(self, seed=1):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.col = self.bm.loops.layers.color.new("Color")
        self.names = []
        self.r = random.Random(seed)

    def slot(self, m):
        if m not in self.names:
            self.names.append(m)
        return self.names.index(m)

    def face(self, vs, m, uvs=None, smooth=False, shade=1.0):
        f = self.bm.faces.new(vs)
        f.material_index = self.slot(m)
        f.smooth = smooth
        f.normal_update()
        n = f.normal
        for i, l in enumerate(f.loops):
            if uvs:
                l[self.uv].uv = uvs[i]
            else:
                p = l.vert.co
                if abs(n.z) > 0.7:
                    l[self.uv].uv = (p.x, p.y)
                elif abs(n.x) > abs(n.y):
                    l[self.uv].uv = (p.y, p.z)
                else:
                    l[self.uv].uv = (p.x, p.z)
            l[self.col] = (shade, shade, shade, 1)
        return f

    def box(self, size, at, m, rot=(0, 0, 0), jitter=0.0, shade=1.0, taper=1.0):
        M = Matrix.Translation(at) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X")
        c = []
        for z in (-1, 1):
            for y in (-1, 1):
                for x in (-1, 1):
                    t = taper if z > 0 else 1.0
                    p = Vector((x * size[0] / 2 * t, y * size[1] / 2 * t, z * size[2] / 2))
                    p += Vector([self.r.uniform(-jitter, jitter) for _ in range(3)])
                    c.append(self.bm.verts.new(M @ p))
        loc = [(size[0], size[2]), (size[1], size[2]), (size[0], size[1])]
        for idx, (a, b) in zip(((0, 1, 5, 4), (3, 2, 6, 7), (2, 0, 4, 6), (1, 3, 7, 5), (4, 5, 7, 6), (2, 3, 1, 0)), (loc[0], loc[0], loc[1], loc[1], loc[2], loc[2])):
            o = self.r.random()
            self.face([c[i] for i in idx], m, [(o, o), (o + a, o), (o + a, o + b), (o, o + b)], shade=shade)

    def tube(self, pts, radii, m, n=7, cap=False, shade=1.0):
        rows = []
        pts = [Vector(p) for p in pts]
        run = 0.0
        runs = [0.0]
        for i in range(1, len(pts)):
            run += (pts[i] - pts[i - 1]).length
            runs.append(run)
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            q = d.to_track_quat("Z", "Y")
            rad = radii[i] if isinstance(radii, (list, tuple)) else radii
            rows.append([self.bm.verts.new(p + q @ Vector((math.cos(math.tau * k / n) * rad, math.sin(math.tau * k / n) * rad, 0))) for k in range(n)])
        for i in range(len(rows) - 1):
            for k in range(n):
                self.face((rows[i][k], rows[i][(k + 1) % n], rows[i + 1][(k + 1) % n], rows[i + 1][k]), m,
                          [(k / n, runs[i]), ((k + 1) / n, runs[i]), ((k + 1) / n, runs[i + 1]), (k / n, runs[i + 1])], smooth=True, shade=shade)
        if cap:
            self.face(rows[-1], m, smooth=False)
            self.face(rows[0][::-1], m, smooth=False)

    def sheet(self, f, nu, nv, m, scale=1.0, smooth=True, both=False):
        """A grid from a function of (u, v) in 0..1."""
        g = [[self.bm.verts.new(f(u / nu, v / nv)) for u in range(nu + 1)] for v in range(nv + 1)]
        for v in range(nv):
            for u in range(nu):
                if m in ("canvas", "flag") or m.startswith("cloth"):
                    # Cloth is seen from both sides.
                    c = [g[v][u], g[v + 1][u], g[v + 1][u + 1], g[v][u + 1]]
                    self.face([self.bm.verts.new(q.co) for q in c], m,
                              [(u / nu * scale, 1 - v / nv * scale), (u / nu * scale, 1 - (v + 1) / nv * scale), ((u + 1) / nu * scale, 1 - (v + 1) / nv * scale), ((u + 1) / nu * scale, 1 - v / nv * scale)], smooth=smooth, shade=0.8)
                self.face((g[v][u], g[v][u + 1], g[v + 1][u + 1], g[v + 1][u]), m,
                          [(u / nu * scale, v / nv * scale), ((u + 1) / nu * scale, v / nv * scale), ((u + 1) / nu * scale, (v + 1) / nv * scale), (u / nu * scale, (v + 1) / nv * scale)], smooth=smooth)

    def wall(self, a, b, height, thick, m, broken=0.0, seed=0, step=0.45, base=-0.4, holes=()):
        """A dry stone wall from a to b. broken: how far the top has fallen in. holes: (from, to, sill, top)."""
        a, b = Vector((*a, 0)), Vector((*b, 0))
        L = (b - a).length
        d = (b - a) / L
        nrm = Vector((-d.y, d.x, 0))
        cuts = sorted(set([0.0, L] + [round(i * step, 3) for i in range(1, int(L / step))] + [x for h in holes for x in h[:2]]))
        def top(x):
            if broken <= 0:
                return height + noise.noise(Vector((x * 1.3, seed, 0))) * 0.05
            k = noise.noise(Vector((x * 0.55, seed * 3.7, 1.3))) * 0.9 + noise.noise(Vector((x * 1.9, seed, 5))) * 0.4
            return max(0.35, height * (1 - broken * (0.45 + k)))
        for i in range(len(cuts) - 1):
            x0, x1 = cuts[i], cuts[i + 1]
            if x1 - x0 < 0.02:
                continue
            spans = [(base, None)]
            for h in holes:
                if x0 >= h[0] - 1e-3 and x1 <= h[1] + 1e-3:
                    spans = [(base, h[2]), (h[3], None)]
            for lo, hi in spans:
                t0, t1 = (top(x0), top(x1)) if hi is None else (hi, hi)
                if hi is None and (t0 <= lo or t1 <= lo):
                    continue
                if hi is not None and hi <= lo:
                    continue
                w = thick / 2
                v = []
                for x, t in ((x0, t0), (x1, t1)):
                    j = noise.noise(Vector((x, seed, 9))) * 0.03
                    for s in (-1, 1):
                        for z in (lo, t):
                            v.append(self.bm.verts.new(a + d * x + nrm * (s * w + j) + Vector((0, 0, z))))
                q = lambda ix, uv: self.face([v[k] for k in ix], m, uv)
                q((0, 4, 5, 1), [(x0, lo), (x1, lo), (x1, t1), (x0, t0)])
                q((6, 2, 3, 7), [(x1, lo), (x0, lo), (x0, t0), (x1, t1)])
                q((1, 5, 7, 3), [(x0, 0), (x1, 0), (x1, thick), (x0, thick)])
                q((2, 0, 1, 3), [(0, lo), (thick, lo), (thick, t0), (0, t0)])
                q((4, 6, 7, 5), [(0, lo), (thick, lo), (thick, t1), (0, t1)])
                if lo > 0:
                    q((0, 2, 6, 4), [(x0, 0), (x0, thick), (x1, thick), (x1, 0)])

    def rubble(self, at, spread, count, m, size=(0.12, 0.38)):
        for _ in range(count):
            a, r = self.r.uniform(0, math.tau), spread * math.sqrt(self.r.random())
            s = self.r.uniform(*size)
            self.box((s, s * self.r.uniform(0.6, 1), s * self.r.uniform(0.45, 0.8)), (at[0] + math.cos(a) * r, at[1] + math.sin(a) * r, at[2] + s * 0.2), m,
                     (self.r.uniform(-0.4, 0.4), self.r.uniform(-0.4, 0.4), self.r.uniform(0, 3)), jitter=s * 0.14)

    def card(self, at, x, y, m, normal_from=None, cell=(0, 0, 1, 1), shade=1.0):
        at, x, y = Vector(at), Vector(x), Vector(y)
        vs = [self.bm.verts.new(at - x), self.bm.verts.new(at + x), self.bm.verts.new(at + x + y), self.bm.verts.new(at - x + y)]
        u0, v0, u1, v1 = cell
        self.face(vs, m, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], smooth=True, shade=shade)

    def save(self, name, soft_normals=None):
        bm = self.bm
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        for n in self.names:
            if n not in MATS or MATS[n] is None:
                mt = bpy.data.materials.new(n)
                mt.use_backface_culling = True
                MATS[n] = mt
            me.materials.append(MATS[n])
        if soft_normals:
            # Leaves lit as one soft crown instead of as flat cards.
            nr = []
            leaf = {i for i, n in enumerate(self.names) if n.startswith("leaf")}
            for p in me.polygons:
                for li in p.loop_indices:
                    v = me.vertices[me.loops[li].vertex_index].co
                    if p.material_index in leaf:
                        nr.append(((v - Vector(soft_normals)).normalized() + Vector((0, 0, 0.55))).normalized())
                    else:
                        nr.append(me.vertices[me.loops[li].vertex_index].normal)
            me.normals_split_custom_set(nr)
        o = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(o)
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", use_selection=True, export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=True)
        print("PLACE", name, sum(len(p.vertices) - 2 for p in me.polygons), "tris", [round(v, 1) for v in o.dimensions], self.names)


def house(name, w, d, h, broken, seed, roof="none"):
    k = Kit(seed)
    t = 0.45
    x, y = w / 2, d / 2
    k.wall((-x, -y), (x, -y), h, t, "stone", broken, seed, holes=[(w * 0.42, w * 0.42 + 1.15, -0.4, 2.05)] )
    k.wall((x, -y), (x, y), h, t, "stone", broken * 1.1, seed + 1, holes=[(d * 0.45, d * 0.45 + 0.7, 1.05, 1.75)])
    k.wall((x, y), (-x, y), h, t, "stone", broken * 0.9, seed + 2)
    k.wall((-x, y), (-x, -y), h, t, "stone", broken * 1.2, seed + 3, holes=[(d * 0.35, d * 0.35 + 0.7, 1.05, 1.75)])
    door = -x + w * 0.42 + 0.575
    k.box((1.5, 0.5, 0.16), (door, -y, 2.13), "wood", shade=0.6)
    if roof == "flat":
        for i in range(int(w / 0.7)):
            k.tube([(-x + 0.4 + i * 0.7, -y - 0.35, h - 0.12), (-x + 0.4 + i * 0.7, y + 0.35, h - 0.12)], 0.07, "wood", 6, True, 0.7)
        k.box((w + 0.35, d + 0.35, 0.24), (0, 0, h + 0.08), "clay", jitter=0.02)
        k.wall((-x - 0.05, -y - 0.05), (x + 0.05, -y - 0.05), h + 0.38, 0.3, "clay", 0, seed, base=h + 0.1)
        k.wall((-x - 0.05, y + 0.05), (x + 0.05, y + 0.05), h + 0.38, 0.3, "clay", 0, seed, base=h + 0.1)
        k.box((1.0, 0.08, 2.0), (door, -y + 0.05, 1.0), "wood", shade=0.8)
    if roof == "burnt":
        for i in range(int(w / 0.8)):
            if k.r.random() < 0.3:
                continue
            xx = -x + 0.5 + i * 0.8
            fall = k.r.random() < 0.55
            a = (xx, -y + 0.1, h * (0.55 if not fall else 0.05) + 0.3)
            b = (xx + k.r.uniform(-0.5, 0.5), y - 0.1, h * 0.72)
            k.tube([a, b], 0.075, "charred", 6, True)
        k.rubble((0, 0.3, 0), min(x, y) * 0.8, 16, "charred", (0.15, 0.5))
    if broken > 0:
        k.rubble((x * 0.7, -y - 0.6, 0), 1.1, 14, "stone")
        k.rubble((-x - 0.5, y * 0.4, 0), 1.0, 12, "stone")
    k.save(name)


def low_wall(name, length, h, broken, seed):
    k = Kit(seed)
    k.wall((-length / 2, 0), (length / 2, 0), h, 0.48, "stone", broken, seed, step=0.35)
    k.rubble((length * 0.2, 0.55, 0), 0.7, 6, "stone", (0.1, 0.26))
    k.save(name)


def well():
    k = Kit(3)
    n = 12
    for i in range(n):
        a = math.tau * i / n
        for j in range(3):
            k.box((0.46, 0.30, 0.27), (math.cos(a + j * 0.26) * 0.85, math.sin(a + j * 0.26) * 0.85, 0.12 + j * 0.26), "stone", (0, 0, a + j * 0.26 + math.pi / 2), 0.02)
    k.box((1.5, 1.5, 0.02), (0, 0, 0.35), "dark")
    for s in (-1, 1):
        k.tube([(s * 0.95, 0, 0), (s * 0.85, 0, 2.0)], 0.06, "wood", 6)
    k.tube([(-1.0, 0, 1.95), (1.0, 0, 1.95)], 0.07, "wood", 6, True)
    k.tube([(0, 0, 1.9), (0.02, 0, 0.9)], 0.014, "rope", 4)
    k.save("well")


def sandbags(name, length, rows, seed):
    k = Kit(seed)
    for j in range(rows):
        n = int(length / 0.52)
        for i in range(n + (j % 2)):
            x = -length / 2 + 0.26 + i * 0.52 - (0.26 if j % 2 else 0)
            for yy in ((-0.17, 0.17) if j < rows - 1 else (0,)):
                sx, sy, sz = 0.30, 0.20, 0.13
                c = Vector((x + k.r.uniform(-0.02, 0.02), yy + k.r.uniform(-0.02, 0.02), 0.11 + j * 0.20))
                def f(u, v, c=c, sx=sx, sy=sy, sz=sz):
                    a, b = u * math.tau, (v - 0.5) * math.pi
                    p = lambda t, e: math.copysign(abs(t) ** e, t)
                    return c + Vector((p(math.cos(a), 0.6) * p(math.cos(b), 0.5) * sx, p(math.sin(a), 0.6) * p(math.cos(b), 0.5) * sy, p(math.sin(b), 0.8) * sz))
                k.sheet(f, 6, 3, "sack")
    k.save(name)


def tent(name, w, d, h, side, seed):
    k = Kit(seed)
    x, y = w / 2, d / 2
    def roof(sgn):
        def f(u, v):
            yy = -y + u * d
            sag = math.sin(u * math.pi * 3) * 0.03 - math.sin(v * math.pi) * 0.10
            return Vector((sgn * x * v * 1.06, yy, h - (h - side) * v + sag))
        return f
    k.sheet(roof(1), 8, 5, "canvas", 3)
    k.sheet(roof(-1), 8, 5, "canvas", 3)
    for s in (1, -1):
        k.sheet(lambda u, v, s=s: Vector((s * (x + 0.02 + 0.10 * v), -y + u * d, side * (1 - v) + 0.02 + math.sin(u * 20) * 0.0)), 6, 2, "canvas", 2)
    for s in (-1, 1):
        yy = s * y
        gap = 0.55 if s < 0 else 0.0
        for q in (-1, 1):
            a = Vector((q * gap, yy, 0))
            b = Vector((q * x, yy, 0))
            vs = [k.bm.verts.new(p) for p in (a, b, Vector((q * x, yy, side)), Vector((0, yy, h)))]
            k.face(vs, "canvas", [(0, 0), (1, 0), (1, 1), (0, 1.6)])
            k.face([k.bm.verts.new(p.co) for p in vs[::-1]], "canvas", [(0, 0), (1, 0), (1, 1), (0, 1.6)], shade=0.8)
    if True:
        for s in (-1, 1):
            k.tube([(0, s * y, 0), (0, s * (y + 0.02), h + 0.25)], 0.04, "wood", 5)
            for q in (-1, 1):
                k.tube([(q * x, s * y, side), (q * (x + 1.0), s * (y + 0.5), 0.0)], 0.012, "rope", 3)
    k.save(name)


def tower():
    k = Kit(8)
    H = 4.3
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.tube([(sx * 1.35, sy * 1.35, -0.3), (sx * 1.05, sy * 1.05, H + 2.1)], 0.10, "wood", 6)
    for z0, z1 in ((0.4, 2.2), (2.2, 4.0)):
        for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            r0, r1 = 1.33 - z0 * 0.045, 1.33 - z1 * 0.045
            k.tube([(a[0] * r0, a[1] * r0, z0), (b[0] * r1, b[1] * r1, z1)], 0.05, "wood", 5)
    for i in range(10):
        k.box((0.27, 2.9, 0.07), (-1.3 + i * 0.29, 0, H), "wood", jitter=0.01, shade=k.r.uniform(0.7, 1))
    for a, b in (((-1.35, -1.35), (1.35, -1.35)), ((1.35, -1.35), (1.35, 1.35)), ((-1.35, 1.35), (1.35, 1.35)), ((-1.35, -1.35), (-1.35, 1.35))):
        for z in (0.35, 0.65, 0.95):
            c = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, H + z)
            sz = (abs(b[0] - a[0]) + 0.1 if a[0] != b[0] else 0.05, abs(b[1] - a[1]) + 0.1 if a[1] != b[1] else 0.05, 0.22)
            k.box(sz, c, "wood", jitter=0.012, shade=k.r.uniform(0.7, 1))
    k.box((3.5, 3.5, 0.06), (0, 0, H + 2.25), "tin", (0.12, 0, 0))
    for z in range(11):
        k.tube([(-0.25, -1.65 + z * 0.02, 0.35 + z * 0.4), (0.25, -1.65 + z * 0.02, 0.35 + z * 0.4)], 0.025, "wood", 5)
    for s in (-1, 1):
        k.tube([(s * 0.27, -1.7, 0), (s * 0.27, -1.42, H + 0.6)], 0.035, "wood", 5)
    k.save("tower")


def wire():
    k = Kit(4)
    for x in (-2, 0, 2):
        k.tube([(x, 0, -0.3), (x + k.r.uniform(-0.05, 0.05), 0, 1.35)], 0.05, "wood", 5)
    for z in (0.35, 0.75, 1.15):
        pts = [(-2 + i * 0.5, math.sin(i * 1.7) * 0.02, z - 0.03 * math.sin((i % 4) / 4 * math.pi)) for i in range(9)]
        k.tube(pts, 0.010, "steel", 3)
        for i in range(24):
            p = Vector((-2 + i / 6, 0, z - 0.01))
            k.tube([p + Vector((0, -0.035, -0.03)), p + Vector((0, 0.035, 0.03))], 0.006, "steel", 3)
    # A coil on the ground in front of it.
    coil = []
    for i in range(110):
        a = i / 110 * math.tau * 11
        coil.append((-2 + i / 110 * 4, 0.45 + math.cos(a) * 0.32, 0.34 + math.sin(a) * 0.32))
    k.tube(coil, 0.010, "steel", 3)
    k.save("wire")


def flag():
    k = Kit(2)
    k.tube([(0, 0, 0), (0, 0, 7.6)], [0.06, 0.035], "steel", 7, True)
    for i in range(10):
        a = math.tau * i / 10
        k.box((0.28, 0.24, 0.2), (math.cos(a) * 0.45, math.sin(a) * 0.45, 0.06), "stone", (0, 0, a), 0.03)
    k.sheet(lambda u, v: Vector((0.05 + u * 1.85, math.sin(u * 7.0 + v) * 0.13 * u, 6.2 + v * 1.25 - u * u * 0.16)), 12, 6, "flag", 1.0)
    k.save("flag")


def mast():
    k = Kit(2)
    for i in range(3):
        a = math.tau * i / 3
        k.tube([(math.cos(a) * 0.25, math.sin(a) * 0.25, 0), (math.cos(a) * 0.08, math.sin(a) * 0.08, 8.5)], 0.022, "steel", 5)
        k.tube([(0, 0, 7.6), (math.cos(a + 0.5) * 4.0, math.sin(a + 0.5) * 4.0, 0)], 0.008, "steel", 3)
    for z in range(16):
        r0, r1 = 0.25 - z * 0.0105, 0.25 - (z + 1) * 0.0105
        for i in range(3):
            a, b = math.tau * i / 3, math.tau * (i + 1) / 3
            k.tube([(math.cos(a) * r0, math.sin(a) * r0, z * 0.52), (math.cos(b) * r1, math.sin(b) * r1, (z + 1) * 0.52)], 0.010, "steel", 3)
    k.tube([(0, 0, 8.4), (0, 0, 10.6)], 0.014, "steel", 4)
    k.save("mast")


def truck():
    k = Kit(6)
    P = "army_paint"
    k.box((1.0, 6.3, 0.18), (0, 0, 0.82), "dark")
    # Bonnet, cab, bed.
    k.box((1.15, 1.35, 0.62), (0, -2.55, 1.22), P, jitter=0.0, taper=0.94)
    k.box((1.02, 0.05, 0.55), (0, -3.25, 1.18), "dark")
    for i in range(7):
        k.box((0.05, 0.06, 0.52), (-0.42 + i * 0.14, -3.28, 1.18), P)
    for s in (-1, 1):
        k.sheet(lambda u, v, s=s: Vector((s * (0.56 + v * 0.55), -3.15 + u * 1.45, 1.08 + math.sin(u * math.pi) * 0.22 - v * 0.03)), 8, 1, P)
        k.sheet(lambda u, v, s=s: Vector((s * 1.11, -3.15 + u * 1.45, 1.05 + math.sin(u * math.pi) * 0.22 - v * 0.16)), 8, 1, P)
        k.tube([(s * 0.78, -3.18, 1.32), (s * 0.78, -3.28, 1.32)], 0.13, "glass", 10, True)
        k.box((0.06, 1.15, 0.72), (s * 1.0, -1.25, 1.42), P)
    k.box((2.02, 0.08, 0.45), (0, -1.86, 1.38), P)
    k.box((1.94, 0.05, 0.50), (0, -1.86, 1.90), "glass", (0.12, 0, 0))
    k.box((2.05, 1.3, 0.09), (0, -1.25, 2.20), "canvas", jitter=0.02)
    for s in (-1, 1):
        k.box((0.07, 0.07, 0.62), (s * 0.97, -1.86, 1.88), P)
        k.box((0.07, 0.07, 0.62), (s * 0.97, -0.66, 1.88), P)
    k.box((1.9, 0.08, 1.35), (0, -0.62, 1.5), P)
    k.box((1.9, 0.5, 0.5), (0, -0.95, 1.15), "canvas")
    k.box((2.25, 3.7, 0.12), (0, 1.35, 1.08), "wood")
    for s in (-1, 1):
        for z in (1.28, 1.52, 1.76):
            k.box((0.05, 3.7, 0.18), (s * 1.12, 1.35, z), P)
    k.box((2.25, 0.06, 0.55), (0, 3.2, 1.40), P)
    k.sheet(lambda u, v: Vector((math.cos(math.pi * (1 - u)) * 1.14 * (1 if 0.12 < u < 0.88 else 1.0), -0.45 + v * 3.62, 1.82 + (math.sin(math.pi * u) ** 0.55) * 0.95 - abs(math.sin(v * math.pi * 4)) * -0.03)), 12, 8, "canvas", 3)
    for y in (-2.45, 0.75, 1.95):
        for s in (-1, 1):
            w = 0.24 if y < 0 else 0.42
            x = s * (0.92 if y < 0 else 0.86)
            k.tube([(x - w / 2, y, 0.47), (x + w / 2, y, 0.47)], 0.47, "tyre", 16, True)
            k.tube([(x + s * w / 2, y, 0.47), (x + s * (w / 2 + 0.02), y, 0.47)], 0.24, P, 12, True)
    k.box((2.1, 0.12, 0.16), (0, -3.42, 0.78), P)
    k.save("truck")


def bridge():
    k = Kit(5)
    for s in (-1, 1):
        k.box((0.30, 9.4, 0.36), (s * 1.3, 0, -0.26), "wood", shade=0.7)
        for i in range(5):
            k.box((0.13, 0.13, 1.05), (s * 1.62, -4.2 + i * 2.1, 0.45), "wood", shade=0.8)
        k.box((0.09, 9.0, 0.12), (s * 1.62, 0, 0.92), "wood", (0.0, 0, 0), 0.01)
    for i in range(34):
        k.box((3.4, 0.25, 0.08), (k.r.uniform(-0.05, 0.05), -4.55 + i * 0.276, -0.04), "wood", (0, 0, k.r.uniform(-0.02, 0.02)), 0.006, k.r.uniform(0.65, 1.05))
    k.save("bridge")


def cell():
    k = Kit(12)
    w, d, h = 3.4, 3.0, 2.5
    x, y = w / 2, d / 2
    k.wall((-x, y), (-x, -y), h, 0.4, "stone", 0, 1)
    k.wall((x, -y), (x, y), h, 0.4, "stone", 0, 2)
    k.wall((x, y), (-x, y), h, 0.4, "stone", 0, 3, holes=[(1.3, 2.1, 1.5, 2.0)])
    k.wall((-x, -y), (x, -y), h, 0.4, "stone", 0, 4, holes=[(1.1, 2.3, -0.4, 2.1)])
    k.box((w + 0.5, d + 0.5, 0.08), (0, 0, h + 0.1), "tin", (0.06, 0, 0))
    k.save("cell")
    k = Kit(13)
    for i in range(8):
        k.tube([(0.03 + i * 0.16, 0, 0.02), (0.03 + i * 0.16, 0, 2.08)], 0.018, "steel", 5)
    for z in (0.08, 1.05, 2.02):
        k.box((1.2, 0.04, 0.06), (0.6, 0, z), "steel")
    k.save("cell_door")


def pine(name, h, seed):
    k = Kit(seed)
    r = k.r
    lean = Vector((r.uniform(-0.05, 0.05), r.uniform(-0.05, 0.05), 1))
    pts = [lean * (h * t) + Vector((math.sin(t * 5 + seed) * 0.10, math.cos(t * 4 + seed) * 0.10, 0)) for t in (0, 0.2, 0.4, 0.6, 0.8, 1.0)]
    k.tube([p - Vector((0, 0, 0.3)) if i == 0 else p for i, p in enumerate(pts)], [h * 0.030, h * 0.022, h * 0.018, h * 0.013, h * 0.008, 0.01], "bark", 8)
    z = h * 0.34
    while z < h * 1.0:
        t = z / h
        reach = h * 0.33 * (1 - ((t - 0.30) / 0.72) ** 1.6) + 0.25
        n = 5 if t < 0.8 else 4
        a0 = r.uniform(0, math.tau)
        base = lean * z
        for i in range(n):
            a = a0 + math.tau * i / n + r.uniform(-0.25, 0.25)
            d = Vector((math.cos(a), math.sin(a), r.uniform(0.08, 0.30)))
            side = Vector((-math.sin(a), math.cos(a), r.uniform(-0.25, 0.25)))
            ln = reach * r.uniform(0.8, 1.15)
            sh = r.uniform(0.75, 1.05) * (0.62 + 0.45 * t)
            k.card(base, side * ln * 0.50, d * ln, "leaf_pine_b" if i % 2 else "leaf_pine_a", shade=sh)
            # A second leaf across the first one, so the branch has body from every side.
            up = Vector((d.x * 0.15, d.y * 0.15, 1)).normalized()
            k.card(base + d * ln * 0.45 - up * ln * 0.30, side.cross(up).normalized() * ln * 0.42, up * ln * 0.62, "leaf_pine_a", shade=sh)
        z += h * r.uniform(0.085, 0.11)
    k.card(lean * h * 0.93, (0.45, 0, 0), (0, 0, h * 0.13), "leaf_pine_a")
    k.card(lean * h * 0.93, (0, 0.45, 0), (0, 0, h * 0.13), "leaf_pine_a")
    k.save(name, soft_normals=(0, 0, h * 0.45))


def olive(name, h, seed):
    k = Kit(seed)
    r = k.r
    fork = Vector((r.uniform(-0.15, 0.15), r.uniform(-0.15, 0.15), h * 0.30))
    k.tube([(0, 0, -0.3), (0.05, 0.03, h * 0.12), fork], [0.30, 0.21, 0.17], "bark", 8)
    tips = []
    for i in range(4):
        a = math.tau * i / 4 + r.uniform(-0.4, 0.4)
        tip = fork + Vector((math.cos(a) * h * 0.24, math.sin(a) * h * 0.24, h * r.uniform(0.22, 0.34)))
        mid = (fork + tip) / 2 + Vector((math.cos(a) * 0.12, math.sin(a) * 0.12, -0.05))
        k.tube([fork, mid, tip], [0.13, 0.09, 0.03], "bark", 6)
        tips.append(tip)
    tips.append(fork + Vector((0, 0, h * 0.42)))
    for t in tips:
        for j in range(7):
            u = Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0.2, 0.8))).normalized()
            s = h * r.uniform(0.17, 0.24)
            x = u.orthogonal().normalized()
            x.rotate(Matrix.Rotation(r.uniform(0, 6.28), 3, u))
            k.card(t + u * s * 0.35 - u.cross(x) * s, x * s, u.cross(x) * s * 2, "leaf_bush_b" if j % 2 else "leaf_bush_a", shade=0.68 + 0.4 * (0.5 + 0.5 * u.z))
    k.save(name, soft_normals=(0, 0, h * 0.42))


def bush(name, h, seed):
    k = Kit(seed)
    r = k.r
    n = 5
    for i in range(n):
        a = math.pi * i / n + r.uniform(-0.15, 0.15)
        x = Vector((math.cos(a), math.sin(a), 0)) * h * 0.62
        off = Vector((-math.sin(a), math.cos(a), 0)) * r.uniform(-0.18, 0.18) * h
        k.card(off, x, Vector((off.x * 0.6, off.y * 0.6, h)), "leaf_bush_a", shade=r.uniform(0.8, 1.05))
    for i in range(3):
        a = r.uniform(0, 6.28)
        x = Vector((math.cos(a), math.sin(a), r.uniform(-0.2, 0.2))) * h * 0.55
        y = Vector((-math.sin(a), math.cos(a), r.uniform(-0.2, 0.3))) * h * 1.1
        k.card(Vector((0, 0, h * (0.35 + 0.18 * i))) - y / 2, x, y, "leaf_bush_b", shade=0.75 + 0.12 * i)
    k.save(name, soft_normals=(0, 0, -h * 0.1))


def tuft(name, card, h, seed):
    k = Kit(seed)
    for i in range(3):
        a = math.pi * i / 3 + 0.2
        k.card((0, 0, -0.02), Vector((math.cos(a), math.sin(a), 0)) * h * 0.62, (0, 0, h), "leaf_" + card, shade=1.0)
    k.save(name, soft_normals=(0, 0, -h * 4))


def blob(k, at, size, m, turn=None, rows=4, n=8, shade=1.0, dark=0.0):
    """A rounded lump: a pad of prickly pear, a stone, a goat's belly. dark: how much its underside sinks into shade."""
    at, turn = Vector(at), turn or Matrix.Identity(3)
    ring = []
    for i in range(1, rows):
        f = math.pi * i / rows
        ring.append([k.bm.verts.new(at + turn @ Vector((math.sin(f) * math.cos(math.tau * j / n) * size[0], math.sin(f) * math.sin(math.tau * j / n) * size[1], -math.cos(f) * size[2]))) for j in range(n)])
    lo, hi = k.bm.verts.new(at + turn @ Vector((0, 0, -size[2]))), k.bm.verts.new(at + turn @ Vector((0, 0, size[2])))
    for j in range(n):
        j2 = (j + 1) % n
        k.face((lo, ring[0][j2], ring[0][j]), m, smooth=True, shade=shade * (1 - dark))
        k.face((hi, ring[-1][j], ring[-1][j2]), m, smooth=True, shade=shade)
        for i in range(len(ring) - 1):
            k.face((ring[i][j], ring[i][j2], ring[i + 1][j2], ring[i + 1][j]), m, smooth=True, shade=shade * (1 - dark * (1 - (i + 1) / rows)))


def cactus(name, pads, seed):
    """Prickly pear, the hedge of every village here."""
    k = Kit(seed)
    r = k.r
    tips = []
    def pad(at, up, face, s, depth):
        side = up.cross(face).normalized()
        turn = Matrix((side, side.cross(up).normalized() * -1, up)).transposed()
        blob(k, at + up * s * 0.92, (s * 0.72, s * 0.15, s), "cactus", turn, 3, 7, r.uniform(0.80, 1.12) * (0.72 + 0.10 * depth), 0.25)
        tips.append((at + up * s * 1.85, up, side, s, depth))
    for i in range(4):
        a = math.tau * i / 4 + r.uniform(-0.5, 0.5)
        up = Vector((math.cos(a) * 0.45, math.sin(a) * 0.45, 1)).normalized()
        pad(Vector((math.cos(a) * 0.28, math.sin(a) * 0.28, -0.08)), up, Vector((-math.sin(a), math.cos(a), r.uniform(-0.3, 0.3))), r.uniform(0.28, 0.36), 0)
    while len(tips) < pads:
        at, up, side, s, depth = tips[r.randrange(max(0, len(tips) - 9), len(tips))]
        if depth > 3:
            continue
        lean = (up * 0.8 + side * r.uniform(-0.9, 0.9) + Vector((r.uniform(-0.3, 0.3), r.uniform(-0.3, 0.3), 0.5))).normalized()
        pad(at - up * s * 0.12 + side * r.uniform(-0.3, 0.3) * s, lean, Vector((r.gauss(0, 1), r.gauss(0, 1), 0.2)), s * r.uniform(0.74, 0.95), depth + 1)
    for at, up, side, s, depth in tips[4:]:
        for i in range(r.choice((0, 1, 2, 3))):
            blob(k, at - up * s * 0.06 + side * (i - 1) * s * 0.32, (0.035, 0.035, 0.055), "fruit", None, 2, 4, r.uniform(0.7, 1.2))
    k.save(name)


def haystack():
    k = Kit(31)
    prof = [(1.25, 0.0), (1.38, 0.35), (1.22, 0.85), (0.85, 1.35), (0.42, 1.75), (0.08, 1.98)]
    rows = []
    for i, (rad, z) in enumerate(prof):
        rows.append([k.bm.verts.new(Vector((math.cos(math.tau * j / 14) * rad * k.r.uniform(0.94, 1.06), math.sin(math.tau * j / 14) * rad * k.r.uniform(0.94, 1.06), z - 0.05))) for j in range(14)])
    for i in range(len(rows) - 1):
        for j in range(14):
            j2 = (j + 1) % 14
            k.face((rows[i][j], rows[i][j2], rows[i + 1][j2], rows[i + 1][j]), "straw", [(j / 4, prof[i][1]), ((j + 1) / 4, prof[i][1]), ((j + 1) / 4, prof[i + 1][1]), (j / 4, prof[i + 1][1])], smooth=True, shade=k.r.uniform(0.82, 1.08) * (0.7 + 0.06 * i))
    k.tube([(0, 0, 1.6), (0.04, 0.02, 2.5)], 0.045, "bark", 6, True)
    for i in range(16):
        a = k.r.uniform(0, math.tau)
        k.box((0.6, 0.16, 0.03), (math.cos(a) * k.r.uniform(1.35, 1.9), math.sin(a) * k.r.uniform(1.35, 1.9), 0.03), "straw", (0, 0, k.r.uniform(0, 3)), 0.02, 0.8)
    k.save("haystack")


def woodpile():
    k = Kit(17)
    for row in range(4):
        for i in range(8 - row):
            x = (i - (7 - row) / 2) * 0.23
            k.tube([(x, -0.55 + k.r.uniform(-0.08, 0.08), 0.10 + row * 0.19), (x, 0.55 + k.r.uniform(-0.08, 0.08), 0.10 + row * 0.19)], k.r.uniform(0.09, 0.115), "bark", 6, True, k.r.uniform(0.7, 1.1))
    k.save("woodpile")


def washing():
    """A line between two posts with what was drying on it that morning."""
    k = Kit(5)
    for x in (-2.2, 2.2):
        k.tube([(x, 0, -0.3), (x * 1.02, 0.03, 1.95)], 0.05, "bark", 6, True)
    sag = lambda x: 1.88 - 0.20 * (1 - (x / 2.2) ** 2)
    k.tube([(x, 0, sag(x)) for x in (-2.2, -1.1, 0, 1.1, 2.2)], 0.012, "rope", 4)
    for x0, w, h, m in ((-1.75, 1.0, 1.15, "cloth_white"), (-0.45, 0.75, 0.85, "cloth_red"), (0.6, 1.15, 1.25, "cloth_blue")):
        k.sheet(lambda u, v, x0=x0, w=w, h=h: Vector((x0 + u * w, 0.10 * math.sin(u * 7 + x0 * 3) * v + 0.16 * v * v, sag(x0 + u * w) - v * h)), 6, 4, m)
    k.save("washing")


def cart():
    """A farm cart with one wheel off."""
    k = Kit(9)
    tilt = Matrix.Rotation(0.26, 3, "Y")
    def b(size, at, rot=(0, 0, 0)):
        k.box(size, tilt @ Vector(at) + Vector((0, 0, 0.62)), "wood", (rot[0], rot[1] + 0.26, rot[2]), 0.012, k.r.uniform(0.75, 1.05))
    for i in range(6):
        b((0.22, 2.3, 0.05), (-0.62 + i * 0.25, 0, 0))
    for x in (-0.74, 0.74):
        b((0.05, 2.3, 0.26), (x, 0, 0.17))
        b((0.08, 4.0, 0.09), (x * 0.8, 0.85, -0.07))
    b((1.5, 0.05, 0.26), (0, -1.15, 0.17))
    k.tube([tilt @ Vector((-1.0, 0, -0.12)) + Vector((0, 0, 0.62)), tilt @ Vector((1.0, 0, -0.12)) + Vector((0, 0, 0.62))], 0.05, "bark", 6, True)
    def wheel(M):
        ring = [M @ Vector((0, math.cos(math.tau * i / 14) * 0.55, math.sin(math.tau * i / 14) * 0.55)) for i in range(15)]
        k.tube(ring, 0.055, "wood", 5)
        for i in range(8):
            a = math.tau * i / 8
            k.tube([M @ Vector((0, 0, 0)), M @ Vector((0, math.cos(a) * 0.55, math.sin(a) * 0.55))], 0.028, "wood", 4)
    wheel(Matrix.Translation((-1.0, 0, 0.55)))
    wheel(Matrix.Translation((1.5, -0.5, 0.06)) @ Matrix.Rotation(math.pi / 2 - 0.05, 4, "Y"))
    k.save("cart")


def grave():
    k = Kit(23)
    blob(k, (0, 0, -0.10), (0.48, 1.05, 0.32), "earth", None, 4, 10, 0.95)
    for i in range(15):
        a = math.tau * i / 15
        k.box((0.24, 0.17, 0.17), (math.cos(a) * 0.52, math.sin(a) * 1.10, 0.05), "stone", (0, 0, a), 0.03, k.r.uniform(0.75, 1.1))
    k.box((0.44, 0.10, 0.72), (0, 1.02, 0.28), "stone", (0.08, 0.04, 0), 0.03, 1.05, 0.8)
    k.box((0.30, 0.09, 0.42), (0, -1.06, 0.16), "stone", (-0.06, 0, 0), 0.03, 0.95, 0.8)
    k.save("grave")


def cairn():
    k = Kit(41)
    z = 0.0
    for i in range(9):
        s = 0.62 - i * 0.055
        k.box((s, s * 0.85, 0.17), (k.r.uniform(-0.05, 0.05), k.r.uniform(-0.05, 0.05), z + 0.07), "stone", (k.r.uniform(-0.05, 0.05), k.r.uniform(-0.05, 0.05), k.r.uniform(0, 3)), 0.05, k.r.uniform(0.75, 1.1))
        z += 0.155
    k.rubble((0, 0, 0), 0.8, 9, "stone", (0.1, 0.24))
    k.save("cairn")


def pen():
    """Four metres of a fence made of branches."""
    k = Kit(3)
    for i in range(4):
        x = -2 + i * 1.33
        k.tube([(x, 0, -0.3), (x + k.r.uniform(-0.06, 0.06), k.r.uniform(-0.05, 0.05), 1.15)], 0.05, "bark", 6, True)
    for z in (0.35, 0.68, 1.0):
        k.tube([(-2.15, 0.05, z + k.r.uniform(-0.08, 0.08)), (0, k.r.uniform(-0.04, 0.08), z + k.r.uniform(-0.08, 0.08)), (2.15, 0.05, z + k.r.uniform(-0.08, 0.08))], 0.034, "bark", 5, True)
    k.save("pen")


def goat(name, coat, seed):
    """Faces +Y here, which is -Z in the game. The legs and the neck are bent by its shader."""
    k = Kit(seed)
    blob(k, (0, 0, 0.62), (0.17, 0.42, 0.21), coat, None, 5, 9, 1.0, 0.35)
    blob(k, (0, -0.26, 0.66), (0.16, 0.20, 0.19), coat, None, 4, 8, 0.95, 0.3)
    k.tube([(0, 0.30, 0.68), (0, 0.46, 0.86), (0, 0.54, 0.98)], [0.13, 0.095, 0.075], coat, 7)
    blob(k, (0, 0.63, 0.99), (0.065, 0.15, 0.075), coat, Matrix.Rotation(-0.45, 3, "X"), 4, 7, 1.05)
    k.tube([(0, 0.70, 0.90), (0, 0.70, 0.78)], [0.03, 0.006], coat, 4, False, 0.8)
    for s in (-1, 1):
        k.tube([(s * 0.035, 0.55, 1.05), (s * 0.06, 0.48, 1.17), (s * 0.10, 0.38, 1.20)], [0.022, 0.016, 0.005], "horn", 5)
        k.card((s * 0.06, 0.53, 1.00), (0, 0.035, 0.0), (s * 0.13, -0.02, -0.03), coat, shade=0.8)
        k.card((s * 0.06, 0.53, 1.00), (0, -0.035, 0.0), (s * 0.13, -0.02, -0.03), coat, shade=0.8)
        for y in (0.27, -0.30):
            k.tube([(s * 0.10, y, 0.55), (s * 0.105, y + 0.01, 0.28), (s * 0.105, y, 0.0)], [0.06, 0.034, 0.03], coat, 5, False, 0.85)
    k.tube([(0, -0.44, 0.76), (0, -0.54, 0.80)], [0.035, 0.012], coat, 5)
    k.save(name)


def dog():
    """The guard dog. Faces +Y; the same shader as the goats moves its legs."""
    k = Kit(12)
    c = "dog"
    blob(k, (0, -0.08, 0.50), (0.115, 0.36, 0.145), c, None, 5, 9, 1.0, 0.35)
    blob(k, (0, 0.17, 0.51), (0.135, 0.20, 0.175), c, None, 4, 8, 0.95, 0.35)
    k.tube([(0, 0.27, 0.56), (0, 0.40, 0.69), (0, 0.45, 0.74)], [0.11, 0.085, 0.075], c, 7)
    blob(k, (0, 0.49, 0.76), (0.075, 0.11, 0.075), c, None, 4, 8, 1.0)
    k.tube([(0, 0.55, 0.745), (0, 0.70, 0.72)], [0.048, 0.028], "dog_dark", 6, True)
    for s in (-1, 1):
        k.card((s * 0.045, 0.44, 0.82), (0.030, 0, 0), (s * 0.012, -0.015, 0.10), "dog_dark", shade=1.0)
        k.card((s * 0.045, 0.44, 0.82), (-0.030, 0, 0), (s * 0.012, -0.015, 0.10), "dog_dark", shade=1.0)
        k.tube([(s * 0.085, 0.24, 0.46), (s * 0.085, 0.24, 0.22), (s * 0.085, 0.25, 0.0)], [0.055, 0.032, 0.030], c, 6, False, 0.85)
        k.tube([(s * 0.085, -0.34, 0.48), (s * 0.085, -0.42, 0.24), (s * 0.085, -0.37, 0.0)], [0.075, 0.034, 0.028], c, 6, False, 0.85)
    k.tube([(0, -0.42, 0.56), (0, -0.58, 0.50), (0, -0.70, 0.40)], [0.045, 0.036, 0.012], "dog_dark", 6)
    blob(k, (0, -0.12, 0.60), (0.085, 0.28, 0.06), "dog_dark", None, 3, 8, 1.0)
    k.save("dog")


def crow(name, open_wings):
    k = Kit(2)
    blob(k, (0, 0, 0.12), (0.055, 0.16, 0.06), "feather", None, 4, 7)
    blob(k, (0, 0.17, 0.165), (0.04, 0.05, 0.042), "feather", None, 3, 6)
    k.tube([(0, 0.20, 0.165), (0, 0.27, 0.15)], [0.016, 0.004], "horn", 4)
    def both(pts):
        k.face([k.bm.verts.new(p) for p in pts], "feather", shade=0.9)
        k.face([k.bm.verts.new(p) for p in pts[::-1]], "feather", shade=0.9)
    both([Vector((-0.03, -0.12, 0.12)), Vector((-0.07, -0.30, 0.10)), Vector((0.07, -0.30, 0.10)), Vector((0.03, -0.12, 0.12))])
    for s in (-1, 1):
        if open_wings:
            both([Vector((s * 0.04, 0.09, 0.15)), Vector((s * 0.22, 0.12, 0.15)), Vector((s * 0.22, -0.09, 0.15)), Vector((s * 0.04, -0.10, 0.15))][::s])
            both([Vector((s * 0.22, 0.12, 0.15)), Vector((s * 0.47, 0.02, 0.15)), Vector((s * 0.45, -0.06, 0.15)), Vector((s * 0.22, -0.09, 0.15))][::s])
        else:
            blob(k, (s * 0.05, -0.05, 0.125), (0.018, 0.15, 0.045), "feather", None, 3, 6, 0.8)
            k.tube([(s * 0.02, 0.0, 0.08), (s * 0.02, 0.01, 0.0)], 0.007, "horn", 3)
    k.save(name)


def flower():
    k = Kit(6)
    for i in range(3):
        a = math.pi * i / 3 + 0.4
        k.card((0, 0, -0.02), Vector((math.cos(a), math.sin(a), 0)) * 0.24, (0, 0, 0.42), "leaf_flower", cell=((i % 2) * 0.5, 0, (i % 2) * 0.5 + 0.5, 1))
    k.save("flower", soft_normals=(0, 0, -2))


ALL = {
    "cactus_a": lambda n: cactus(n, 24, 3), "cactus_b": lambda n: cactus(n, 13, 8), "haystack": lambda n: haystack(), "woodpile": lambda n: woodpile(), "washing": lambda n: washing(),
    "cart": lambda n: cart(), "grave": lambda n: grave(), "cairn": lambda n: cairn(), "pen": lambda n: pen(), "flower": lambda n: flower(),
    "dog": lambda n: dog(),
    "goat_a": lambda n: goat(n, "goat_dark", 1), "goat_b": lambda n: goat(n, "goat_pale", 2), "crow_fly": lambda n: crow(n, True), "crow_sit": lambda n: crow(n, False),
    "house_ruin_a": lambda n: house(n, 7.0, 5.5, 2.7, 0.55, 11, "burnt"),
    "house_ruin_b": lambda n: house(n, 5.5, 5.0, 2.6, 0.80, 23, "burnt"),
    "house_ruin_c": lambda n: house(n, 8.0, 5.0, 2.8, 0.35, 37, "burnt"),
    "house_a": lambda n: house(n, 6.0, 5.0, 2.7, 0.0, 41, "flat"),
    "wall_a": lambda n: low_wall(n, 4.0, 1.0, 0.0, 3), "wall_b": lambda n: low_wall(n, 4.0, 1.1, 0.35, 8),
    "well": lambda n: well(), "bags_a": lambda n: sandbags(n, 2.6, 5, 2), "tent_a": lambda n: tent(n, 3.6, 5.0, 2.5, 1.2, 1),
    "tent_b": lambda n: tent(n, 4.6, 6.4, 2.9, 1.6, 2), "tower": lambda n: tower(), "wire": lambda n: wire(), "flag": lambda n: flag(),
    "mast": lambda n: mast(), "truck": lambda n: truck(), "bridge": lambda n: bridge(), "cell": lambda n: cell(),
    "pine_a": lambda n: pine(n, 8.0, 1), "pine_b": lambda n: pine(n, 6.2, 2), "pine_c": lambda n: pine(n, 9.5, 5),
    "olive_a": lambda n: olive(n, 4.6, 3), "olive_b": lambda n: olive(n, 3.8, 9), "bush_a": lambda n: bush(n, 1.25, 4), "bush_b": lambda n: bush(n, 0.9, 6),
    "tuft_a": lambda n: tuft(n, "tuft_a", 0.55, 1), "tuft_b": lambda n: tuft(n, "tuft_b", 0.42, 2),
}

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n in sys.argv[1:] or ALL:
        ALL[n](n)
