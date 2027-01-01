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
from mathutils.bvhtree import BVHTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "art", "places")
os.makedirs(OUT, exist_ok=True)
MATS = {}


class Kit:
    """Collects boxes, tubes and cards into one mesh, each with a material name."""

    def __init__(self, seed=1):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.col = self.bm.loops.layers.float_color.new("Color")
        self.nrm = self.bm.loops.layers.float_vector.new("round")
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
            l[self.col] = (*(shade if isinstance(shade, tuple) else (shade, shade, shade)), 1)
        return f

    def stone(self, size, at, turn=0.0, skip=(), m="rock", tilt=0.0):
        """One rough stone, laid by hand: its faces bulge, and its light runs round the corners."""
        r = self.r
        M = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(tilt, 4, "X")
        x, y, z = (s / 2 for s in size)
        j = min(size) * 0.16
        c = []
        for a in (-1, 1):
            for b in (-1, 1):
                for d in (-1, 1):
                    c.append(self.bm.verts.new(M @ Vector((d * x * r.uniform(0.86, 1.02) + r.uniform(-j, j) * 0.5, b * y * r.uniform(0.88, 1.02), a * z * r.uniform(0.86, 1.02)))))
        mid = Vector(at)
        g = r.uniform(0.56, 0.95)
        warm = r.choice((0, 0, 0, 1, 1, -1)) * r.uniform(0.02, 0.07)
        shade = (g * (1 + warm), g, g * (1 - warm))
        o = Vector((r.random() * 3, r.random() * 3))
        for name, idx, (u, v) in (("front", (0, 1, 5, 4), (0, 2)), ("back", (3, 2, 6, 7), (0, 2)), ("left", (2, 0, 4, 6), (1, 2)), ("right", (1, 3, 7, 5), (1, 2)), ("top", (4, 5, 7, 6), (0, 1)), ("bottom", (2, 3, 1, 0), (0, 1))):
            if name in skip:
                continue
            vs = [c[i] for i in idx]
            out = (vs[1].co - vs[0].co).cross(vs[3].co - vs[0].co).normalized()
            face = sum((q.co for q in vs), Vector()) / 4
            hub = self.bm.verts.new(face + out * min(size) * r.uniform(0.05, 0.16) + Vector([r.uniform(-j, j) for _ in range(3)]))
            uvs = [tuple(Vector((q.co[u], q.co[v])) + o) for q in vs]
            hu = tuple(Vector((hub.co[u], hub.co[v])) + o)
            for i in range(4):
                a, b = vs[i], vs[(i + 1) % 4]
                f = self.face((a, b, hub), m, [uvs[i], uvs[(i + 1) % 4], hu], shade=shade)
                for l in f.loops:
                    away = (l.vert.co - mid).normalized()
                    l[self.nrm] = (out * 0.85 + away * (0.55 if l.vert is not hub else 0.1)).normalized()

    def drystone(self, length, height, thick, broken, seed, gap=0.0):
        """A wall of single stones without mortar, from -length/2 to length/2: both faces laid in courses, flat stones on top."""
        r = self.r
        L = length / 2
        def top(x):
            end = min((x + L) / 0.55, (L - x) / 0.40, 1.0)
            fall = noise.noise(Vector((x * 0.7, seed * 3.7, 1.3))) * 0.9 + noise.noise(Vector((x * 2.1, seed, 5))) * 0.35
            return height * (0.55 + 0.45 * max(end, 0.0)) * (1 - broken * max(0.2 + fall, 0.0))
        z = -0.12
        while z < height + 0.1:
            h = r.uniform(0.15, 0.23)
            for s in (-1, 1):
                x = -L + r.uniform(0, 0.08)
                while x < L - 0.08:
                    w = min(r.uniform(0.20, 0.52), L - x + 0.05)
                    cx = x + w / 2
                    if z + h * 0.6 < top(cx):
                        d = thick * r.uniform(0.44, 0.54)
                        lean = (z / height) * 0.03
                        self.stone((w * 0.97, d, h * 1.02), (cx, s * (thick / 2 - d / 2 - lean) + r.uniform(-0.015, 0.02) * s, z + h / 2), 0 if s < 0 else math.pi, skip=("back", "bottom") + (("top",) if z + h * 1.8 < top(cx) else ()))
                    x += w
            z += h
        x = -L + 0.02
        while x < L - 0.1:
            w = r.uniform(0.28, 0.50)
            if r.random() > broken * 0.5:
                self.stone((w, thick * r.uniform(0.85, 1.12), r.uniform(0.09, 0.16)), (x + w / 2, r.uniform(-0.03, 0.03), top(x + w / 2) + 0.03), r.uniform(-0.10, 0.10), ("bottom",), tilt=r.uniform(-0.08, 0.08))
            x += w

    def shell(self, a, b, height, thick, broken=0.0, seed=0, holes=(), inner="plaster", soot=0.0, base=-0.4):
        """A house wall from a to b, the house on its left: rubble outside, plaster inside, and real stones where it has broken off."""
        r = self.r
        a, b = Vector((*a, 0)), Vector((*b, 0))
        L = (b - a).length
        d = (b - a) / L
        n = Vector((-d.y, d.x, 0))
        turn = math.atan2(d.y, d.x)
        w = thick / 2
        step = 0.42
        cuts = sorted(set([0.0, L] + [round(i * step, 3) for i in range(1, int(L / step))] + [x for h in holes for x in h[:2]]))
        def top(x):
            if broken <= 0:
                return height
            k = noise.noise(Vector((x * 0.42, seed * 3.7, 1.3))) * 1.0 + noise.noise(Vector((x * 1.9, seed, 5))) * 0.30
            corner = max(0.0, 1 - min(x, L - x) / 1.3) * 0.35
            return max(0.55, height * min(1.0, 1 - broken * (0.42 + k - corner)))
        def quad(pts, m, uvs, shades):
            f = self.face([self.bm.verts.new(p) for p in pts], m, uvs)
            for l, s in zip(f.loops, shades):
                l[self.col] = (s, s, s, 1)
        for x0, x1 in zip(cuts, cuts[1:]):
            if x1 - x0 < 0.02:
                continue
            spans = [(base, None)]
            for h in holes:
                if x0 >= h[0] - 1e-3 and x1 <= h[1] + 1e-3:
                    spans = [(base, h[2]), (h[3], None)]
            for lo, hi in spans:
                t0, t1 = (top(x0), top(x1)) if hi is None else (hi, hi)
                if min(t0, t1) <= lo + 0.01:
                    continue
                P = lambda x, s, z: a + d * x + n * (s * w) + Vector((0, 0, z))
                # Two rows of quads, so shade can gather at the foot.
                zs0, zs1 = [lo, (lo + t0) / 2, t0], [lo, (lo + t1) / 2, t1]
                for i in range(2):
                    p = [P(x0, -1, zs0[i]), P(x1, -1, zs1[i]), P(x1, -1, zs1[i + 1]), P(x0, -1, zs0[i + 1])]
                    k = [1.0, 1.0, 1 - soot * 0.35 * i, 1 - soot * 0.35 * i]
                    quad(p, "stone", [(x0, zs0[i]), (x1, zs1[i]), (x1, zs1[i + 1]), (x0, zs0[i + 1])], k)
                    p = [P(x1, 1, zs1[i]), P(x0, 1, zs0[i]), P(x0, 1, zs0[i + 1]), P(x1, 1, zs1[i + 1])]
                    q = lambda x, z: 1 - soot * min(max(0.35 + 0.75 * noise.noise(Vector((x * 0.6, z * 0.9, seed + 9))) + 0.22 * z, 0), 0.9)
                    quad(p, inner, [(x1, zs1[i]), (x0, zs0[i]), (x0, zs0[i + 1]), (x1, zs1[i + 1])], [q(x1, zs1[i]), q(x0, zs0[i]), q(x0, zs0[i + 1]), q(x1, zs1[i + 1])])
                if hi is not None or broken <= 0:
                    quad([P(x0, -1, t0), P(x1, -1, t1), P(x1, 1, t1), P(x0, 1, t0)], "stone", [(x0, 0), (x1, 0), (x1, thick), (x0, thick)], [1] * 4)
                if lo > 0:
                    quad([P(x0, 1, lo), P(x1, 1, lo), P(x1, -1, lo), P(x0, -1, lo)], "stone", [(x0, 0), (x1, 0), (x1, thick), (x0, thick)], [0.7] * 4)
        # The jambs of doors and windows, in dressed stones.
        for h in holes:
            for x, s in ((h[0], -1), (h[1], 1)):
                z = max(h[2], 0.0)
                while z < min(h[3], top(x)) - 0.05:
                    t = r.uniform(0.20, 0.30)
                    c = a + d * (x + s * 0.02) + Vector((0, 0, z + t / 2))
                    self.stone((r.uniform(0.16, 0.26), thick * 1.06, t), c, turn)
                    z += t
        if broken > 0:
            x = 0.0
            while x < L:
                wd = r.uniform(0.26, 0.46)
                cx = min(x + wd / 2, L)
                open_here = any(h[0] - 0.05 < cx < h[1] + 0.05 and top(cx) < h[3] for h in holes)
                if not open_here:
                    t = top(cx)
                    for s in (-1, 1):
                        hh = r.uniform(0.16, 0.30)
                        c = a + d * cx + n * (s * w * 0.52) + Vector((0, 0, t + hh * r.uniform(-0.05, 0.28)))
                        self.stone((wd * r.uniform(0.85, 1.02), thick * r.uniform(0.46, 0.60), hh), c, turn + r.uniform(-0.12, 0.12), ("bottom",), tilt=r.uniform(-0.12, 0.12))
                x += wd
        # Stones that stand out of the face, and the big ones at the corner.
        for _ in range(int(L * 2.2)):
            x, z = r.uniform(0.3, L - 0.3), r.uniform(0.1, height)
            if z < top(x) - 0.15 and not any(h[0] - 0.3 < x < h[1] + 0.3 and h[2] - 0.2 < z < h[3] + 0.3 for h in holes):
                self.stone((r.uniform(0.22, 0.44), 0.14, r.uniform(0.14, 0.24)), a + d * x - n * (w - 0.02) + Vector((0, 0, z)), turn, ("back",))
        z, i = -0.1, 0
        while z < top(0.0) - 0.05:
            t = r.uniform(0.22, 0.32)
            long = (0.62, thick * 1.10) if i % 2 else (thick * 1.10, 0.62)
            self.stone((*long, t), a + d * ((long[0] - thick) / 2) + n * ((long[1] - thick) / 2) + Vector((0, 0, z + t / 2)), turn, ("bottom",))
            z += t
            i += 1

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
            self.stone((s, s * self.r.uniform(0.6, 1), s * self.r.uniform(0.45, 0.8)), (at[0] + math.cos(a) * r, at[1] + math.sin(a) * r, at[2] + s * 0.18), self.r.uniform(0, 3), ("bottom",), m, self.r.uniform(-0.4, 0.4))

    def card(self, at, x, y, m, normal_from=None, cell=(0, 0, 1, 1), shade=1.0):
        at, x, y = Vector(at), Vector(x), Vector(y)
        vs = [self.bm.verts.new(at - x), self.bm.verts.new(at + x), self.bm.verts.new(at + x + y), self.bm.verts.new(at - x + y)]
        u0, v0, u1, v1 = cell
        self.face(vs, m, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], smooth=True, shade=shade)

    def shade_corners(self, reach=1.1, rays=20):
        """How much sky each corner sees, laid into its colour: the dark that gathers where things meet."""
        bm = self.bm
        bm.verts.ensure_lookup_table()
        bm.normal_update()
        tree = BVHTree.FromBMesh(bm)
        r = random.Random(5)
        fan = []
        while len(fan) < rays:
            v = Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-1, 1)))
            if 0.05 < v.length < 1:
                fan.append(v.normalized())
        leaf = {i for i, n in enumerate(self.names) if n.startswith("leaf") or n in ("rope", "steel")}
        seen = {}
        for f in bm.faces:
            if f.material_index in leaf:
                continue
            c = f.calc_center_median()
            for l in f.loops:
                key = (l.vert.index, round(f.normal.x, 1), round(f.normal.y, 1), round(f.normal.z, 1))
                if key not in seen:
                    at = l.vert.co.lerp(c, 0.06) + f.normal * 0.02
                    open_ = 0.0
                    for v in fan:
                        d = v if v.dot(f.normal) > 0 else -v
                        hit = tree.ray_cast(at, d, reach)[3]
                        if d.z < -0.02 and at.z > -0.05:
                            ground = at.z / -d.z
                            if ground < reach:
                                hit = min(hit or 9, ground)
                        open_ += 1.0 if hit is None else (max(hit, 0.0) / reach) ** 0.8
                    seen[key] = 0.30 + 0.70 * min(open_ / rays * 1.12, 1.0)
                k = seen[key]
                q = l[self.col]
                l[self.col] = (q[0] * k, q[1] * k, q[2] * k, q[3])

    def save(self, name, soft_normals=None, corners=True):
        bm = self.bm
        if corners and not soft_normals:
            self.shade_corners()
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
        elif "round" in me.attributes:
            at = me.attributes["round"].data
            if any(d.vector.length_squared > 0.01 for d in at):
                me.normals_split_custom_set([tuple(d.vector) for d in at])
        if "round" in me.attributes:
            me.attributes.remove(me.attributes["round"])
        me.color_attributes.active_color = me.color_attributes["Color"]
        me.color_attributes.render_color_index = me.color_attributes.find("Color")
        o = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(o)
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", use_selection=True, export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=True)
        print("PLACE", name, sum(len(p.vertices) - 2 for p in me.polygons), "tris", [round(v, 1) for v in o.dimensions], self.names)


