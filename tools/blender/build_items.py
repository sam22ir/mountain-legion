"""Everything that is carried in the open land, at its real size: the model that lies there and its picture in the pack.

    python3 tools/blender/build_items.py [name ...]      needs bpy, numpy and Pillow; scans come from Poly Haven (CC0) through fetch_props.get

A thing is put together from simple shapes with worked-out surfaces (weave, rust, crust). Those are then painted onto one small
picture (art/props/it_<name>.glb), so that the phone draws one mesh with one texture. The picture ui/items/<name>.png is rendered
from the same model before that, under the light of a table lamp.
"""
import math
import os
import sys
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector, noise
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "art", "props")
PICS = os.path.join(ROOT, "ui", "items")
TMP = "/tmp/items"
os.makedirs(TMP, exist_ok=True)


# ---------------------------------------------------------------- surfaces

def lin(c):
    return (*[max(x, 0.0) ** 2.2 for x in c], 1)


def surface(name, a, b, rough=0.8, metal=0.0, size=30.0, detail=6.0, bump=0.3, worn=None, weave=0.0, grain=None, spots=None, stripes=None, picture=None):
    """a, b: the two colours it moves between. worn: colour of its edges. weave: threads to a metre. grain: long streaks along this axis.
    spots: (colour, size, how much). stripes: (colour, width, axis). picture: a file laid on by UV."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    n, l = t.nodes, t.links
    p = n["Principled BSDF"]
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    co = n.new("ShaderNodeTexCoord")
    place = n.new("ShaderNodeMapping")
    l.new(co.outputs["Object"], place.inputs["Vector"])
    if grain is not None:
        s = [1.0, 1.0, 1.0]; s[grain] = 0.06
        place.inputs["Scale"].default_value = s
    nz = n.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = size
    nz.inputs["Detail"].default_value = detail
    nz.inputs["Roughness"].default_value = 0.62
    l.new(place.outputs["Vector"], nz.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = 0.32, 0.68
    ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[1].color = lin(a), lin(b)
    l.new(nz.outputs["Fac"], ramp.inputs["Fac"])
    col = ramp.outputs["Color"]
    high = nz.outputs["Fac"]

    def mix(fac, c, strength=1.0):
        nonlocal col
        x = n.new("ShaderNodeMix"); x.data_type = "RGBA"
        if strength != 1.0:
            q = n.new("ShaderNodeMath"); q.operation = "MULTIPLY"; q.inputs[1].default_value = strength
            l.new(fac, q.inputs[0]); fac = q.outputs[0]
        l.new(fac, x.inputs["Factor"]); l.new(col, x.inputs[6])
        if isinstance(c, tuple):
            x.inputs[7].default_value = lin(c)
        else:
            l.new(c, x.inputs[7])
        col = x.outputs[2]

    if picture:
        im = n.new("ShaderNodeTexImage"); im.image = bpy.data.images.load(picture)
        l.new(co.outputs["UV"], im.inputs["Vector"])
        x = n.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = "MULTIPLY"; x.inputs["Factor"].default_value = 0.55
        l.new(im.outputs["Color"], x.inputs[6]); l.new(ramp.outputs["Color"], x.inputs[7])
        col = x.outputs[2]
    if stripes:
        w = n.new("ShaderNodeTexWave"); w.wave_type = "BANDS"; w.bands_direction = "XYZ"[stripes[2]]
        w.inputs["Scale"].default_value = stripes[1]; w.inputs["Distortion"].default_value = 0.6
        l.new(co.outputs["Object"], w.inputs["Vector"])
        s = n.new("ShaderNodeValToRGB"); s.color_ramp.elements[0].position, s.color_ramp.elements[1].position = 0.62, 0.70
        l.new(w.outputs["Fac"], s.inputs["Fac"]); mix(s.outputs["Color"], stripes[0], 0.85)
    if spots:
        q = n.new("ShaderNodeTexNoise"); q.inputs["Scale"].default_value = spots[1]; q.inputs["Detail"].default_value = 8
        l.new(co.outputs["Object"], q.inputs["Vector"])
        s = n.new("ShaderNodeValToRGB"); s.color_ramp.elements[0].position, s.color_ramp.elements[1].position = 1.0 - spots[2], min(1.06 - spots[2], 1.0)
        l.new(q.outputs["Fac"], s.inputs["Fac"]); mix(s.outputs["Color"], spots[0])
    if worn:
        g = n.new("ShaderNodeNewGeometry")
        s = n.new("ShaderNodeValToRGB"); s.color_ramp.elements[0].position, s.color_ramp.elements[1].position = 0.51, 0.60
        l.new(g.outputs["Pointiness"], s.inputs["Fac"]); mix(s.outputs["Color"], worn, 0.8)
    if weave:
        hs = []
        for ax in ("X", "Y", "Z"):
            w = n.new("ShaderNodeTexWave"); w.bands_direction = ax; w.inputs["Scale"].default_value = weave; w.inputs["Distortion"].default_value = 1.2
            w.inputs["Detail"].default_value = 1.0
            l.new(co.outputs["Object"], w.inputs["Vector"]); hs.append(w.outputs["Fac"])
        q = n.new("ShaderNodeMath"); q.operation = "ADD"; l.new(hs[0], q.inputs[0]); l.new(hs[1], q.inputs[1])
        q2 = n.new("ShaderNodeMath"); q2.operation = "ADD"; l.new(q.outputs[0], q2.inputs[0]); l.new(hs[2], q2.inputs[1])
        high = q2.outputs[0]
        x = n.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = "MULTIPLY"; x.inputs["Factor"].default_value = 0.35
        d = n.new("ShaderNodeMath"); d.operation = "MULTIPLY_ADD"; d.inputs[1].default_value = 0.28; d.inputs[2].default_value = 0.45; l.new(high, d.inputs[0])
        l.new(col, x.inputs[6]); l.new(d.outputs[0], x.inputs[7]); col = x.outputs[2]
    l.new(col, p.inputs["Base Color"])
    if bump:
        b = n.new("ShaderNodeBump"); b.inputs["Strength"].default_value = bump; b.inputs["Distance"].default_value = 0.004
        l.new(high, b.inputs["Height"]); l.new(b.outputs["Normal"], p.inputs["Normal"])
    return m


# ---------------------------------------------------------------- shapes

def obj(name, me, m=None):
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    if m:
        me.materials.append(m)
    return o


def lathe(profile, m, n=20, at=(0, 0, 0), rot=(0, 0, 0), smooth=True, uv=None):
    """profile: (radius, height) from the bottom to the top. uv: (from, to) of the profile that carries a picture round it."""
    bm = bmesh.new()
    rows = [[bm.verts.new((r * math.cos(math.tau * i / n), r * math.sin(math.tau * i / n), z)) for i in range(n)] if r > 1e-5 else [bm.verts.new((0, 0, z))] for r, z in profile]
    lay = bm.loops.layers.uv.new("UVMap")
    for k, (a, b) in enumerate(zip(rows, rows[1:])):
        for i in range(n):
            j = (i + 1) % n
            q = [a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]
            q = [v for x, v in enumerate(q) if v not in q[:x]]
            if len(q) < 3:
                continue
            f = bm.faces.new(q); f.smooth = smooth
            if uv and uv[0] <= k < uv[1] and len(q) == 4:
                for lp, (u, v) in zip(f.loops, ((i / n, 0), ((i + 1) / n, 0), ((i + 1) / n, 1), (i / n, 1))):
                    lp[lay].uv = (u, v)
    me = bpy.data.meshes.new("l"); bm.to_mesh(me); bm.free()
    o = obj("l", me, m)
    o.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X")
    return o


def box(size, m, at=(0, 0, 0), rot=(0, 0, 0), bevel=0.004, seg=2):
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.object
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    b = o.modifiers.new("b", "BEVEL"); b.width = min(bevel, min(size) * 0.45); b.segments = seg
    bpy.ops.object.modifier_apply(modifier="b")
    for p in o.data.polygons:
        p.use_smooth = seg > 1
    o.data.materials.append(m)
    o.rotation_euler = rot; o.location = at
    return o


def soft(size, m, at=(0, 0, 0), rot=(0, 0, 0), lumps=0.10, seed=0.0, round_=0.55, cuts=5):
    """A stuffed or folded thing: a box whose corners have gone and whose sides give."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True)
    s = Vector(size) / 2
    for v in bm.verts:
        c = v.co.copy()
        ball = c.normalized() * (abs(c.x) ** 4 + abs(c.y) ** 4 + abs(c.z) ** 4) ** 0.25
        q = c.lerp(ball, round_)
        d = 1 + noise.noise(c * 1.4 + Vector((seed, 3, 7))) * lumps + noise.noise(c * 3.3 + Vector((seed, 1, 2))) * lumps * 0.5
        v.co = Vector((q.x * s.x, q.y * s.y, q.z * s.z)) * d
    for f in bm.faces:
        f.smooth = True
    me = bpy.data.meshes.new("s"); bm.to_mesh(me); bm.free()
    o = obj("s", me, m)
    o.rotation_euler = rot; o.location = at
    return o