def house(name, w, d, h, broken, seed, roof="none"):
    k = Kit(seed)
    r = k.r
    t = 0.46
    x, y = w / 2, d / 2
    soot = 0.75 if roof == "burnt" else 0.0
    k.shell((-x, -y), (x, -y), h, t, broken, seed, [(w * 0.42, w * 0.42 + 1.15, -0.4, 2.05)], soot=soot)
    k.shell((x, -y), (x, y), h, t, broken * 1.1, seed + 1, [(d * 0.45, d * 0.45 + 0.7, 1.05, 1.75)], soot=soot)
    k.shell((x, y), (-x, y), h, t, broken * 0.9, seed + 2, soot=soot)
    k.shell((-x, y), (-x, -y), h, t, broken * 1.2, seed + 3, [(d * 0.35, d * 0.35 + 0.7, 1.05, 1.75)], soot=soot)
    door = -x + w * 0.42 + 0.575
    k.box((1.6, 0.5, 0.15), (door, -y, 2.12), "charred" if roof == "burnt" else "wood", shade=0.8)
    if roof == "flat":
        for i in range(int(w / 0.7)):
            k.tube([(-x + 0.4 + i * 0.7, -y - 0.38, h - 0.12), (-x + 0.4 + i * 0.7, y + 0.38, h - 0.12)], 0.075, "wood", 6, True, 0.7)
        # Beaten earth over branches, uneven, with a raised rim of stones all round.
        def f(u, v):
            px, py = (u - 0.5) * (w + 0.2), (v - 0.5) * (d + 0.2)
            return Vector((px, py, h + 0.16 + noise.noise(Vector((px * 0.7, py * 0.7, seed))) * 0.05))
        k.sheet(f, 9, 8, "clay", 3)
        for (ax, ay), (bx, by) in (((-x, -y), (x, -y)), ((x, -y), (x, y)), ((x, y), (-x, y)), ((-x, y), (-x, -y))):
            a, b = Vector((ax, ay)), Vector((bx, by))
            n, q = (b - a).length, 0.0
            while q < n:
                s = r.uniform(0.30, 0.55)
                p = a + (b - a) * ((q + s / 2) / n)
                k.stone((s, 0.40, r.uniform(0.18, 0.28)), (p.x, p.y, h + 0.18), math.atan2(by - ay, bx - ax) + r.uniform(-0.06, 0.06), ("bottom",))
                q += s
        # What they kept up there.
        k.tube([(x - 1.0, y - 1.0, h + 0.18), (x - 1.0, y - 1.0, h + 0.62)], [0.20, 0.13], "clay", 9, True, 1.1)
        k.sheet(lambda u, v: Vector((-x + 0.9 + u * 1.9, -y + 1.2 + v * 1.3, h + 0.25 + 0.03 * math.sin(u * 9) * v)), 6, 4, "cloth_red", 1)
        k.box((1.05, 0.07, 1.95), (door, -y + 0.05, 1.0), "wood", shade=0.8)
        k.box((0.6, 0.06, 0.62), (x, -y + d * 0.45 + 0.35, 1.4), "wood", (0, 0, math.pi / 2), shade=0.7)
    if roof == "burnt":
        for i in range(int(w / 0.8)):
            if r.random() < 0.3:
                continue
            xx = -x + 0.5 + i * 0.8
            fall = r.random() < 0.55
            a = Vector((xx, -y + 0.1, h * (0.55 if not fall else 0.05) + 0.3))
            b = Vector((xx + r.uniform(-0.5, 0.5), y - 0.1, h * 0.72))
            if r.random() < 0.4:
                b = a.lerp(b, r.uniform(0.5, 0.8))
            pts = [a.lerp(b, q) + Vector((r.uniform(-0.03, 0.03), 0, r.uniform(-0.04, 0.02) - 0.10 * math.sin(q * math.pi))) for q in (0, 0.25, 0.5, 0.75, 1)]
            k.tube(pts, [0.085, 0.075, 0.07, 0.065, 0.045], "charred", 6, True, 1.0)
        # What the roof brought down with it.
        for _ in range(26):
            a = r.uniform(0, math.pi)
            p = Vector((r.uniform(-x + 0.6, x - 0.6), r.uniform(-y + 0.6, y - 0.6), 0.05))
            n = Vector((math.cos(a), math.sin(a), r.uniform(-0.08, 0.16))) * r.uniform(0.25, 0.9)
            k.tube([p - n, p + n + Vector((0, 0, 0.08))], [r.uniform(0.03, 0.06), 0.02], "charred", 5, True, r.uniform(0.8, 1.6))
        k.rubble((0, 0.3, 0), min(x, y) * 0.8, 16, "charred", (0.12, 0.34))
        k.rubble((0, 0, 0), min(x, y) * 0.95, 14, "rock", (0.10, 0.28))
    if broken > 0:
        k.rubble((x * 0.7, -y - 0.6, 0), 1.2, 18, "rock")
        k.rubble((-x - 0.5, y * 0.4, 0), 1.1, 16, "rock")
        k.rubble((x + 0.5, y * 0.2, 0), 0.9, 10, "rock", (0.10, 0.26))
    k.save(name)


def low_wall(name, length, h, broken, seed):
    k = Kit(seed)
    k.drystone(length + 0.1, h, 0.52, broken, seed)
    k.rubble((length * 0.2, 0.55, 0), 0.7, 7, "rock", (0.1, 0.24))
    k.rubble((-length * 0.45, -0.3, 0), 0.6, 7, "rock", (0.1, 0.28))
    k.rubble((length * 0.5, 0.0, 0), 0.4, 5, "rock", (0.12, 0.28))
    k.save(name)


def well():
    k = Kit(3)
    n = 12
    for i in range(n):
        a = math.tau * i / n
        for j in range(3):
            k.stone((0.46, 0.32, 0.27), (math.cos(a + j * 0.26) * 0.85, math.sin(a + j * 0.26) * 0.85, 0.12 + j * 0.26), a + j * 0.26 + math.pi / 2)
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
                k.sheet(f, 9, 5, "sack", 1, True)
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
        k.stone((0.28, 0.26, 0.2), (math.cos(a) * 0.45, math.sin(a) * 0.45, 0.06), a, ("bottom",))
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
    """Ten and a half metres, from bank to bank: dry stone under both ends and a trestle standing in the bed."""
    k = Kit(5)
    r = k.r
    for s in (-1, 1):
        k.box((0.30, 10.6, 0.34), (s * 1.3, 0, -0.27), "wood", shade=0.7)
        for i in range(6):
            k.box((0.13, 0.13, 1.10), (s * 1.62, -5.0 + i * 2.0, 0.45), "wood", (0, r.uniform(-0.03, 0.03), 0), shade=0.8)
        for q in range(5):
            k.box((0.09, 2.08, 0.12), (s * 1.62, -4.0 + q * 2.0, 0.94 + r.uniform(-0.02, 0.02)), "wood", (r.uniform(-0.012, 0.012), 0, 0), 0.01, r.uniform(0.8, 1.0))
            k.box((0.06, 2.05, 0.09), (s * 1.63, -4.0 + q * 2.0, 0.50), "wood", (r.uniform(-0.03, 0.03), 0, 0), 0.01, r.uniform(0.7, 0.95))
    for i in range(39):
        if i in (11, 27):
            continue
        k.box((3.4 + r.uniform(-0.12, 0.10), 0.25, 0.08), (r.uniform(-0.05, 0.05), -5.24 + i * 0.276, -0.04 + r.uniform(-0.008, 0.008)), "wood", (r.uniform(-0.015, 0.015), 0, r.uniform(-0.02, 0.02)), 0.006, r.uniform(0.62, 1.05))
    for y in (-1.7, 1.7):
        for s in (-1, 1):
            k.tube([(s * 1.55, y, -2.7), (s * 1.18, y, -0.42)], 0.11, "bark", 7, False, 0.9)
        k.box((2.9, 0.18, 0.20), (0, y, -0.52), "wood", shade=0.7)
        k.tube([(-1.45, y, -2.0), (1.22, y, -0.7)], 0.05, "wood", 5, False, 0.8)
        k.tube([(1.45, y, -2.0), (-1.22, y, -0.7)], 0.05, "wood", 5, False, 0.8)
    for s in (-1, 1):
        z, row = -2.7, 0
        while z < -0.42:
            h = min(r.uniform(0.22, 0.32), -0.40 - z + 0.05)
            x = -2.3 + (0.2 if row % 2 else 0.0)
            while x < 2.25:
                w = r.uniform(0.34, 0.62)
                k.stone((w, 0.60, h * 1.03), (x + w / 2, s * (4.55 + (z + 2.7) * 0.10 + r.uniform(-0.03, 0.03)), z + h / 2), 0, ("bottom",))
                x += w
            z += h
            row += 1
        # The last stones, which the way runs over, and those that hold the posts.
        for x in (-2.0, 2.0):
            for q in range(3):
                k.stone((r.uniform(0.4, 0.6), r.uniform(0.4, 0.6), 0.42), (x + r.uniform(-0.1, 0.1), s * (4.9 + q * 0.5), 0.0), r.uniform(0, 3), ("bottom",))
    k.save("bridge")