def rope(pts, r, m, n=8, closed=False, flat=1.0):
    c = bpy.data.curves.new("r", "CURVE"); c.dimensions = "3D"; c.bevel_depth = r; c.bevel_resolution = max(n // 4, 1); c.resolution_u = 4
    s = c.splines.new("NURBS"); s.points.add(len(pts) - 1); s.use_cyclic_u = closed; s.use_endpoint_u = not closed; s.order_u = 3
    for q, p in zip(s.points, pts):
        q.co = (*p, 1)
    c.use_fill_caps = True
    o = bpy.data.objects.new("r", c); bpy.context.collection.objects.link(o); c.materials.append(m)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o); bpy.data.objects.remove(o)
    for p in me.polygons:
        p.use_smooth = True
    o = obj("r", me)
    return o


def strap(at_y, around, wide, m, thick=0.004):
    """A band round something that lies along y. around: (half width, half height, middle height)."""
    a, b, z = around
    bm = bmesh.new()
    n = 22
    rows = []
    for i in range(n):
        t = math.tau * i / n
        c, s = math.cos(t), math.sin(t)
        rows.append([bm.verts.new(((a + e) * c, at_y + w * wide / 2, z + (b + e) * s)) for w, e in ((-1, 0), (-1, thick), (1, thick), (1, 0))])
    for i in range(n):
        p, q = rows[i], rows[(i + 1) % n]
        for k in range(3):
            bm.faces.new((p[k], q[k], q[k + 1], p[k + 1])).smooth = k == 1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new("st"); bm.to_mesh(me); bm.free()
    return obj("st", me, m)


def spiral(r0, r1, turns, long, m, at=(0, 0, 0), rot=(0, 0, 0), thick=0.003, n=16, squash=1.0):
    """A cloth rolled up, lying along y; its layers can be seen at the ends."""
    bm = bmesh.new()
    steps = int(turns * n)
    rows = []
    for i in range(steps + 1):
        t = i / n * math.tau
        r = r0 + (r1 - r0) * i / steps
        w = long / 2 * (1 - 0.03 * math.sin(i * 0.9))
        x, z = r * math.cos(t), r * math.sin(t) * squash
        x2, z2 = (r - thick) * math.cos(t), (r - thick) * math.sin(t) * squash
        rows.append([bm.verts.new(p) for p in ((x, -w, z), (x, w, z), (x2, w, z2), (x2, -w, z2))])
    for a, b in zip(rows, rows[1:]):
        for k in range(4):
            f = bm.faces.new((a[k], b[k], b[(k + 1) % 4], a[(k + 1) % 4])); f.smooth = k in (0, 2)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new("sp"); bm.to_mesh(me); bm.free()
    o = obj("sp", me, m); o.rotation_euler = rot; o.location = at
    return o


# ---------------------------------------------------------------- what they are made of

BRASS = lambda: surface("brass", (0.62, 0.42, 0.16), (0.82, 0.62, 0.28), 0.32, 0.9, 60, bump=0.05, worn=(0.95, 0.80, 0.45))
COPPER = lambda: surface("copper", (0.55, 0.28, 0.16), (0.74, 0.40, 0.24), 0.35, 0.9, 60, bump=0.05)
STEEL = lambda: surface("steel", (0.30, 0.31, 0.32), (0.48, 0.49, 0.50), 0.42, 0.85, 45, bump=0.10, worn=(0.74, 0.74, 0.72))
RUST = lambda: surface("rust", (0.27, 0.19, 0.14), (0.50, 0.30, 0.18), 0.85, 0.2, 55, bump=0.5, spots=((0.40, 0.40, 0.40), 25, 0.40))
KHAKI = lambda: surface("khaki", (0.36, 0.35, 0.22), (0.47, 0.45, 0.29), 0.95, 0.0, 14, bump=0.35, weave=110, worn=(0.60, 0.57, 0.41))
OLIVE = lambda: surface("olive", (0.25, 0.28, 0.17), (0.34, 0.37, 0.23), 0.95, 0.0, 12, bump=0.35, weave=110, worn=(0.50, 0.50, 0.35))
LEATHER = lambda: surface("leather", (0.25, 0.14, 0.08), (0.40, 0.24, 0.13), 0.55, 0.0, 40, bump=0.25, worn=(0.60, 0.42, 0.27))
ROPE = lambda: surface("rope", (0.52, 0.41, 0.26), (0.74, 0.62, 0.43), 0.95, 0.0, 160, bump=0.8)
WOOD = lambda ax=1: surface("wood", (0.44, 0.29, 0.17), (0.70, 0.52, 0.33), 0.8, 0.0, 55, bump=0.4, grain=ax, worn=(0.80, 0.66, 0.47))