def cell():
    k = Kit(12)
    w, d, h = 3.4, 3.0, 2.5
    x, y = w / 2, d / 2
    k.shell((-x, y), (-x, -y), h, 0.4, 0, 1)
    k.shell((x, -y), (x, y), h, 0.4, 0, 2)
    k.shell((x, y), (-x, y), h, 0.4, 0, 3, holes=[(1.3, 2.1, 1.5, 2.0)])
    k.shell((-x, -y), (x, -y), h, 0.4, 0, 4, holes=[(1.1, 2.3, -0.4, 2.1)])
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


def bush(name, h, seed, a_="leaf_bush_a", b_="leaf_bush_b"):
    k = Kit(seed)
    r = k.r
    n = 5
    for i in range(n):
        a = math.pi * i / n + r.uniform(-0.15, 0.15)
        x = Vector((math.cos(a), math.sin(a), 0)) * h * 0.62
        off = Vector((-math.sin(a), math.cos(a), 0)) * r.uniform(-0.18, 0.18) * h
        k.card(off, x, Vector((off.x * 0.6, off.y * 0.6, h)), a_, shade=r.uniform(0.8, 1.05))
    for i in range(3):
        a = r.uniform(0, 6.28)
        x = Vector((math.cos(a), math.sin(a), r.uniform(-0.2, 0.2))) * h * 0.55
        y = Vector((-math.sin(a), math.cos(a), r.uniform(-0.2, 0.3))) * h * 1.1
        k.card(Vector((0, 0, h * (0.35 + 0.18 * i))) - y / 2, x, y, b_, shade=0.75 + 0.12 * i)
    k.save(name, soft_normals=(0, 0, -h * 0.1))


def blades(k, count, spread, high, wide, bend, root, tip, m="blade", centre=(0, 0)):
    """Real blades of grass: three small triangles each, so the phone never has to draw see-through corners of a card."""
    r = k.r
    for i in range(count):
        a = r.uniform(0, math.tau)
        d = spread * math.sqrt(r.random())
        at = Vector((centre[0] + math.cos(a) * d, centre[1] + math.sin(a) * d, -0.03))
        lean = Vector((math.cos(a) * d / max(spread, 0.01) + r.gauss(0, 0.45), math.sin(a) * d / max(spread, 0.01) + r.gauss(0, 0.45), 0)) * bend
        h = high * r.uniform(0.55, 1.1) * (1 - 0.25 * d / max(spread, 0.01))
        t = r.uniform(0, math.pi)
        side = Vector((math.cos(t), math.sin(t), 0)) * wide * r.uniform(0.7, 1.15) / 2
        mid, end = at + lean * h * 0.38 + Vector((0, 0, h * 0.58)), at + lean * h + Vector((0, 0, h * (1 - 0.35 * min(lean.length, 1))))
        g = r.uniform(0.75, 1.2)
        c = [tuple(x * g for x in root), tuple((x * 0.45 + y * 0.55) * g for x, y in zip(root, tip)), tuple(x * g for x in tip)]
        v = [k.bm.verts.new(p) for p in (at - side, at + side, mid + side * 0.8, mid - side * 0.8, end)]
        for idx, cs in (((0, 1, 2), (0, 0, 1)), ((0, 2, 3), (0, 1, 1)), ((3, 2, 4), (1, 1, 2))):
            f = k.face([v[q] for q in idx], m, [(0, 0)] * 3, smooth=True)
            for l, q in zip(f.loops, cs):
                l[k.col] = (*c[q], 1)