def cartridge(at, rot, k=1.0, short=False, brass=None, tip=None):
    if short:
        case = [(0, 0), (0.0048, 0), (0.0049, 0.0010), (0.0043, 0.0014), (0.0043, 0.0022), (0.0049, 0.0028), (0.0048, 0.019), (0.0045, 0.0192)]
        ball = [(0.0044, 0.019), (0.0043, 0.022), (0.0034, 0.0265), (0.0015, 0.029), (0, 0.0294)]
    else:
        case = [(0, 0), (0.0060, 0), (0.0061, 0.0012), (0.0052, 0.0016), (0.0052, 0.003), (0.0060, 0.0038), (0.0058, 0.044), (0.0042, 0.049), (0.0042, 0.057), (0.0040, 0.0572)]
        ball = [(0.0039, 0.057), (0.0038, 0.062), (0.0030, 0.070), (0.0014, 0.077), (0, 0.0795)]
    f = lambda p: [(r * k, z * k) for r, z in p]
    return [lathe(f(case), brass, 12, at, rot), lathe(f(ball), tip, 12, at, rot)]


# ---------------------------------------------------------------- the things

def bread():
    crust = surface("crust", (0.52, 0.29, 0.12), (0.80, 0.55, 0.27), 0.75, 0, 16, bump=0.7, spots=((0.36, 0.17, 0.07), 9, 0.44), worn=(0.38, 0.19, 0.08))
    crumb = surface("crumb", (0.80, 0.66, 0.44), (0.93, 0.83, 0.63), 0.95, 0, 90, bump=1.0)
    prof = [(0, 0), (0.07, 0), (0.098, 0.008), (0.108, 0.024), (0.101, 0.043), (0.078, 0.057), (0.045, 0.063), (0, 0.065)]
    for at, rot, s in (((0, 0, 0), (0, 0, 0), 1.0), ((0.075, 0.03, 0.056), (0.10, -0.40, 0.5), 0.94)):
        o = lathe([(r * s, z * s) for r, z in prof], crust, 26, at, rot)
        for v in o.data.vertices:
            v.co += v.co.normalized() * noise.noise(v.co * 22) * 0.006
        # Three cuts that opened in the oven.
        for i in (-1, 0, 1):
            y = i * 0.040 * s
            top = lambda q: float(np.interp(q, [0.0, 0.045, 0.078, 0.101], [0.065, 0.063, 0.057, 0.043]))
            pts = [(x * s, y + 0.004 * math.sin(x * 40 + i), (top(math.hypot(x, y / s)) - 0.0015) * s) for x in np.linspace(-0.062 + 0.014 * abs(i), 0.062 - 0.014 * abs(i), 9)]
            c = rope(pts, 0.0058, crumb, 6)
            c.matrix_world = o.matrix_world.copy()


def label(name, back, draw):
    im = Image.new("RGB", (512, 256), back); d = ImageDraw.Draw(im)
    for y, c in ((0, (232, 222, 190)), (22, (200, 160, 70)), (228, (200, 160, 70)), (234, (232, 222, 190))):
        d.rectangle([0, y, 512, y + (22 if y in (0, 234) else 6)], fill=c)
    for x in (128, 384):
        d.ellipse([x - 88, 38, x + 88, 218], fill=(238, 228, 200)); d.ellipse([x - 88, 38, x + 88, 218], outline=(200, 160, 70), width=5)
        draw(d, x)
    p = f"{TMP}/{name}.png"; im.save(p)
    return p


def can():
    def tomato(d, x):
        d.ellipse([x - 48, 84, x + 48, 176], fill=(196, 44, 26)); d.ellipse([x - 34, 94, x - 8, 116], fill=(226, 100, 76))
        d.polygon([(x, 92), (x - 34, 76), (x - 12, 84), (x - 8, 62), (x + 4, 82), (x + 30, 70), (x + 14, 90)], fill=(64, 104, 48))
    def fish(d, x):
        d.ellipse([x - 62, 100, x + 38, 156], fill=(70, 104, 130)); d.polygon([(x + 28, 128), (x + 70, 98), (x + 60, 128), (x + 70, 158)], fill=(70, 104, 130))
        d.ellipse([x - 58, 118, x + 30, 156], fill=(172, 190, 196)); d.ellipse([x - 48, 114, x - 38, 124], fill=(20, 24, 30))
        for i in range(4): d.arc([x - 30 + i * 14, 106, x - 10 + i * 14, 150], 270, 90, fill=(48, 78, 100), width=3)
    def beans(d, x):
        for i, (a, b) in enumerate(((-36, 100), (6, 88), (-14, 126), (28, 122), (-42, 144), (6, 156))):
            d.ellipse([x + a - 6, b, x + a + 30, b + 22], fill=(214, 176, 106) if i % 2 else (196, 154, 84))
    tin = surface("tin", (0.55, 0.55, 0.53), (0.76, 0.75, 0.71), 0.35, 0.8, 50, bump=0.06, spots=((0.46, 0.30, 0.19), 34, 0.36), worn=(0.88, 0.87, 0.83))
    for at, r, h, back, f, turn in (((-0.045, 0.015, 0), 0.037, 0.108, (150, 38, 28), tomato, 2.9), ((0.042, 0.03, 0), 0.042, 0.070, (34, 66, 92), fish, 3.3), ((0.012, -0.052, 0), 0.033, 0.082, (92, 100, 48), beans, 3.0)):
        paper = surface("paper", (0.80, 0.78, 0.72), (1, 1, 1), 0.8, 0, 30, bump=0.1, picture=label(f.__name__, back, f))
        lathe([(0, 0.002), (r * 0.93, 0.002), (r * 0.95, 0), (r, 0.001), (r, 0.004), (r * 0.975, 0.006), (r * 0.975, h - 0.006), (r, h - 0.004), (r, h - 0.001), (r * 0.95, h), (r * 0.93, h - 0.003), (r * 0.72, h - 0.003), (r * 0.70, h - 0.0045), (r * 0.40, h - 0.0045), (r * 0.38, h - 0.003), (0, h - 0.003)], tin, 28, at)
        lathe([(r * 0.982, 0.010), (r * 0.982, h - 0.010)], paper, 28, at, (0, 0, turn), uv=(0, 1))


def dates():
    straw = surface("straw", (0.56, 0.40, 0.20), (0.80, 0.63, 0.37), 0.9, 0, 40, bump=0.9, weave=60)
    fruit = surface("date", (0.17, 0.07, 0.03), (0.42, 0.20, 0.09), 0.22, 0, 60, bump=0.6, worn=(0.60, 0.34, 0.16))
    lathe([(0, 0.004), (0.085, 0.004), (0.090, 0), (0.105, 0.012), (0.128, 0.045), (0.133, 0.050), (0.128, 0.053), (0.115, 0.040), (0.09, 0.016), (0, 0.014)], straw, 30)
    r = np.random.default_rng(4)
    for i in range(44):
        a, q = i * 2.39996, 0.098 * math.sqrt((i % 30 + 0.5) / 30) * (1.0 if i < 30 else 0.55)
        z = 0.036 + (0.017 if i >= 30 else 0) + (0.006 if q < 0.05 else 0)
        o = lathe([(0, -0.019), (0.006, -0.017), (0.0098, -0.007), (0.0100, 0.006), (0.0068, 0.016), (0.0022, 0.019), (0.0020, 0.022), (0, 0.022)], fruit, 9, (math.cos(a) * q, math.sin(a) * q, z), (1.45 + r.uniform(-0.25, 0.25), 0, r.uniform(0, 6.2)))
        for v in o.data.vertices:
            v.co *= 1 + noise.noise(v.co * 260 + Vector((i, 0, 0))) * 0.10