def tuft(name, h, seed, count, spread, wide, bend, root, tip):
    k = Kit(seed)
    blades(k, count, spread, h, wide, bend, root, tip)
    k.save(name, corners=False)


def oak(name, h, seed):
    """Broad and old: the shade a whole patrol can sleep in."""
    k = Kit(seed)
    r = k.r
    fork = Vector((0.12, -0.08, h * 0.30))
    k.tube([(0, 0, -0.3), (0.10, 0.02, h * 0.14), fork], [0.42, 0.29, 0.24], "bark", 9)
    tips = []
    for i in range(6):
        a = math.tau * i / 6 + r.uniform(-0.3, 0.3)
        far = h * r.uniform(0.30, 0.40)
        tip = fork + Vector((math.cos(a) * far, math.sin(a) * far, h * r.uniform(0.20, 0.36)))
        mid = (fork + tip) / 2 + Vector((0, 0, h * 0.06))
        k.tube([fork, mid, tip], [0.17, 0.11, 0.04], "bark", 6)
        tips.append(tip)
    tips += [fork + Vector((0, 0, h * 0.48)), fork + Vector((h * 0.16, h * 0.10, h * 0.42)), fork + Vector((-h * 0.15, -h * 0.12, h * 0.44))]
    for t in tips:
        for j in range(6):
            u = Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0.3, 0.7))).normalized()
            s = h * r.uniform(0.17, 0.23)
            x = u.orthogonal().normalized()
            x.rotate(Matrix.Rotation(r.uniform(0, 6.28), 3, u))
            k.card(t + u * s * 0.35 - u.cross(x) * s, x * s, u.cross(x) * s * 2, "leaf_oak", shade=0.62 + 0.42 * (0.5 + 0.5 * u.z))
    k.save(name, soft_normals=(0, 0, h * 0.40))


def column(name, h, seed, wide, leaf, trunk, low, count):
    """A tree that goes straight up: a cypress is a flame of dark green, a poplar looser and lighter."""
    k = Kit(seed)
    r = k.r
    k.tube([(0, 0, -0.3), (0.03, 0, h * 0.4), (0, 0.02, h * 0.92)], [trunk, trunk * 0.7, 0.02], "bark", 7)
    for i in range(count):
        t = i / (count - 1)
        z = h * (low + (0.93 - low) * t)
        a = i * 2.4 + r.uniform(-0.3, 0.3)
        w = wide * math.sin(math.pi * min(0.10 + 0.86 * (1 - t) ** 0.72, 1) * 0.62 + 0.10)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-math.sin(a), math.cos(a), 0))
        high = h * r.uniform(0.17, 0.23)
        at = Vector((0, 0, z - high * 0.45)) + d * w * r.uniform(0.18, 0.42)
        k.card(at, side * w, Vector((d.x * w * 0.12, d.y * w * 0.12, high)), leaf, shade=(0.60 + 0.42 * t) * r.uniform(0.85, 1.08))
        if i % 2:
            # Seen from above it must be round, not a cross of cards.
            tilt = Vector((d.x * 0.8, d.y * 0.8, 0.75)).normalized()
            k.card(Vector((0, 0, z)) - tilt * w * 0.5, side * w * 0.9, tilt * w * 1.7, leaf, shade=(0.66 + 0.40 * t))
    k.save(name, soft_normals=(0, 0, h * 0.30))


def fern(name, seed):
    """Fronds that hang outwards; no picture, only corners, like the grass."""
    k = Kit(seed)
    r = k.r
    for i in range(9):
        a = math.tau * i / 9 + r.uniform(-0.25, 0.25)
        long = r.uniform(0.34, 0.50)
        d, s = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        g = r.uniform(0.75, 1.15)
        rib = [d * long * t + Vector((0, 0, 0.30 * math.sin(math.pi * min(t * 0.80 + 0.06, 1)))) for t in (0.05, 0.28, 0.52, 0.76, 1.0)]
        wide = [0.015, 0.075, 0.090, 0.055, 0.0]
        for j in range(4):
            c0, c1 = 0.35 + 0.16 * j, 0.35 + 0.16 * (j + 1)
            for q in (-1, 1):
                p = [rib[j], rib[j + 1], rib[j + 1] + s * q * wide[j + 1] + Vector((0, 0, -0.02)) + d * 0.02, rib[j] + s * q * wide[j] + Vector((0, 0, -0.02)) + d * 0.02]
                f = k.face([k.bm.verts.new(x) for x in (p if q > 0 else p[::-1])], "blade", [(0, 0)] * 4, smooth=True)
                for l in f.loops:
                    c = c0 if (l.vert.co - rib[j]).length < (l.vert.co - rib[j + 1]).length else c1
                    l[k.col] = (0.17 * g * c, 0.27 * g * c, 0.075 * g * c, 1)
    k.save(name, corners=False)


def reed(name, seed):
    k = Kit(seed)
    r = k.r
    blades(k, 15, 0.30, 1.75, 0.045, 0.30, (0.09, 0.095, 0.035), (0.33, 0.33, 0.14))
    for i in range(5):
        a, d = r.uniform(0, math.tau), r.uniform(0.02, 0.26)
        foot = Vector((math.cos(a) * d, math.sin(a) * d, 0))
        top = foot + Vector((r.gauss(0, 0.10), r.gauss(0, 0.10), r.uniform(1.55, 2.0)))
        for turn in (0, 1.57):
            s = Vector((math.cos(turn), math.sin(turn), 0))
            k.face([k.bm.verts.new(p) for p in (foot - s * 0.008, foot + s * 0.008, top + s * 0.006, top - s * 0.006)], "blade", [(0, 0)] * 4, shade=(0.24, 0.22, 0.09))
            k.face([k.bm.verts.new(p) for p in (top - s * 0.020, top + s * 0.020, top + s * 0.030 + Vector((0, 0, 0.15)), top + Vector((0.03, 0, 0.32)))], "blade", [(0, 0)] * 4, shade=(0.40, 0.29, 0.16))
    k.save(name, corners=False)


def lavender():
    k = Kit(12)
    r = k.r
    blades(k, 13, 0.15, 0.22, 0.020, 0.55, (0.09, 0.10, 0.055), (0.27, 0.29, 0.16))
    for i in range(15):
        a, d = r.uniform(0, math.tau), r.uniform(0.02, 0.19)
        foot = Vector((math.cos(a) * d * 0.5, math.sin(a) * d * 0.5, 0.08))
        top = Vector((math.cos(a) * d * 1.3, math.sin(a) * d * 1.3, r.uniform(0.28, 0.40)))
        s = Vector((-math.sin(a), math.cos(a), 0))
        g = r.uniform(0.75, 1.2)
        k.face([k.bm.verts.new(p) for p in (foot - s * 0.004, foot + s * 0.004, top + s * 0.004, top - s * 0.004)], "blade", [(0, 0)] * 4, shade=(0.17, 0.19, 0.09))
        tip = top + (top - foot).normalized() * 0.10
        for w in (s, s.cross(Vector((0, 0, 1)))):
            k.face([k.bm.verts.new(p) for p in (top - (top - foot) * 0.18, top + w * 0.017, tip, top - w * 0.017)], "blade", [(0, 0)] * 4, shade=(0.30 * g, 0.17 * g, 0.42 * g))
    k.save("lavender", corners=False)


def flower():
    """Poppies and a few small yellow ones among their leaves."""
    k = Kit(6)
    r = k.r
    blades(k, 9, 0.12, 0.20, 0.028, 0.6, (0.07, 0.10, 0.035), (0.24, 0.30, 0.10))
    for i in range(6):
        red = i < 3
        a, d = r.uniform(0, math.tau), r.uniform(0.03, 0.20)
        foot = Vector((math.cos(a) * d * 0.4, math.sin(a) * d * 0.4, 0))
        top = Vector((math.cos(a) * d, math.sin(a) * d, r.uniform(0.28, 0.42) * (1 if red else 0.7)))
        side = Vector((-math.sin(a), math.cos(a), 0)) * 0.006
        k.face([k.bm.verts.new(p) for p in (foot - side, foot + side, top + side, top - side)], "blade", [(0, 0)] * 4, shade=(0.16, 0.20, 0.07))
        n = 4 if red else 6
        size = r.uniform(0.050, 0.068) if red else r.uniform(0.026, 0.034)
        face = Vector((r.uniform(-0.4, 0.4), r.uniform(-0.5, 0.1), 1)).normalized()
        u = face.orthogonal().normalized()
        w = face.cross(u)
        turn = r.uniform(0, 3)
        for q in range(n):
            e = turn + math.tau * q / n
            b = math.tau / n * 0.62
            p = [top, top + (u * math.cos(e - b) + w * math.sin(e - b)) * size * 0.8 + face * size * 0.35, top + (u * math.cos(e) + w * math.sin(e)) * size * 1.15 + face * size * 0.45, top + (u * math.cos(e + b) + w * math.sin(e + b)) * size * 0.8 + face * size * 0.35]
            g = r.uniform(0.8, 1.15)
            c = (0.72 * g, 0.075 * g, 0.03 * g) if red else (0.85 * g, 0.60 * g, 0.07 * g)
            f = k.face([k.bm.verts.new(x) for x in p], "blade", [(0, 0)] * 4, shade=c)
            f.loops[0][k.col] = (0.06, 0.03, 0.02, 1) if red else (0.45, 0.25, 0.03, 1)
    k.save("flower", corners=False)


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
        k.stone((0.24, 0.19, 0.18), (math.cos(a) * 0.52, math.sin(a) * 1.10, 0.05), a, ("bottom",))
    k.box((0.44, 0.10, 0.72), (0, 1.02, 0.28), "stone", (0.08, 0.04, 0), 0.03, 1.05, 0.8)
    k.box((0.30, 0.09, 0.42), (0, -1.06, 0.16), "stone", (-0.06, 0, 0), 0.03, 0.95, 0.8)
    k.save("grave")


def mound():
    """Where something was buried: turned earth, a ring of stones, and two sticks tied into a cross lying on it."""
    k = Kit(29)
    blob(k, (0, 0, -0.12), (0.62, 0.50, 0.34), "earth", None, 6, 14, 0.30)
    k.rubble((0, 0, 0.02), 0.72, 13, "rock", (0.07, 0.15))
    k.tube([(-0.36, -0.10, 0.20), (0.34, 0.14, 0.21)], 0.022, "wood", 5); k.tube([(-0.20, 0.26, 0.20), (0.18, -0.24, 0.24)], 0.020, "wood", 5)
    k.save("mound")


def cairn():
    k = Kit(41)
    z = 0.0
    for i in range(9):
        s = 0.62 - i * 0.055
        k.stone((s, s * 0.85, 0.18), (k.r.uniform(-0.05, 0.05), k.r.uniform(-0.05, 0.05), z + 0.07), k.r.uniform(0, 3))
        z += 0.155
    k.rubble((0, 0, 0), 0.8, 9, "rock", (0.1, 0.24))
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


def hare():
    """Built as large as the dog, so that the same shader moves it, and shown at two fifths of that (beast.gd). Faces +Y."""
    k = Kit(41)
    c = "hare"
    blob(k, (0, -0.16, 0.52), (0.19, 0.34, 0.23), c, Matrix.Rotation(0.22, 3, "X"), 5, 10, 1.0, 0.35)
    blob(k, (0, 0.16, 0.55), (0.14, 0.24, 0.17), c, None, 4, 9, 1.0, 0.35)
    k.tube([(0, 0.28, 0.60), (0, 0.38, 0.74)], [0.12, 0.10], c, 8)
    blob(k, (0, 0.46, 0.80), (0.10, 0.17, 0.11), c, Matrix.Rotation(-0.25, 3, "X"), 4, 9, 1.05)
    blob(k, (0, 0.61, 0.76), (0.05, 0.05, 0.05), "hare_pale", None, 3, 6, 0.9)
    for s in (-1, 1):
        for w in (-1, 1):
            k.card((s * 0.055, 0.38, 0.88), (w * 0.045, 0.01, 0), (s * 0.05, -0.17, 0.36), c, shade=0.95)
        blob(k, (s * 0.09, 0.50, 0.83), (0.018, 0.022, 0.022), "boar_dark", None, 3, 6, 0.2)
        k.tube([(s * 0.10, 0.22, 0.48), (s * 0.10, 0.24, 0.20), (s * 0.10, 0.28, 0.0)], [0.06, 0.036, 0.034], c, 6, False, 0.85)
        # The long feet it jumps with.
        blob(k, (s * 0.15, -0.26, 0.40), (0.085, 0.19, 0.20), c, None, 4, 8, 0.95, 0.3)
        k.tube([(s * 0.16, -0.38, 0.22), (s * 0.16, -0.34, 0.05), (s * 0.16, -0.08, 0.02)], [0.05, 0.045, 0.036], c, 6, False, 0.85)
    blob(k, (0, -0.50, 0.55), (0.06, 0.07, 0.07), "hare_pale", None, 3, 7, 1.1)
    k.save("hare")