def canteen(cover, full):
    """Kidney-shaped, 1 litre, as the armies had them."""
    metal = surface("alu", (0.58, 0.59, 0.58), (0.76, 0.77, 0.75), 0.38, 0.75, 30, bump=0.12, spots=((0.36, 0.37, 0.36), 20, 0.40), worn=(0.92, 0.92, 0.90))
    m = cover or metal
    bm = bmesh.new(); n = 26
    prof = [(0.0, 0.0), (0.72, 0.0), (0.94, 0.012), (1.0, 0.045), (1.0, 0.12), (0.95, 0.150), (0.74, 0.172), (0.42, 0.183), (0.30, 0.186)]
    rows = []
    for r, z in prof:
        row = []
        for i in range(n):
            t = math.tau * i / n
            x, y = 0.070 * r * math.cos(t), 0.036 * r * math.sin(t)
            row.append(bm.verts.new((x, y + 0.012 * r * (x / 0.07) ** 2, z)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])).smooth = True
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    me = bpy.data.meshes.new("c"); bm.to_mesh(me); bm.free()
    parts = [obj("c", me, m)]
    parts.append(lathe([(0.0165, 0.180), (0.0165, 0.200)], metal, 16))
    if cover:
        web = surface("web", (0.42, 0.40, 0.27), (0.56, 0.53, 0.37), 0.95, 0, 20, bump=0.4, weave=160)
        for x in (-0.030, 0.030):
            parts.append(box((0.026, 0.004, 0.066), m, (x, -0.0345, 0.133), (0.10, 0, 0), 0.0015)); parts.append(lathe([(0, 0), (0.0062, 0), (0.0050, 0.003), (0, 0.004)], BRASS(), 12, (x, -0.0395, 0.110), (math.pi / 2, 0, 0)))
        parts.append(rope([(0.055, 0.01, 0.155), (0.085, 0.01, 0.13), (0.095, 0.0, 0.06), (0.105, -0.05, 0.006), (0.04, -0.09, 0.004), (-0.05, -0.085, 0.004), (-0.10, -0.045, 0.006), (-0.09, 0.0, 0.07), (-0.082, 0.01, 0.135), (-0.055, 0.01, 0.155)], 0.0075, web, 6))
        parts.append(lathe([(0.0185, 0.196), (0.0200, 0.198), (0.0200, 0.219), (0.0185, 0.222), (0, 0.2225)], surface("cap", (0.09, 0.09, 0.09), (0.18, 0.18, 0.17), 0.5, 0, 60, bump=0.2, worn=(0.40, 0.40, 0.38)), 18))
    else:
        cap = surface("cap", (0.09, 0.09, 0.09), (0.18, 0.18, 0.17), 0.5, 0, 60, bump=0.2, worn=(0.40, 0.40, 0.38))
        parts.append(lathe([(0.0165, 0.200), (0.0140, 0.199), (0.0140, 0.186), (0, 0.186)], cap, 16))
        turn = Matrix.Translation((0, 0, 0.037)) @ Matrix.Rotation(0.5, 4, "Z") @ Matrix.Rotation(-math.pi / 2, 4, "X") @ Matrix.Translation((0, 0, -0.09))
        for o in parts:
            o.matrix_world = turn @ o.matrix_world
        lathe([(0, 0), (0.0185, 0), (0.0200, 0.002), (0.0200, 0.023), (0.0170, 0.023), (0.0170, 0.006), (0, 0.006)], cap, 18, (0.085, -0.075, 0.0), (0, 0, 0))
        rope([(0.085, -0.075, 0.012), (0.10, -0.03, 0.004), (0.085, 0.02, 0.006), (0.058, 0.055, 0.03)], 0.0014, metal, 4)


def rags():
    gauze = surface("gauze", (0.74, 0.70, 0.60), (0.90, 0.87, 0.78), 0.98, 0, 22, bump=0.5, weave=210, spots=((0.64, 0.56, 0.42), 14, 0.36))
    spiral(0.006, 0.030, 6, 0.070, gauze, (-0.036, 0.0, 0.031), (0, 0, 0.25)); spiral(0.006, 0.029, 6, 0.066, gauze, (0.030, 0.026, 0.030), (0, 0, -0.35)); spiral(0.006, 0.027, 6, 0.066, gauze, (0.0, 0.010, 0.080), (0, 0, 0.9))
    # The end of one has come loose.
    bm = bmesh.new(); rows = []
    for i in range(13):
        t = i / 12
        x = -0.055 - 0.02 * t; y = -0.03 - 0.12 * t
        rows.append([bm.verts.new((x + s * 0.032 + 0.03 * math.sin(t * 5), y + 0.01 * s, 0.004 + 0.012 * abs(math.sin(t * 6.5)) * (1 - t * 0.6))) for s in (-1, 0, 1)])
    for a, b in zip(rows, rows[1:]):
        for k in range(2):
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k])).smooth = True
            bm.faces.new((b[k], b[k + 1], a[k + 1], a[k])) if False else None
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.0016)
    me = bpy.data.meshes.new("tail"); bm.to_mesh(me); bm.free(); obj("tail", me, gauze)


def rounds():
    b, t, s = BRASS(), COPPER(), STEEL()
    paper = surface("packet", (0.56, 0.44, 0.27), (0.72, 0.59, 0.39), 0.9, 0, 26, bump=0.5, spots=((0.36, 0.26, 0.15), 16, 0.38), worn=(0.84, 0.74, 0.55))
    soft((0.090, 0.058, 0.030), paper, (0.012, 0.030, 0.015), (0, 0, 0.18), 0.05, 2, 0.18, 6)
    strap(0, (0.0165, 0.0163, 0.015), 0.010, ROPE(), 0.002).matrix_world = Matrix.Translation((0.012, 0.030, 0)) @ Matrix.Rotation(0.18, 4, "Z") @ Matrix.Diagonal((2.85, 1, 1, 1))
    for (x, y, z, a, lean) in ((-0.020, -0.034, 0.006, 0.12, 0.0), (0.018, 0.028, 0.036, -0.35, 0.0)):
        M = Matrix.Translation((x, y, z)) @ Matrix.Rotation(a, 4, "Z")
        for i in range(5):
            for o in cartridge((0, 0, 0), (0, 0, 0), 1.0, False, b, t):
                o.matrix_world = M @ Matrix.Translation(((i - 2) * 0.0128, 0.028, 0)) @ Matrix.Rotation(math.pi / 2, 4, "X")
        c = box((0.068, 0.010, 0.0022), s, bevel=0.0005); c.matrix_world = M @ Matrix.Translation((0, 0.029, -0.0052))
        for q in (-1, 1):
            c = box((0.068, 0.010, 0.0014), s, bevel=0.0004); c.matrix_world = M @ Matrix.Translation((0, 0.029, 0.0062)) if q > 0 else M @ Matrix.Translation((0, 0.0295, -0.0060))