def boar():
    """High in the shoulder, narrow behind, the head low. Faces +Y; the shader of the goats moves its legs."""
    k = Kit(43)
    c, d = "boar", "boar_dark"
    blob(k, (0, 0.12, 0.60), (0.21, 0.36, 0.27), c, None, 5, 10, 1.0, 0.4)
    blob(k, (0, -0.26, 0.56), (0.18, 0.32, 0.22), c, None, 5, 10, 0.95, 0.4)
    k.tube([(0, 0.34, 0.62), (0, 0.52, 0.56), (0, 0.66, 0.50)], [0.19, 0.155, 0.12], c, 9)
    k.tube([(0, 0.62, 0.51), (0, 0.80, 0.44), (0, 0.90, 0.41)], [0.115, 0.068, 0.058], c, 8, True)
    blob(k, (0, 0.905, 0.41), (0.058, 0.018, 0.052), "hare_pale", None, 3, 8, 0.6)
    # The bristles along its back.
    for i in range(15):
        y = 0.46 - i * 0.062
        z = 0.72 + 0.155 * math.sin(max(0.0, min(1.0, (0.62 - y) / 0.95)) * math.pi) ** 0.7
        for w in (-1, 1):
            k.card((0, y, z - 0.03), (0, w * 0.05, 0), (k.r.uniform(-0.03, 0.03), -0.05, k.r.uniform(0.09, 0.13)), d, shade=0.9)
    for s in (-1, 1):
        for w in (-1, 1):
            k.card((s * 0.10, 0.55, 0.66), (w * 0.045, 0.01, 0), (s * 0.06, -0.02, 0.13), d, shade=1.0)
        k.tube([(s * 0.055, 0.80, 0.41), (s * 0.095, 0.83, 0.43), (s * 0.090, 0.84, 0.51)], [0.014, 0.012, 0.003], "horn", 5)
        blob(k, (s * 0.085, 0.66, 0.565), (0.016, 0.018, 0.016), d, None, 3, 5, 0.2)
        for y in (0.24, -0.38):
            k.tube([(s * 0.12, y, 0.48), (s * 0.115, y + 0.01, 0.22), (s * 0.115, y, 0.0)], [0.085, 0.042, 0.036], d, 6, False, 0.9)
    k.tube([(0, -0.56, 0.62), (0, -0.62, 0.44)], [0.018, 0.012], d, 4)
    k.save("boar")


def partridge(name, open_wings):
    """A round bird of the fields; its wings are beaten by the shader of the crows."""
    k = Kit(44)
    blob(k, (0, 0, 0.13), (0.075, 0.13, 0.085), "partridge", None, 5, 9, 1.0, 0.25)
    blob(k, (0, 0.07, 0.115), (0.058, 0.07, 0.065), "partridge_pale", None, 4, 8, 1.0)
    k.tube([(0, 0.09, 0.17), (0, 0.115, 0.23)], [0.038, 0.030], "partridge", 7)
    blob(k, (0, 0.125, 0.245), (0.032, 0.040, 0.032), "partridge", None, 3, 7)
    k.tube([(0, 0.155, 0.243), (0, 0.185, 0.232)], [0.012, 0.003], "partridge_red", 4)
    def both(pts, m="partridge", shade=0.95):
        k.face([k.bm.verts.new(p) for p in pts], m, shade=shade)
        k.face([k.bm.verts.new(p) for p in pts[::-1]], m, shade=shade)
    both([Vector((-0.04, -0.10, 0.14)), Vector((-0.05, -0.19, 0.12)), Vector((0.05, -0.19, 0.12)), Vector((0.04, -0.10, 0.14))], "partridge_red", 0.7)
    for s in (-1, 1):
        if open_wings:
            both([Vector((s * 0.05, 0.08, 0.17)), Vector((s * 0.18, 0.09, 0.17)), Vector((s * 0.18, -0.07, 0.17)), Vector((s * 0.05, -0.09, 0.17))][::s])
            both([Vector((s * 0.18, 0.09, 0.17)), Vector((s * 0.29, 0.02, 0.17)), Vector((s * 0.28, -0.05, 0.17)), Vector((s * 0.18, -0.07, 0.17))][::s], "partridge_pale", 0.8)
        else:
            blob(k, (s * 0.062, -0.02, 0.145), (0.022, 0.115, 0.055), "partridge", None, 3, 7, 0.75)
            k.tube([(s * 0.025, 0.0, 0.06), (s * 0.025, 0.015, 0.0)], 0.008, "partridge_red", 4)
    k.save(name)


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