def rounds_smg():
    b, t = BRASS(), COPPER()
    card = surface("card", (0.36, 0.42, 0.33), (0.47, 0.53, 0.42), 0.9, 0, 30, bump=0.3, worn=(0.74, 0.72, 0.60), spots=((0.28, 0.27, 0.19), 18, 0.36))
    W, D, H = 0.104, 0.062, 0.034
    for size, at in (((W, D, 0.002), (0, 0, 0.001)), ((W, 0.002, H), (0, -D / 2, H / 2)), ((W, 0.002, H), (0, D / 2, H / 2)), ((0.002, D, H), (-W / 2, 0, H / 2)), ((0.002, D, H), (W / 2, 0, H / 2))):
        box(size, card, at, bevel=0.0006, seg=1)
    box((W, 0.046, 0.002), card, (0, D / 2 + 0.019, H + 0.011), (0.55, 0, 0), 0.0006, 1)
    for i in range(9):
        for j in range(5):
            if (i, j) in ((8, 0), (7, 0), (8, 1)):
                continue
            cartridge((-0.0455 + i * 0.0114, -0.0235 + j * 0.0118, 0.004), (0, 0, 0), 1.05, True, b, t)
    for x, y, a in ((0.070, -0.030, 0.4), (0.044, -0.056, 1.9), (0.078, -0.010, 1.2)):
        for o in cartridge((0, 0, 0), (0, 0, 0), 1.05, True, b, t):
            o.matrix_world = Matrix.Translation((x, y, 0.0055)) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "X")


def wood():
    r = np.random.default_rng(2)
    m = WOOD(1)
    for i, (x, z, a) in enumerate(((-0.075, 0.016, 0.02), (0.045, 0.017, -0.03), (-0.045, 0.049, -0.05), (0.055, 0.050, 0.04), (0.0, 0.082, 0.02))):
        box((0.105 + r.uniform(-0.01, 0.01), 0.62 + r.uniform(-0.05, 0.05), 0.030), m, (x, r.uniform(-0.03, 0.03), z), (0, r.uniform(-0.02, 0.02), a), 0.003, 1)
    rp = ROPE()
    for y in (-0.17, 0.16):
        for k in (-0.007, 0.007):
            pts = [(-0.135, y + k, 0.0), (-0.14, y + k, 0.04), (-0.105, y + k, 0.074), (-0.05, y + k, 0.104), (0.055, y + k, 0.104), (0.108, y + k, 0.074), (0.115, y + k, 0.03), (0.105, y + k, 0.0)]
            rope(pts, 0.0062, rp, 6, True)
    rope([(-0.01, 0.155, 0.108), (0.02, 0.19, 0.114), (0.045, 0.24, 0.103), (0.03, 0.28, 0.102)], 0.0058, rp, 6)