def rope_half():
    """Half of a rope bridge, seven and a half metres from its posts (at the origin) out over the gorge along +y.
    Two of these meet in the middle; when the ropes are cut each half swings down round its own posts."""
    k = Kit(31)
    r = k.r
    L = 7.5
    def deck(y):
        return -0.55 * (1 - (1 - y / L) ** 2)
    n = 27
    for i in range(n):
        y = 0.16 + i * (L - 0.2) / (n - 1)
        if i in (9, 17, 22):
            continue
        k.box((1.55 + r.uniform(-0.10, 0.10), 0.225, 0.045), (r.uniform(-0.05, 0.05), y, deck(y) + r.uniform(-0.01, 0.01)), "wood", (r.uniform(-0.05, 0.02), r.uniform(-0.02, 0.02), r.uniform(-0.05, 0.05)), 0.008, r.uniform(0.50, 0.95))
    for s in (-1, 1):
        k.tube([(s * 0.66, y0 * L / 8, deck(y0 * L / 8) - 0.05) for y0 in range(9)], 0.034, "rope", 6, False, 0.9)
        rail = [(s * (0.84 + 0.05 * math.sin(y0 / 8 * math.pi)), y0 * L / 8, deck(y0 * L / 8) + 0.98 - 0.14 * math.sin(y0 / 8 * math.pi * 0.5)) for y0 in range(9)]
        k.tube(rail, 0.036, "rope", 6, False, 1.0)
        for q in range(12):
            y = 0.35 + q * (L - 0.6) / 11
            k.tube([(s * 0.70, y, deck(y)), (s * 0.85, y + r.uniform(-0.06, 0.06), deck(y) + 0.86)], 0.013, "rope", 4, False, 0.85)
        # The posts, deep in the rock, with the rope wound round them.
        k.tube([(s * 0.86, -0.12, -0.9), (s * 0.90, -0.20, 1.42)], [0.15, 0.115], "bark", 8, True, 0.95)
        for w in range(4):
            z = 0.86 + w * 0.055
            k.tube([(s * 0.89 + 0.15 * math.cos(a * math.tau / 8), -0.17 + 0.15 * math.sin(a * math.tau / 8), z) for a in range(9)], 0.028, "rope", 5, False, 0.95)
        k.tube([(s * 0.90, -0.22, 1.0), (s * 1.25, -1.9, -0.05)], 0.032, "rope", 5, False, 0.9)
        k.tube([(s * 1.25, -1.86, -0.4), (s * 1.27, -1.96, 0.24)], 0.06, "wood", 6, True, 0.8)
    k.save("rope_half")


def beam_lamp():
    """The big lamp of the pass on its fork. It looks along -y; the origin is where it turns."""
    k = Kit(32)
    turn = 14
    def ring(y, rad):
        return [k.bm.verts.new((rad * math.cos(a * math.tau / turn), y, rad * math.sin(a * math.tau / turn))) for a in range(turn)]
    rows = [ring(0.34, 0.06), ring(0.30, 0.17), ring(0.12, 0.27), ring(-0.16, 0.30), ring(-0.17, 0.33), ring(-0.23, 0.33)]
    for a, b in zip(rows, rows[1:]):
        for i in range(turn):
            j = (i + 1) % turn
            k.face([a[i], a[j], b[j], b[i]], "army_paint", [(i / turn, 0), ((i + 1) / turn, 0), ((i + 1) / turn, 1), (i / turn, 1)], True, 0.9)
    k.face(ring(-0.20, 0.31), "lamp_glass", shade=1.0)
    for s in (-1, 1):
        k.box((0.035, 0.07, 0.52), (s * 0.37, 0.02, -0.20), "steel", shade=0.8)
    k.box((0.78, 0.08, 0.05), (0, 0.02, -0.46), "steel", shade=0.8)
    k.tube([(0, 0.02, -0.98), (0, 0.02, -0.44)], 0.05, "steel", 8, True, 0.8)
    k.save("beam_lamp")


def torch():
    """A right-angled army hand lamp, hung on the chest. It looks along -y."""
    k = Kit(33)
    k.tube([(0, 0.0, -0.085), (0, 0.0, 0.055)], [0.021, 0.022], "army_paint", 8, True)
    k.tube([(0, 0.022, 0.040), (0, -0.045, 0.040)], [0.024, 0.029], "army_paint", 9, True)
    k.box((0.040, 0.004, 0.040), (0, -0.047, 0.040), "lamp_glass", shade=1.0)
    k.save("torch")


ALL = {
    "rope_half": lambda n: rope_half(), "beam_lamp": lambda n: beam_lamp(), "torch": lambda n: torch(),
    "cactus_a": lambda n: cactus(n, 24, 3), "cactus_b": lambda n: cactus(n, 13, 8), "haystack": lambda n: haystack(), "woodpile": lambda n: woodpile(), "washing": lambda n: washing(),
    "cart": lambda n: cart(), "grave": lambda n: grave(), "mound": lambda n: mound(), "cairn": lambda n: cairn(), "pen": lambda n: pen(), "flower": lambda n: flower(),
    "dog": lambda n: dog(),
    "goat_a": lambda n: goat(n, "goat_dark", 1), "goat_b": lambda n: goat(n, "goat_pale", 2), "crow_fly": lambda n: crow(n, True), "crow_sit": lambda n: crow(n, False), "hare": lambda n: hare(), "boar": lambda n: boar(), "partridge_sit": lambda n: partridge(n, False), "partridge_fly": lambda n: partridge(n, True),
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
    "oak_a": lambda n: oak(n, 6.6, 14), "cypress": lambda n: column(n, 8.6, 21, 0.92, "leaf_cypress", 0.15, 0.10, 30), "poplar": lambda n: column(n, 10.5, 22, 1.35, "leaf_poplar", 0.19, 0.20, 30),
    "bush_c": lambda n: bush(n, 1.15, 17, "leaf_oak", "leaf_oak"), "bush_d": lambda n: bush(n, 0.95, 19, "leaf_thorn", "leaf_thorn"),
    "fern": lambda n: fern(n, 31), "reed": lambda n: reed(n, 32), "lavender": lambda n: lavender(),
    "tuft_d": lambda n: tuft(n, 0.34, 41, 26, 0.30, 0.028, 0.70, (0.045, 0.085, 0.022), (0.21, 0.33, 0.085)),
    "tuft_e": lambda n: tuft(n, 0.27, 42, 20, 0.20, 0.022, 0.80, (0.16, 0.115, 0.055), (0.55, 0.42, 0.20)),
    "dune": lambda n: tuft(n, 0.62, 43, 22, 0.16, 0.020, 0.62, (0.13, 0.125, 0.065), (0.46, 0.45, 0.25)),
    "tuft_a": lambda n: tuft(n, 0.52, 1, 26, 0.24, 0.026, 0.42, (0.14, 0.108, 0.048), (0.44, 0.355, 0.175)),
    "tuft_b": lambda n: tuft(n, 0.24, 2, 24, 0.30, 0.026, 0.75, (0.065, 0.082, 0.028), (0.29, 0.31, 0.105)),
    "tuft_c": lambda n: tuft(n, 0.36, 7, 20, 0.12, 0.024, 0.85, (0.10, 0.10, 0.040), (0.44, 0.40, 0.17)),
}

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n in sys.argv[1:] or ALL:
        ALL[n](n)