def scrap():
    s, ru, br = STEEL(), RUST(), BRASS()
    rag = surface("oily", (0.26, 0.23, 0.19), (0.46, 0.41, 0.33), 0.95, 0, 12, bump=0.4, weave=90, spots=((0.10, 0.09, 0.08), 10, 0.42))
    o = soft((0.30, 0.24, 0.012), rag, (0, 0, 0.006), (0, 0, 0.3), 0.30, 5, 0.25, 9)
    def gear(R, teeth, thick, m, at, rot):
        bm = bmesh.new(); ring = []
        for i in range(teeth * 4):
            q = R * (1.0 if i % 4 in (1, 2) else 0.84); t = math.tau * i / (teeth * 4)
            ring.append((q * math.cos(t), q * math.sin(t)))
        hole = [(R * 0.24 * math.cos(math.tau * i / (teeth * 4)), R * 0.24 * math.sin(math.tau * i / (teeth * 4))) for i in range(teeth * 4)]
        lev = [[bm.verts.new((x, y, z)) for x, y in c] for c, z in ((ring, 0), (ring, thick), (hole, thick), (hole, 0))]
        n = len(ring)
        for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
            for i in range(n):
                bm.faces.new((lev[a][i], lev[a][(i + 1) % n], lev[b][(i + 1) % n], lev[b][i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        me = bpy.data.meshes.new("g"); bm.to_mesh(me); bm.free()
        o = obj("g", me, m); o.location = at; o.rotation_euler = rot
        lathe([(R * 0.40, thick), (R * 0.38, thick * 1.5), (R * 0.25, thick * 1.5), (R * 0.25, 0)], m, 16, at, rot)
    gear(0.056, 14, 0.016, s, (-0.055, 0.025, 0.014), (0.05, 0.03, 0.2)); gear(0.034, 10, 0.013, br, (0.012, 0.062, 0.018), (0.35, -0.1, 0.6)); gear(0.043, 12, 0.012, ru, (0.028, -0.012, 0.022), (0.12, 0.38, 0.0))
    rope([(0.075 + 0.014 * math.cos(i * 0.8), -0.062 + i * 0.0021, 0.028 + 0.014 * math.sin(i * 0.8)) for i in range(48)], 0.0028, s, 5)
    for x, y, a in ((-0.05, -0.070, 0.4), (0.0, -0.085, -0.5), (0.098, 0.06, 1.2)):
        M = Matrix.Translation((x, y, 0.022)) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "Y")
        lathe([(0, 0), (0.0125, 0), (0.0125, 0.009), (0, 0.009)], ru, 6, smooth=False).matrix_world = M
        lathe([(0.0066, 0.009), (0.0066, 0.052), (0.005, 0.055), (0, 0.055)], s, 10).matrix_world = M


def charge():
    stick = surface("stick", (0.40, 0.11, 0.07), (0.54, 0.17, 0.10), 0.85, 0, 24, bump=0.35, worn=(0.82, 0.55, 0.40), spots=((0.34, 0.13, 0.09), 14, 0.36))
    end = surface("end", (0.62, 0.50, 0.34), (0.78, 0.66, 0.47), 0.9, 0, 40, bump=0.3)
    tape = surface("tape", (0.10, 0.10, 0.10), (0.20, 0.20, 0.19), 0.6, 0, 40, bump=0.3, worn=(0.36, 0.36, 0.34))
    fuse = surface("fuse", (0.62, 0.58, 0.48), (0.82, 0.78, 0.66), 0.95, 0, 200, bump=0.7)
    for i in range(7):
        x, z = ((i - 1.5) * 0.034, 0.017) if i < 4 else ((i - 5) * 0.034, 0.0465)
        o = lathe([(0, -0.104), (0.0145, -0.104), (0.0165, -0.100), (0.0165, 0.100), (0.0145, 0.104), (0, 0.104)], stick, 14)
        o.matrix_world = Matrix.Translation((x, 0, z)) @ Matrix.Rotation(math.pi / 2, 4, "X")
        for s in (-1, 1):
            q = lathe([(0, 0), (0.012, 0), (0.011, 0.002), (0, 0.002)], end, 12); q.matrix_world = Matrix.Translation((x, s * 0.104, z)) @ Matrix.Rotation(-s * math.pi / 2, 4, "X")
    for y in (-0.055, 0.055):
        strap(y, (0.0705, 0.0345, 0.032), 0.024, tape, 0.002)
    lathe([(0, 0), (0.0042, 0), (0.0042, 0.03), (0.0026, 0.032)], STEEL(), 10, (0.0, -0.100, 0.0465), (math.pi / 2, 0, 0))
    rope([(0, -0.128, 0.0465), (0.005, -0.160, 0.055), (0.045, -0.175, 0.045), (0.085, -0.13, 0.010), (0.085, -0.07, 0.006), (0.10, -0.02, 0.006), (0.115, 0.03, 0.008), (0.10, 0.07, 0.03)], 0.0028, fuse, 5)


def tent():
    can_, lea = OLIVE(), LEATHER()
    spiral(0.02, 0.098, 5, 0.62, can_, (0, 0, 0.085), (0, 0, 0), 0.012, 20, 0.88)
    for y in (-0.19, 0.19):
        strap(y, (0.101, 0.089, 0.085), 0.030, lea, 0.005)
        box((0.030, 0.040, 0.006), BRASS(), (0.045, y, 0.168), (0, 0.42, 0), 0.002)
    w = WOOD(1)
    for x, z in ((0.112, 0.016), (0.128, 0.040), (0.098, 0.040)):
        o = lathe([(0, -0.34), (0.012, -0.335), (0.0125, 0.335), (0, 0.34)], w, 10); o.matrix_world = Matrix.Translation((x, 0.01, z)) @ Matrix.Rotation(math.pi / 2, 4, "X")
    rope([(0.03, -0.31, 0.11), (0.05, -0.36, 0.03), (-0.03, -0.38, 0.006), (-0.10, -0.33, 0.006), (-0.06, -0.31, 0.03)], 0.005, ROPE(), 6)


def coat():
    """A heavy striped coat of wool, folded."""
    wool = surface("wool", (0.33, 0.22, 0.14), (0.46, 0.32, 0.21), 1.0, 0, 26, bump=0.8, weave=70, stripes=((0.80, 0.72, 0.56), 5.2, 0), worn=(0.55, 0.42, 0.29))
    inner = surface("inner", (0.62, 0.53, 0.38), (0.74, 0.65, 0.48), 1.0, 0, 26, bump=0.6, weave=80)
    soft((0.40, 0.33, 0.060), wool, (0, 0, 0.030), (0, 0, 0), 0.07, 1, 0.24, 9); soft((0.375, 0.31, 0.055), wool, (0.006, 0.006, 0.078), (0, 0, 0.02), 0.08, 2, 0.26, 9)
    # A sleeve lies across it, the hood is turned up at the back.
    soft((0.115, 0.27, 0.036), wool, (-0.105, -0.022, 0.116), (0, 0.03, 0.20), 0.09, 4, 0.40, 7); soft((0.115, 0.27, 0.036), wool, (0.105, -0.018, 0.116), (0, -0.03, -0.22), 0.09, 5, 0.40, 7)
    soft((0.23, 0.12, 0.060), wool, (0.0, 0.110, 0.126), (0.18, 0, 0), 0.10, 7, 0.55, 7); soft((0.15, 0.055, 0.030), inner, (0.0, 0.066, 0.143), (0.35, 0, 0), 0.08, 8, 0.6, 6)
    horn = surface("horn", (0.12, 0.08, 0.05), (0.26, 0.17, 0.10), 0.3, 0, 50, bump=0.1, worn=(0.46, 0.34, 0.22))
    for i in range(3):
        lathe([(0, 0), (0.0135, 0), (0.0145, 0.002), (0.0135, 0.005), (0.009, 0.0045), (0, 0.004)], horn, 16, (0.0, 0.010 - i * 0.052, 0.108))


def big_bag():
    k, l, b = KHAKI(), LEATHER(), BRASS()
    soft((0.36, 0.20, 0.44), k, (0, 0, 0.22), (0, 0, 0), 0.05, 3, 0.42, 8)
    soft((0.25, 0.09, 0.19), k, (0, -0.115, 0.140), (0, 0, 0), 0.06, 5, 0.42, 6)
    for s in (-1, 1):
        soft((0.09, 0.15, 0.20), k, (s * 0.195, 0.0, 0.150), (0, 0, 0), 0.06, 6 + s, 0.45, 6)
    soft((0.375, 0.225, 0.10), k, (0, -0.008, 0.405), (0.05, 0, 0), 0.05, 9, 0.40, 8); soft((0.33, 0.030, 0.15), k, (0, -0.108, 0.345), (0.06, 0, 0), 0.04, 11, 0.30, 6)
    for x in (-0.085, 0.085):
        box((0.026, 0.006, 0.20), l, (x, -0.133, 0.315), (0.03, 0, 0), 0.002); box((0.036, 0.008, 0.028), b, (x, -0.139, 0.262), (0.03, 0, 0), 0.002)
        box((0.020, 0.006, 0.075), l, (x * 0.6, -0.165, 0.190), (0.02, 0, 0), 0.002); box((0.028, 0.007, 0.020), b, (x * 0.6, -0.169, 0.172), (0.02, 0, 0), 0.002)
    blanket = surface("blanket", (0.36, 0.37, 0.38), (0.48, 0.49, 0.49), 1.0, 0, 18, bump=0.7, weave=80, stripes=((0.56, 0.20, 0.14), 3.0, 1))
    spiral(0.012, 0.062, 5, 0.46, blanket, (0, -0.005, 0.505), (0, 0, math.pi / 2), 0.009, 16)
    for x in (-0.12, 0.12):
        strap(0, (0.066, 0.066, 0), 0.022, l, 0.004).matrix_world = Matrix.Translation((x, -0.005, 0.505)) @ Matrix.Rotation(math.pi / 2, 4, "Z")
    for s in (-1, 1):
        rope([(s * 0.09, 0.09, 0.40), (s * 0.12, 0.165, 0.36), (s * 0.14, 0.175, 0.22), (s * 0.15, 0.10, 0.06)], 0.012, l, 6)


def scan(pid, turn=0.0):
    from fetch_props import fetch
    keep = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=fetch(pid))
    for o in set(bpy.data.objects) - keep:
        if o.parent is None:
            o.matrix_world = Matrix.Rotation(turn, 4, "Z") @ o.matrix_world


# ---------------------------------------------------------------- what stands in the houses and has no photograph

PAINT = lambda: surface("paint", (0.24, 0.28, 0.20), (0.32, 0.36, 0.26), 0.6, 0.1, 9, bump=0.10, worn=(0.50, 0.46, 0.38), spots=((0.33, 0.20, 0.12), 11, 0.37))


def locker():
    """An army locker, two doors: its body, open at the front."""
    m, dark = PAINT(), surface("inside", (0.12, 0.14, 0.10), (0.18, 0.20, 0.15), 0.8, 0, 9, bump=0.1)
    W, D, H = 0.92, 0.48, 1.86
    for size, at in (((0.018, D, H), (-W / 2, 0, H / 2 + 0.06)), ((0.018, D, H), (W / 2, 0, H / 2 + 0.06)), ((W, D, 0.018), (0, 0, H + 0.06)), ((W, D, 0.018), (0, 0, 0.07)), ((0.018, D - 0.03, H), (0, 0.012, H / 2 + 0.06))):
        box(size, m, at, bevel=0.003, seg=1)
    box((W, 0.012, H), dark, (0, D / 2 - 0.006, H / 2 + 0.06), bevel=0.002, seg=1)
    for x in (-W / 4, W / 4):
        box((W / 2 - 0.02, D - 0.05, 0.012), dark, (x, 0.012, 1.55), bevel=0.002, seg=1); box((W / 2 - 0.02, D - 0.05, 0.010), dark, (x, 0.012, 0.42), bevel=0.002, seg=1)
        rope([(x - W / 4 + 0.02, 0.0, 1.47), (x + W / 4 - 0.02, 0.0, 1.47)], 0.008, STEEL(), 6)
        # A shirt on its hanger, boots below.
        soft((0.10, 0.30, 0.62), KHAKI(), (x + 0.03, 0.02, 1.12), (0, 0, 0.2), 0.12, x, 0.35, 6)
    for x in (-W / 2 + 0.05, W / 2 - 0.05):
        for y in (-D / 2 + 0.05, D / 2 - 0.05):
            box((0.05, 0.05, 0.07), m, (x, y, 0.035), bevel=0.004, seg=1)


def locker_door(s):
    """s: 1 for the right one. Its hinge is at the origin."""
    m, st = PAINT(), STEEL()
    w, h = 0.445, 1.82
    box((w, 0.020, h), m, (-s * w / 2, 0, h / 2), bevel=0.006, seg=2)
    box((w - 0.09, 0.006, h - 0.52), m, (-s * w / 2, -0.012, h / 2), bevel=0.003, seg=1)
    for z0 in (h - 0.20, 0.10):
        for i in range(4):
            box((0.20, 0.012, 0.016), surface("slot", (0.03, 0.03, 0.03), (0.06, 0.06, 0.05), 0.9), (-s * w / 2, -0.008, z0 + i * 0.034), (0.5, 0, 0), 0.002, 1)
    box((0.022, 0.030, 0.11), st, (-s * (w - 0.05), -0.020, h * 0.53), bevel=0.006, seg=2); lathe([(0, 0), (0.013, 0), (0.013, 0.006), (0, 0.006)], st, 12, (-s * (w - 0.05), -0.012, h * 0.62), (math.pi / 2, 0, 0))


def sack():
    """Grain, sewn up."""
    jute = surface("jute", (0.46, 0.36, 0.23), (0.64, 0.52, 0.35), 1.0, 0, 16, bump=0.7, weave=75, worn=(0.74, 0.63, 0.45), spots=((0.38, 0.29, 0.18), 6, 0.40))
    soft((0.64, 0.38, 0.21), jute, (0, 0, 0.105), (0, 0, 0), 0.10, 2, 0.42, 9)
    for s in (-1, 1):
        for q in (-1, 1):
            soft((0.075, 0.055, 0.05), jute, (s * 0.31, q * 0.13, 0.115), (0, 0, s * q * 0.5), 0.1, s + q, 0.6, 3)
    r = ROPE()
    for i in range(9):
        y = -0.12 + i * 0.03
        rope([(0.315, y, 0.13), (0.332, y + 0.008, 0.105), (0.318, y + 0.016, 0.08)], 0.0035, r, 4)


FURNITURE = {"locker__o": (locker, 512, 900), "locker__a": (lambda: locker_door(1), 256, 260), "locker__b": (lambda: locker_door(-1), 256, 260), "sack_bag": (sack, 256, 620)}

THINGS = {
    # name: (how to make it, texture side, most triangles, turn on the picture, height of the eye)
    "bread": (bread, 256, 1500, 0.4, 0.55), "can": (can, 512, 1500, 0.0, 0.42), "dates": (dates, 256, 2600, 0.0, 0.75), "flask": (lambda: canteen(OLIVE(), True), 256, 1400, 0.35, 0.30),
    "flask_empty": (lambda: canteen(None, False), 256, 1400, 0.2, 0.55), "rags": (rags, 256, 1600, 0.5, 0.55), "rounds": (rounds, 256, 2200, 0.35, 0.65), "rounds_smg": (rounds_smg, 256, 2600, 0.35, 0.60),
    "wood": (wood, 256, 900, 0.85, 0.45), "scrap": (scrap, 512, 2400, 0.2, 0.70), "charge": (charge, 256, 1600, 0.65, 0.55), "tent": (tent, 256, 1600, 0.9, 0.42), "coat": (coat, 512, 1900, 0.35, 0.62), "big_bag": (big_bag, 512, 2600, 0.45, 0.22),
}
SCANS = {"medkit": ("medical_box", 0.45, 0.50), "fuel": ("metal_jerrycan_green", 0.55, 0.28), "grenade": ("stick_grenade", 0.0, 0.5)}


# ---------------------------------------------------------------- picture and painting

def everything():
    return [o for o in bpy.data.objects if o.type == "MESH"]


def join(name):
    all_ = everything()
    bpy.ops.object.select_all(action="DESELECT")
    for o in all_:
        o.select_set(True)
        o.data = o.data.copy()
    bpy.context.view_layer.objects.active = all_[0]
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.name = o.data.name = name
    return o


def picture(name, objs, turn, high, path=None, wide=360, tall=300):
    """Under a warm lamp from the left and a cold window from the right."""
    s = bpy.context.scene
    s.render.engine = "CYCLES"; s.cycles.device = "CPU"; s.cycles.samples = 96; s.cycles.use_denoising = False
    s.render.film_transparent = True; s.render.resolution_x, s.render.resolution_y = wide * 2, tall * 2; s.render.resolution_percentage = 100
    s.view_settings.view_transform = "Standard"; s.view_settings.look = "None"
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.72, 0.85, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.42
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    lo = Vector([min(p[i] for p in pts) for i in range(3)]); hi = Vector([max(p[i] for p in pts) for i in range(3)])
    mid, R = (lo + hi) / 2, (hi - lo).length / 2
    made = []
    for kind, at, power, size, c in (("AREA", (-1.6, -1.5, 2.2), 100, 1.0, (1.0, 0.90, 0.76)), ("AREA", (2.0, -0.6, 1.0), 30, 1.6, (0.74, 0.86, 1.0)), ("AREA", (0.6, 2.0, 1.6), 55, 1.2, (1.0, 0.95, 0.9))):
        l = bpy.data.lights.new("l", kind); l.energy = power * R * R; l.size = size * R; l.color = c
        o = bpy.data.objects.new("l", l); bpy.context.collection.objects.link(o); o.location = mid + Vector(at) * R
        o.rotation_mode = "QUATERNION"; o.rotation_quaternion = (mid - o.location).to_track_quat("-Z", "Y"); made.append(o)
    cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"; co = bpy.data.objects.new("c", cam); bpy.context.collection.objects.link(co); made.append(co)
    d = Vector((math.sin(turn) * math.cos(high), -math.cos(turn) * math.cos(high), math.sin(high)))
    co.location = mid + d * R * 6; co.rotation_mode = "QUATERNION"; co.rotation_quaternion = (-d).to_track_quat("-Z", "Y")
    cam.clip_end = R * 20; cam.clip_start = R * 0.01
    bpy.context.view_layer.update()
    inv = co.matrix_world.inverted()
    q = [inv @ p for p in pts]
    x0, x1, y0, y1 = min(p.x for p in q), max(p.x for p in q), min(p.y for p in q), max(p.y for p in q)
    co.location += co.matrix_world.to_3x3() @ Vector(((x0 + x1) / 2, (y0 + y1) / 2, 0))
    cam.ortho_scale = max(x1 - x0, (y1 - y0) * wide / tall) * 1.04
    s.camera = co
    s.render.filepath = f"{TMP}/{name}_r.png"
    bpy.ops.render.render(write_still=True)
    im = Image.open(f"{TMP}/{name}_r.png").convert("RGBA")
    a = np.asarray(im).astype(np.float32) / 255
    # Smaller by half: that is as good as twice the samples. Premultiplied, or the rim goes dark.
    pm = a.copy(); pm[..., :3] *= pm[..., 3:]
    h, w_ = pm.shape[:2]
    pm = pm[: h // 2 * 2, : w_ // 2 * 2].reshape(h // 2, 2, w_ // 2, 2, 4).mean((1, 3))
    pm[..., :3] /= np.maximum(pm[..., 3:], 1e-4)
    im = Image.fromarray((pm.clip(0, 1) * 255).astype(np.uint8), "RGBA")
    im = im.crop(im.getbbox()); im.save(path or f"{PICS}/{name}.png")
    for o in made:
        bpy.data.objects.remove(o)
    return im.size


def paint(o, side, budget):
    """All its surfaces onto one picture and one for the bumps; then as few triangles as it needs."""
    s = bpy.context.scene
    s.render.engine = "CYCLES"; s.cycles.samples = 24; s.cycles.device = "CPU"
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    src = o
    if n > budget:
        # Painted from the fine one onto the coarse one.
        low = o.copy(); low.data = o.data.copy(); bpy.context.collection.objects.link(low)
        w = low.modifiers.new("w", "WELD"); w.merge_threshold = 0.0002
        d = low.modifiers.new("d", "DECIMATE"); d.ratio = budget / n
        bpy.ops.object.select_all(action="DESELECT"); low.select_set(True); bpy.context.view_layer.objects.active = low
        bpy.ops.object.modifier_apply(modifier="w"); bpy.ops.object.modifier_apply(modifier="d")
        o = low
    while len(o.data.uv_layers) > 1:
        o.data.uv_layers.remove(o.data.uv_layers[-1])
    if src is o:
        # The labels need the old layout while they are being painted.
        new = o.data.uv_layers.new(name="paint"); o.data.uv_layers.active = new
    elif not o.data.uv_layers:
        o.data.uv_layers.new(name="paint")
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.012, area_weight=0.3); bpy.ops.object.mode_set(mode="OBJECT")
    if src is o:
        for m in o.data.materials:
            for k in list(m.node_tree.nodes):
                if k.type == "TEX_IMAGE":
                    u = m.node_tree.nodes.new("ShaderNodeUVMap"); u.uv_map = o.data.uv_layers[0].name
                    m.node_tree.links.new(u.outputs[0], k.inputs["Vector"])
    imgs = {k: bpy.data.images.new(f"{o.name}_{k}", side, side, float_buffer=False, is_data=k != "col") for k in ("col", "nrm", "ao")}
    target = bpy.data.materials.new("t"); target.use_nodes = True
    mats = list(o.data.materials)
    if src is not o:
        for i in range(len(o.data.materials)):
            o.data.materials[i] = target
        mats = [target]
    for m in list(src.data.materials):
        if m and m.use_nodes:
            for b in m.node_tree.nodes:
                if b.type == "BSDF_PRINCIPLED":
                    b.inputs["Metallic"].default_value = 0.0
                    for l in list(b.inputs["Metallic"].links):
                        m.node_tree.links.remove(l)
    rays = max(o.dimensions) * 0.05
    for k, kind in (("col", "DIFFUSE"), ("nrm", "NORMAL"), ("ao", "AO")):
        for m in mats:
            t = m.node_tree.nodes.get("bake_to") or m.node_tree.nodes.new("ShaderNodeTexImage"); t.name = "bake_to"; t.image = imgs[k]
            m.node_tree.nodes.active = t; t.select = True
        bpy.ops.object.select_all(action="DESELECT")
        src.select_set(True); o.select_set(True); bpy.context.view_layer.objects.active = o
        a = dict(type=kind, margin=6, use_clear=True)
        if src is not o:
            a.update(use_selected_to_active=True, cage_extrusion=rays * 0.3, max_ray_distance=rays)
        if kind == "DIFFUSE":
            a["pass_filter"] = {"COLOR"}
        bpy.ops.object.bake(**a)
    col = np.array(imgs["col"].pixels[:]).reshape(side, side, 4); ao = np.array(imgs["ao"].pixels[:]).reshape(side, side, 4)
    col[..., :3] *= (0.42 + 0.58 * ao[..., :1])
    col[..., 3] = 1
    imgs["col"].pixels[:] = col.ravel()
    if src is not o:
        bpy.data.objects.remove(src)
    while len(o.data.uv_layers) > 1:
        o.data.uv_layers.remove(o.data.uv_layers[0])
    final = bpy.data.materials.new(o.name); final.use_nodes = True
    t = final.node_tree; p = t.nodes["Principled BSDF"]; p.inputs["Roughness"].default_value = 0.8
    c = t.nodes.new("ShaderNodeTexImage"); c.image = imgs["col"]; t.links.new(c.outputs[0], p.inputs["Base Color"])
    nn = t.nodes.new("ShaderNodeTexImage"); nn.image = imgs["nrm"]; nm = t.nodes.new("ShaderNodeNormalMap"); t.links.new(nn.outputs[0], nm.inputs["Color"]); t.links.new(nm.outputs[0], p.inputs["Normal"])
    for i in imgs.values():
        i.pack()
    o.data.materials.clear(); o.data.materials.append(final)
    for pl in o.data.polygons:
        pl.material_index = 0
    if "Color" in o.data.color_attributes:
        o.data.color_attributes.remove(o.data.color_attributes["Color"])
    return o


def export(o, name):
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    path = f"{OUT}/{name}.glb"
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_animations=False, export_image_format="JPEG", export_jpeg_quality=90)
    print("ITEM", name, sum(len(p.vertices) - 2 for p in o.data.polygons), "tris", [round(v, 2) for v in o.dimensions], os.path.getsize(path) // 1024, "KB", flush=True)


def furnish(name):
    f, side, budget = FURNITURE[name]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    f()
    export(paint(join(name), side, budget), name)


def make(name, only_picture=False):
    f, side, budget, turn, high = THINGS[name]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    f()
    o = join("it_" + name)
    z = min(v.co.z for v in o.data.vertices)
    for v in o.data.vertices:
        v.co.z -= z
    print("PICTURE", name, picture(name, [o], turn, high), flush=True)
    if not only_picture:
        export(paint(o, side, budget), "it_" + name)


if __name__ == "__main__":
    quick = "pictures" in sys.argv
    for n in [a for a in sys.argv[1:] if a != "pictures"] or list(THINGS) + list(SCANS) + list(FURNITURE):
        if n in FURNITURE:
            furnish(n)
        elif n in THINGS:
            make(n, quick)
        else:
            pid, turn, high = SCANS[n]
            bpy.ops.wm.read_factory_settings(use_empty=True)
            scan(pid)
            print("PICTURE", n, picture(n, everything(), turn, high), flush=True)
