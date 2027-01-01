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


def surface(name, a, b, rough=0.8, metal=0.0, size=30.0, detail=6.0, bump=0.3, worn=None, weave=0.0, grain=None, spots=None, stripes=None, picture=None, edge=None):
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
    if edge:
        # Bare metal where it is touched: found by rounding the corners, so it works on few triangles too.
        bv = n.new("ShaderNodeBevel"); bv.inputs["Radius"].default_value = edge[1]; bv.samples = 12
        g = n.new("ShaderNodeNewGeometry"); d = n.new("ShaderNodeVectorMath"); d.operation = "DOT_PRODUCT"
        l.new(bv.outputs["Normal"], d.inputs[0]); l.new(g.outputs["Normal"], d.inputs[1])
        e = n.new("ShaderNodeMath"); e.operation = "SUBTRACT"; e.inputs[0].default_value = 1.0; l.new(d.outputs["Value"], e.inputs[1])
        k = n.new("ShaderNodeMath"); k.operation = "MULTIPLY"; l.new(e.outputs[0], k.inputs[0]); l.new(nz.outputs["Fac"], k.inputs[1])
        s = n.new("ShaderNodeValToRGB"); s.color_ramp.elements[0].position, s.color_ramp.elements[1].position = 0.015, 0.075
        l.new(k.outputs[0], s.inputs["Fac"]); mix(s.outputs["Color"], edge[0], 0.75)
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


def keys():
    """Three on a ring, with a number plate."""
    s, b, r = STEEL(), BRASS(), RUST()
    rope([(0.026 * math.cos(math.tau * i / 14), 0.026 * math.sin(math.tau * i / 14), 0.006 + 0.002 * math.sin(i)) for i in range(14)], 0.0021, s, 8, True)
    for a, k, m in ((-0.62, 1.0, s), (0.0, 1.12, b), (0.60, 0.92, r)):
        M = Matrix.Translation((0.024 * math.sin(a), -0.024 * math.cos(a), 0.006)) @ Matrix.Rotation(a, 4, "Z")
        o = [lathe([(0.0095 * k + 0.0028 * math.cos(q), 0.0028 * math.sin(q)) for q in np.linspace(0, math.tau, 9)], m, 16, (0, -0.010 * k, 0)),
             lathe([(0, 0), (0.0034, 0), (0.0036, 0.003), (0.0028, 0.005), (0.0028, 0.050 * k), (0, 0.051 * k)], m, 10, (0, -0.019 * k, 0), (math.pi / 2, 0, 0)),
             box((0.011, 0.0055, 0.0028), m, (0.0065, -0.062 * k, 0), bevel=0.0006, seg=1), box((0.0085, 0.0045, 0.0028), m, (0.0053, -0.052 * k, 0), bevel=0.0006, seg=1)]
        bpy.context.view_layer.update()
        for q in o:
            q.matrix_world = M @ q.matrix_world
    box((0.024, 0.034, 0.0022), b, (0.004, 0.044, 0.004), (0, 0, 0.35), 0.0016); rope([(0.0, 0.024, 0.006), (0.001, 0.030, 0.007), (0.002, 0.032, 0.004)], 0.0012, s, 4)


def crowbar():
    s = surface("bar", (0.10, 0.12, 0.15), (0.20, 0.23, 0.27), 0.5, 0.6, 35, bump=0.18, worn=(0.66, 0.66, 0.64), spots=((0.40, 0.23, 0.13), 22, 0.40))
    rope([(-0.30, 0, 0.012), (-0.15, 0, 0.010), (0.0, 0, 0.010), (0.17, 0, 0.010), (0.225, 0, 0.016), (0.262, 0, 0.045), (0.258, 0, 0.085), (0.225, 0, 0.100)], 0.0098, s, 8)
    for y in (-0.0062, 0.0062):
        box((0.050, 0.0085, 0.009), s, (0.208, y, 0.100), (0, 0.32, 0.16 * (1 if y > 0 else -1)), 0.002)
    box((0.066, 0.026, 0.009), s, (-0.325, 0, 0.011), (0, 0.10, 0), 0.003)


def gun_parts():
    """A barrel, a bolt, a sight and two springs in an oiled cloth."""
    s, w = STEEL(), WOOD(0)
    blue = surface("blued", (0.10, 0.11, 0.14), (0.18, 0.20, 0.25), 0.3, 0.85, 40, bump=0.05, worn=(0.60, 0.60, 0.60))
    cloth = surface("cloth", (0.50, 0.42, 0.28), (0.66, 0.57, 0.40), 0.95, 0, 14, bump=0.4, weave=95, spots=((0.22, 0.18, 0.12), 9, 0.40))
    soft((0.34, 0.22, 0.012), cloth, (0, 0, 0.006), (0, 0, 0.12), 0.28, 3, 0.25, 9); soft((0.13, 0.20, 0.016), cloth, (-0.13, 0.01, 0.016), (0, 0.10, 0.12), 0.24, 8, 0.4, 7)
    lathe([(0, 0), (0.0072, 0), (0.0078, 0.02), (0.0085, 0.10), (0.0115, 0.17), (0.0135, 0.20), (0.0135, 0.235), (0.010, 0.237), (0, 0.237)], blue, 14, (-0.105, 0.052, 0.024), (0, math.pi / 2, 0.02))
    lathe([(0, 0), (0.0095, 0), (0.0095, 0.070), (0.0075, 0.072), (0.0075, 0.088), (0, 0.088)], s, 14, (-0.045, 0.004, 0.022), (0, math.pi / 2, -0.12))
    lathe([(0, 0), (0.0042, 0), (0.0042, 0.024), (0.0082, 0.027), (0.0090, 0.034), (0.006, 0.040), (0, 0.042)], s, 12, (0.022, -0.006, 0.024), (1.25, 0, -0.12))
    for x, y, a, n in ((-0.02, -0.055, 0.3, 40), (0.075, -0.035, -0.5, 30)):
        rope([(x + math.cos(a) * i * 0.0022 - math.sin(a) * 0.0062 * math.cos(i * 0.9), y + math.sin(a) * i * 0.0022 + math.cos(a) * 0.0062 * math.cos(i * 0.9), 0.021 + 0.0062 * math.sin(i * 0.9)) for i in range(n)], 0.0013, s, 4)
    box((0.036, 0.013, 0.007), blue, (0.105, 0.012, 0.018), (0, 0, 0.5), 0.0015); box((0.004, 0.013, 0.016), blue, (0.115, 0.018, 0.025), (0, 0, 0.5), 0.001)


def coat_thick():
    """A long quilted winter coat of the army with a collar of sheepskin, folded."""
    k = surface("quilt", (0.30, 0.31, 0.19), (0.40, 0.41, 0.27), 0.95, 0, 22, bump=0.45, weave=100, worn=(0.54, 0.52, 0.36))
    fur = surface("fur", (0.66, 0.56, 0.41), (0.86, 0.78, 0.62), 1.0, 0, 75, bump=1.6, detail=9)
    soft((0.42, 0.34, 0.085), k, (0, 0, 0.042), (0, 0, 0), 0.05, 1, 0.34, 9); soft((0.40, 0.325, 0.080), k, (0.004, 0.004, 0.112), (0, 0, 0.02), 0.06, 2, 0.36, 9)
    # Its seams.
    for i in range(6):
        y = -0.13 + i * 0.05
        rope([(x, y + 0.004 * math.sin(x * 30 + i), 0.151 - 0.10 * abs(x / 0.20) ** 5) for x in np.linspace(-0.185, 0.185, 9)], 0.0022, k, 4)
    soft((0.30, 0.13, 0.060), fur, (0.0, 0.105, 0.165), (0.15, 0, 0), 0.16, 7, 0.62, 9)
    for s in (-1, 1):
        soft((0.075, 0.20, 0.040), fur, (s * 0.072, 0.010, 0.162), (0, 0, s * 0.42), 0.16, 9 + s, 0.6, 8)
    for i in range(3):
        lathe([(0, 0), (0.012, 0), (0.013, 0.003), (0.010, 0.006), (0, 0.005)], BRASS(), 14, (0.0, -0.045 - i * 0.042, 0.152 - i * 0.004))


def boots():
    l = surface("boot", (0.13, 0.08, 0.05), (0.25, 0.16, 0.09), 0.45, 0, 34, bump=0.25, worn=(0.48, 0.34, 0.22), spots=((0.40, 0.33, 0.24), 12, 0.34))
    sole, lace, b = surface("sole", (0.05, 0.045, 0.04), (0.11, 0.10, 0.09), 0.9, 0, 40, bump=0.4), surface("lace", (0.40, 0.33, 0.23), (0.54, 0.46, 0.33), 0.95, 0, 200, bump=0.6), BRASS()
    for x, turn, tip in ((-0.065, 0.10, 0.0), (0.075, -0.32, 0.0)):
        M = Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(tip, 4, "Y")
        o = [soft((0.092, 0.295, 0.024), sole, (0, 0, 0.012), (0, 0, 0), 0.02, 2, 0.55, 7), soft((0.074, 0.075, 0.030), sole, (0, 0.100, 0.014), (0, 0, 0), 0.02, 3, 0.35, 5),
             soft((0.094, 0.180, 0.082), l, (0, -0.058, 0.058), (0.10, 0, 0), 0.05, 4, 0.75, 8), soft((0.084, 0.150, 0.120), l, (0, 0.066, 0.078), (0, 0, 0), 0.03, 5, 0.70, 8),
             lathe([(0.040, 0.0), (0.041, 0.06), (0.045, 0.13), (0.049, 0.185), (0.051, 0.190), (0.044, 0.188), (0.040, 0.13), (0.0, 0.08)], l, 22, (0, 0.070, 0.090)),
             soft((0.036, 0.020, 0.150), l, (0, 0.014, 0.190), (-0.10, 0, 0), 0.05, 6, 0.5, 5)]
        for i in range(6):
            y, z = 0.022 - 0.0 * i, 0.128 + i * 0.024
            o.append(rope([(-0.024, y + 0.002, z), (0, y - 0.014, z + 0.007), (0.024, y + 0.002, z + 0.014)], 0.0024, lace, 5)); o.append(rope([(0.024, y + 0.002, z), (0, y - 0.013, z + 0.007), (-0.024, y + 0.002, z + 0.014)], 0.0024, lace, 5))
        o.append(rope([(0, 0.012, 0.268), (0.03, -0.012, 0.262), (0.045, -0.02, 0.215), (0.040, -0.006, 0.19)], 0.0024, lace, 5)); o.append(rope([(0, 0.012, 0.268), (-0.026, -0.014, 0.265), (-0.042, -0.022, 0.23)], 0.0024, lace, 5))
        bpy.context.view_layer.update()
        for q in o:
            q.matrix_world = M @ q.matrix_world


def blade():
    """A long knife with a horn grip, half out of its sheath."""
    st = surface("edge", (0.52, 0.54, 0.56), (0.74, 0.76, 0.78), 0.22, 0.9, 30, bump=0.04, worn=(0.92, 0.92, 0.92), spots=((0.40, 0.36, 0.32), 40, 0.30))
    horn = surface("horn", (0.16, 0.10, 0.06), (0.40, 0.27, 0.16), 0.35, 0, 30, bump=0.15, grain=1, worn=(0.62, 0.48, 0.32)); l, b = LEATHER(), BRASS()
    bm = bmesh.new(); rows = []
    for i in range(15):
        t = i / 14; y = -0.01 - 0.205 * t
        w = 0.0165 * (1 - max(t - 0.62, 0) / 0.38 * 0.96) ** 0.8; up = 0.0165 - max(t - 0.75, 0) * 0.02
        rows.append([bm.verts.new((x, y, z)) for x, z in ((-w, 0.0), (up, 0.0024), (up, -0.0024))])
    for p, q in zip(rows, rows[1:]):
        for k in range(3):
            bm.faces.new((p[k], p[(k + 1) % 3], q[(k + 1) % 3], q[k]))
    bm.faces.new(rows[0]); bm.faces.new(rows[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new("bl"); bm.to_mesh(me); bm.free(); o = obj("bl", me, st); o.location = (0, 0, 0.012)
    box((0.056, 0.010, 0.013), b, (0, -0.004, 0.012), bevel=0.003); soft((0.030, 0.112, 0.022), horn, (0, 0.056, 0.012), (0, 0, 0), 0.03, 2, 0.45, 6); box((0.032, 0.010, 0.022), b, (0, 0.114, 0.012), bevel=0.004)
    for y in (0.030, 0.080):
        lathe([(0, 0), (0.0036, 0), (0.0030, 0.0016), (0, 0.0018)], b, 10, (0, y, 0.0225))
    # The sheath beside it.
    soft((0.046, 0.235, 0.014), l, (0.070, -0.075, 0.008), (0, 0, 0.16), 0.03, 5, 0.40, 8); box((0.050, 0.018, 0.017), b, (0.0525, 0.034, 0.009), (0, 0, 0.16), 0.003); lathe([(0, 0), (0.0065, 0.002), (0.0065, 0.008), (0, 0.012)], b, 12, (0.0885, -0.190, 0.008), (math.pi / 2, 0, 0.16))
    rope([(0.042, 0.040, 0.012), (0.038, 0.080, 0.016), (0.062, 0.084, 0.010), (0.062, 0.042, 0.010)], 0.0042, l, 5)


def cigarettes():
    """Two packs of a make that never was, one of them open."""
    def pack_(d, x):
        d.polygon([(x, 74), (x + 40, 150), (x - 40, 150)], fill=(178, 52, 34)); d.polygon([(x + 26, 96), (x + 62, 150), (x + 2, 150)], fill=(206, 84, 52)); d.ellipse([x - 52, 72, x - 26, 98], fill=(220, 170, 70))
        d.rectangle([x - 62, 156, x + 66, 166], fill=(120, 40, 28))
    lab = surface("pack", (0.80, 0.78, 0.72), (0.94, 0.92, 0.86), 0.7, 0, 20, bump=0.05, picture=label("cig", (214, 196, 150), pack_))
    paper = surface("paper", (0.86, 0.84, 0.78), (0.96, 0.95, 0.90), 0.9, 0, 60, bump=0.1); leaf = surface("leaf", (0.42, 0.26, 0.12), (0.64, 0.42, 0.20), 1.0, 0, 260, bump=0.6); foil = surface("foil", (0.60, 0.60, 0.60), (0.84, 0.84, 0.82), 0.25, 0.9, 90, bump=0.5)
    def pack(at, rot, is_open):
        w, d, h = 0.056, 0.024, 0.084
        bm = bmesh.new(); lay = bm.loops.layers.uv.new("UVMap")
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            v.co = Vector((v.co.x * w, v.co.y * d, (v.co.z + 0.5) * h))
        for f in bm.faces:
            f.normal_update()
            for lp in f.loops:
                c = lp.vert.co
                lp[lay].uv = ((0.06 + (c.x / w + 0.5) * 0.38 if f.normal.y < 0 else 0.44 - (c.x / w + 0.5) * 0.38) if abs(f.normal.y) > 0.5 else 0.03, 0.12 + c.z / h * 0.76)
        me = bpy.data.meshes.new("p"); bm.to_mesh(me); bm.free()
        o = [obj("p", me, lab)]
        if is_open:
            o.append(box((w * 0.94, d * 0.90, 0.006), foil, (0, 0, h), bevel=0.002))
            for i, up in ((0, 0.018), (1, 0.030), (2, 0.012)):
                x = -0.018 + i * 0.0095
                o.append(lathe([(0, 0), (0.0040, 0), (0.0040, 0.05), (0, 0.05)], paper, 10, (x, -0.003, h + up - 0.05))); o.append(lathe([(0, 0), (0.0036, 0), (0.0034, 0.0008), (0, 0.0010)], leaf, 10, (x, -0.003, h + up)))
        else:
            o.append(box((0.016, d * 1.02, 0.030), foil, (0, 0, h - 0.014), bevel=0.001))
        bpy.context.view_layer.update()
        M = Matrix.Translation(at) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[0], 4, "X")
        for q in o:
            q.matrix_world = M @ q.matrix_world
    pack((-0.032, 0.052, 0.012), (math.pi / 2 * 0.999, 0, 0.35), False); pack((0.030, 0.020, 0.036), (math.pi / 2 * 0.86, 0, -0.42), True)
    for x, y, a in ((-0.030, -0.052, 0.3), (0.0, -0.062, -0.2)):
        o = lathe([(0, 0), (0.0040, 0), (0.0040, 0.070), (0, 0.070)], paper, 10); q = lathe([(0, 0.070), (0.0036, 0.070), (0.0034, 0.071), (0, 0.0712)], leaf, 10)
        for k in (o, q):
            k.matrix_world = Matrix.Translation((x, y, 0.0042)) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "Y")


def gold():
    """Old coins, running out of a leather purse."""
    g = surface("gold", (0.72, 0.46, 0.11), (0.95, 0.72, 0.26), 0.28, 0.95, 70, bump=0.10, worn=(1.0, 0.88, 0.50)); l = LEATHER()
    soft((0.100, 0.085, 0.066), l, (-0.040, 0.030, 0.030), (0, 0.15, 0.5), 0.14, 3, 0.85, 8); rope([(0.0, 0.004, 0.032), (0.012, -0.004, 0.044), (0.020, 0.018, 0.050), (0.010, 0.040, 0.036), (0.0, 0.030, 0.014)], 0.004, l, 6, True)
    rope([(0.012, 0.030, 0.046), (0.035, 0.055, 0.020), (0.070, 0.060, 0.004), (0.090, 0.040, 0.004)], 0.0020, ROPE(), 5)
    def coin(at, rot):
        o = [lathe([(0, 0), (0.0125, 0), (0.0132, 0.0005), (0.0132, 0.0019), (0.0125, 0.0024), (0.0112, 0.0024), (0.0108, 0.0018), (0, 0.0018)], g, 24, at, rot)]
        for i in range(5):
            a = math.tau * i / 5
            q = lathe([(0, 0), (0.0022, 0), (0.0012, 0.0006), (0, 0.0007)], g, 6, (0.0050 * math.cos(a), 0.0050 * math.sin(a), 0.0018)); bpy.context.view_layer.update(); q.matrix_world = o[0].matrix_world @ q.matrix_world
    for i, (x, y, z, a, b) in enumerate(((0.030, -0.006, 0.0, 0, 0), (0.0312, -0.0045, 0.0025, 0, 0), (0.0295, -0.0055, 0.0050, 0, 0), (0.0305, -0.005, 0.0075, 0.02, 0.02), (0.058, 0.010, 0.0, 0, 0), (0.052, -0.024, 0.0, 0, 0), (0.060, -0.012, 0.003, 0.16, 0.10), (0.018, -0.036, 0.0, 0, 0), (0.026, -0.030, 0.0026, -0.12, 0.05), (0.082, -0.010, 0.0, 0, 0), (0.044, 0.016, 0.004, 0.5, -0.2), (0.012, 0.006, 0.020, 0.7, 0.4), (0.016, 0.018, 0.030, 0.4, 0.7))):
        coin((x, y, z), (a, b, i))


def letter():
    """A page written close, folded twice, and its envelope."""
    im = Image.new("RGB", (512, 256), (226, 210, 172)); d = ImageDraw.Draw(im); r = np.random.default_rng(4)
    for y in range(26, 236, 15):
        x = 486.0; end = 40 + r.random() * 90
        while x > end:
            w = 12 + r.random() * 34; pts = [(x - k * w / 8, y + r.normal() * 3.2) for k in range(9)]
            d.line(pts, fill=(52, 44, 62), width=2)
            if r.random() < 0.5: d.ellipse([x - w / 2, y + 5, x - w / 2 + 3, y + 8], fill=(52, 44, 62))
            x -= w + 8
    d.line([(60, 236), (130, 214), (190, 238), (236, 222)], fill=(150, 40, 30), width=4); d.line([(226, 212), (246, 232)], fill=(150, 40, 30), width=4); d.line([(246, 212), (226, 232)], fill=(150, 40, 30), width=4)
    im.save(f"{TMP}/letter.png")
    page = surface("page", (0.88, 0.86, 0.80), (0.98, 0.97, 0.92), 0.9, 0, 12, bump=0.1, picture=f"{TMP}/letter.png")
    env = surface("env", (0.52, 0.40, 0.25), (0.66, 0.53, 0.35), 0.95, 0, 18, bump=0.2, worn=(0.80, 0.70, 0.52), spots=((0.40, 0.29, 0.17), 10, 0.36)); wax = surface("wax", (0.46, 0.07, 0.05), (0.62, 0.12, 0.08), 0.3, 0, 40, bump=0.1)
    box((0.165, 0.112, 0.003), env, (-0.02, 0.028, 0.002), (0, 0, 0.22), 0.001)
    lathe([(0, 0), (0.0135, 0), (0.0125, 0.003), (0.008, 0.0035), (0, 0.0025)], wax, 14, (-0.068, 0.050, 0.0035))
    bm = bmesh.new(); lay = bm.loops.layers.uv.new("UVMap"); rows = []
    N = 18
    for i in range(N + 1):
        v = i / N; z = 0.012 + 0.016 * abs(((v * 3) % 1) - 0.5) * 2 * (0.7 + 0.3 * math.sin(v * 5))
        rows.append([bm.verts.new((-0.075 + 0.15 * u / 6, -0.105 + 0.195 * v, z + 0.004 * math.sin(u * 1.1 + v * 3))) for u in range(7)])
    for i in range(N):
        for u in range(6):
            f = bm.faces.new((rows[i][u], rows[i][u + 1], rows[i + 1][u + 1], rows[i + 1][u])); f.smooth = True
            for lp, (a, b) in zip(f.loops, ((u, i), (u + 1, i), (u + 1, i + 1), (u, i + 1))):
                lp[lay].uv = (a / 6, b / N)
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=-0.0012)
    me = bpy.data.meshes.new("pg"); bm.to_mesh(me); bm.free(); o = obj("pg", me, page); o.location = (0.020, -0.018, 0.0); o.rotation_euler = (0, 0, -0.16)


def scan(pid, turn=0.0):
    from fetch_props import fetch
    keep = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=fetch(pid))
    for o in set(bpy.data.objects) - keep:
        if o.parent is None:
            o.matrix_world = Matrix.Rotation(turn, 4, "Z") @ o.matrix_world


# ---------------------------------------------------------------- what stands in the houses and has no photograph

WALNUT = lambda: surface("walnut", (0.22, 0.12, 0.06), (0.42, 0.25, 0.13), 0.4, 0.0, 45, bump=0.2, grain=1, worn=(0.58, 0.40, 0.24))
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


SAFE = lambda: surface("safe", (0.17, 0.20, 0.19), (0.25, 0.29, 0.27), 0.5, 0.2, 9, bump=0.10, worn=(0.56, 0.55, 0.50), spots=((0.30, 0.19, 0.12), 13, 0.36))


def strongbox():
    """The army's safe, without its door."""
    m, dark, st = SAFE(), surface("inside", (0.10, 0.11, 0.10), (0.16, 0.17, 0.16), 0.8, 0, 9, bump=0.1), STEEL()
    W, D, H = 0.62, 0.52, 0.74
    for size, at in (((0.045, D, H), (-W / 2 + 0.0225, 0, H / 2 + 0.05)), ((0.045, D, H), (W / 2 - 0.0225, 0, H / 2 + 0.05)), ((W, D, 0.045), (0, 0, H + 0.028)), ((W, D, 0.045), (0, 0, 0.072)), ((W, 0.03, H), (0, D / 2 - 0.015, H / 2 + 0.05))):
        box(size, m, at, bevel=0.007, seg=2)
    box((W - 0.09, D - 0.09, 0.014), dark, (0, 0.01, 0.42), bevel=0.002, seg=1); box((W - 0.09, 0.010, H - 0.08), dark, (0, D / 2 - 0.035, H / 2 + 0.05), bevel=0.001, seg=1)
    box((0.22, 0.16, 0.09), OLIVE(), (-0.12, 0.05, 0.475), (0, 0, 0.1), 0.008); box((0.17, 0.12, 0.020), surface("papers", (0.70, 0.64, 0.50), (0.86, 0.80, 0.66), 0.95, 0, 30, bump=0.3), (0.13, 0.02, 0.44), (0, 0, -0.2), 0.002)
    box((0.30, 0.20, 0.12), WOOD(0), (0.05, 0.04, 0.16), (0, 0, -0.06), 0.005)
    for x in (-W / 2 + 0.06, W / 2 - 0.06):
        for y in (-D / 2 + 0.06, D / 2 - 0.06):
            lathe([(0, 0), (0.030, 0), (0.026, 0.05), (0, 0.05)], st, 12, (x, y, 0))


def strongbox_door():
    """Its hinge is at the origin, on the right as one looks at it."""
    m, st, b = SAFE(), STEEL(), BRASS()
    w, h = 0.55, 0.67
    box((w, 0.050, h), m, (-w / 2, 0, h / 2), bevel=0.008); box((w - 0.10, 0.012, h - 0.10), m, (-w / 2, -0.030, h / 2), bevel=0.005)
    lathe([(0, 0), (0.052, 0), (0.050, 0.008), (0.036, 0.012), (0.034, 0.026), (0, 0.027)], b, 24, (-w * 0.62, -0.034, h * 0.64), (math.pi / 2, 0, 0))
    for i in range(3):
        a = math.tau * i / 3 + 0.4; c = Vector((-w * 0.62, -0.068, h * 0.38))
        lathe([(0, 0), (0.0085, 0), (0.0075, 0.075), (0.013, 0.080), (0.013, 0.094), (0, 0.098)], st, 10, tuple(c), (0, a, 0))
    lathe([(0, 0), (0.017, 0), (0.017, 0.040), (0, 0.042)], st, 14, (-w * 0.62, -0.036, h * 0.38), (math.pi / 2, 0, 0))
    for z in (0.10, h - 0.10):
        lathe([(0, -0.04), (0.016, -0.04), (0.016, 0.04), (0, 0.04)], st, 12, (0.004, -0.018, z))
    box((0.13, 0.004, 0.045), b, (-w * 0.30, -0.037, h * 0.83), bevel=0.001, seg=1)


FURNITURE = {"strongbox__o": (strongbox, 512, 700), "strongbox__a": (strongbox_door, 256, 520), "locker__o": (locker, 512, 900), "locker__a": (lambda: locker_door(1), 256, 260), "locker__b": (lambda: locker_door(-1), 256, 260), "sack_bag": (sack, 256, 620)}

def uniform():
    """Tunic and trousers folded, the helmet on top, the belt round it."""
    cl = surface("tunic", (0.27, 0.29, 0.18), (0.37, 0.39, 0.25), 0.95, 0.0, 16, bump=0.45, weave=110, worn=(0.50, 0.50, 0.35))
    he = surface("helmet", (0.17, 0.20, 0.13), (0.24, 0.27, 0.18), 0.62, 0.1, 40, bump=0.12, worn=(0.36, 0.38, 0.30))
    web = surface("webbing", (0.50, 0.46, 0.32), (0.62, 0.58, 0.42), 0.95, 0.0, 30, bump=0.5, weave=130)
    soft((0.42, 0.32, 0.055), cl, (0, 0, 0.028), (0, 0, 0), 0.06, 1, 0.22, 9); soft((0.40, 0.30, 0.050), cl, (0.006, 0.004, 0.074), (0, 0, 0.03), 0.07, 2, 0.24, 9)
    # Two pockets and the open collar say what it is.
    for x in (-0.115, 0.115):
        box((0.105, 0.085, 0.012), cl, (x, -0.075, 0.104), (0.02, 0, 0.03), 0.004); box((0.110, 0.030, 0.012), cl, (x, -0.045, 0.110), (0.02, 0, 0.03), 0.004)
        lathe([(0, 0), (0.0055, 0), (0.0055, 0.003), (0, 0.004)], BRASS(), 10, (x, -0.053, 0.116))
    lathe([(0.0, 0.150), (0.030, 0.149), (0.064, 0.140), (0.094, 0.120), (0.112, 0.090), (0.121, 0.050), (0.124, 0.018), (0.138, 0.006), (0.140, 0.000), (0.133, 0.001), (0.118, 0.014), (0.112, 0.05), (0.0, 0.10)], he, 28, (0.020, 0.050, 0.098), (0.10, -0.05, 0))
    rope([(-0.11, 0.02, 0.118), (-0.17, -0.03, 0.106), (-0.19, -0.10, 0.100), (-0.12, -0.135, 0.103), (-0.03, -0.125, 0.105)], 0.0065, LEATHER(), 6)
    strap(0, (0.170, 0.066, 0.05), 0.040, web, 0.004).matrix_world = Matrix.Translation((0, -0.01, 0.0)) @ Matrix.Rotation(0, 4, "Z")


def _grenade(at, rot=(0, 0, 0), k=1.0):
    """The one of the game, its head up, standing on the end of its handle."""
    had = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f"{OUT}/grenade.glb")
    bpy.context.view_layer.update()
    new = [o for o in bpy.data.objects if o not in had]
    mine = [o for o in new if o.type == "MESH"]
    pts = [o.matrix_world @ v.co for o in mine for v in o.data.vertices]
    lo = Vector([min(p[i] for p in pts) for i in range(3)]); hi = Vector([max(p[i] for p in pts) for i in range(3)]); d = hi - lo
    long = max(range(3), key=lambda i: d[i])
    end = lambda top: max(max(abs(p[i] - (lo[i] + hi[i]) / 2) for i in range(3) if i != long) for p in pts if (p[long] > hi[long] - d[long] * 0.3) == top)
    up = {0: Matrix.Rotation(-math.pi / 2, 4, "Y"), 1: Matrix.Rotation(math.pi / 2, 4, "X"), 2: Matrix.Identity(4)}[long]
    if end(True) < end(False):
        up = Matrix.Rotation(math.pi, 4, "X") @ up
    base = up @ Matrix.Translation(-(lo + hi) / 2)
    m = Matrix.Translation(at) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X") @ Matrix.Scale(k, 4) @ Matrix.Translation((0, 0, d[long] / 2)) @ base
    for o in mine:
        w = m @ o.matrix_world; o.parent = None; o.matrix_world = w
    for o in new:
        if o not in mine:
            bpy.data.objects.remove(o)
    print("GRENADE", [round(x, 2) for x in d], long)


def _wire():
    return surface("wire", (0.42, 0.40, 0.36), (0.66, 0.63, 0.56), 0.5, 0.5, 40, bump=0.1, spots=((0.42, 0.26, 0.16), 30, 0.38))


def tripwire():
    """A grenade tied to a peg and a coil of wire."""
    w = WOOD(1)
    o = lathe([(0, -0.15), (0.004, -0.148), (0.0125, -0.105), (0.0135, 0.12), (0.0115, 0.135), (0, 0.136)], w, 9); o.matrix_world = Matrix.Translation((-0.045, 0.02, 0.0135)) @ Matrix.Rotation(math.pi / 2, 4, "X") @ Matrix.Rotation(0.2, 4, "Y")
    _grenade((-0.040, -0.16, 0.052), (-math.pi / 2, 0, 0.05), 0.95)
    for y in (-0.030, -0.062):
        rope([(-0.045 + 0.040 * math.cos(t), y, 0.034 + 0.036 * math.sin(t)) for t in [math.tau * i / 9 for i in range(9)]], 0.0034, ROPE(), 5, True)
    m = _wire()
    for i in range(9):
        r = 0.058 + 0.007 * math.sin(i * 2.1)
        rope([(0.085 + 0.004 * math.sin(i * 1.7) + r * math.cos(math.tau * k / 14), -0.005 + 0.004 * math.cos(i * 2.3) + r * math.sin(math.tau * k / 14), 0.004 + i * 0.0032 + 0.002 * math.sin(k * 1.9 + i)) for k in range(14)], 0.0017, m, 4, True)
    rope([(0.03, -0.02, 0.034), (0.0, 0.03, 0.06), (-0.02, 0.07, 0.085), (-0.038, 0.09, 0.090)], 0.0016, m, 5)


def trap_wire():
    """As it stands in the ground: 2.2 m of wire a hand above the earth between two pegs, the grenade tied to one."""
    w, m = WOOD(1), _wire()
    for x in (-1.1, 1.1):
        lathe([(0, -0.10), (0.012, -0.06), (0.017, 0.0), (0.016, 0.27), (0.013, 0.285), (0, 0.286)], w, 7, (x, 0, 0), (0, 0.10 * (1 if x > 0 else -1), 0))
    rope([(-1.1, 0, 0.20), (-0.5, 0.004, 0.188), (0, 0, 0.184), (0.5, -0.004, 0.188), (1.08, 0, 0.20)], 0.0032, m, 4)
    _grenade((1.050, 0, 0.0), (0, 0, 0), 1.0)
    for z in (0.10, 0.15):
        rope([(1.075 + 0.052 * math.cos(t), 0.044 * math.sin(t), z) for t in [math.tau * i / 8 for i in range(8)]], 0.0045, ROPE(), 5, True)


def _lid():
    return surface("lid", (0.30, 0.31, 0.22), (0.40, 0.41, 0.29), 0.7, 0.2, 30, bump=0.2, worn=(0.54, 0.52, 0.42), spots=((0.40, 0.25, 0.15), 18, 0.36))


def road_mine():
    """The charge in a flat tin: a lid that gives under a wheel, and a rope to carry it by."""
    t = _lid()
    lathe([(0, 0), (0.150, 0), (0.156, 0.006), (0.156, 0.060), (0.150, 0.066), (0, 0.066)], t, 32)
    for z in (0.018, 0.046):
        lathe([(0.1562, z - 0.004), (0.1595, z), (0.1562, z + 0.004)], t, 32)
    lathe([(0.118, 0.064), (0.118, 0.080), (0.112, 0.086), (0.070, 0.089), (0.066, 0.084), (0.040, 0.084), (0.036, 0.092), (0, 0.093)], t, 28)
    lathe([(0, 0.092), (0.014, 0.092), (0.014, 0.100), (0.010, 0.103), (0, 0.103)], BRASS(), 12)
    for i in range(6):
        a = math.tau * i / 6
        lathe([(0, 0.064), (0.006, 0.064), (0.005, 0.069), (0, 0.070)], STEEL(), 8, (0.137 * math.cos(a), 0.137 * math.sin(a), 0))
    rope([(-0.158, -0.05, 0.035), (-0.200, -0.06, 0.030), (-0.215, 0.0, 0.018), (-0.200, 0.06, 0.030), (-0.158, 0.05, 0.035)], 0.007, ROPE(), 6)
    box((0.12, 0.05, 0.001), surface("mark", (0.60, 0.20, 0.14), (0.70, 0.26, 0.18), 0.8, 0, 40, worn=(0.40, 0.41, 0.29)), (0, -0.092, 0.0665), (0, 0, 0), 0.0003, 1)


def trap_mine():
    """Under the road: loose earth, and the middle of the lid if one knows where to look."""
    e = surface("earth", (0.20, 0.14, 0.09), (0.34, 0.25, 0.17), 1.0, 0, 22, bump=1.0, worn=(0.46, 0.36, 0.26), spots=((0.16, 0.11, 0.07), 20, 0.4))
    soft((0.92, 0.80, 0.10), e, (0, 0, -0.012), (0, 0, 0.3), 0.30, 3, 0.95, 9)
    lathe([(0.118, 0.020), (0.118, 0.040), (0.112, 0.046), (0.070, 0.049), (0.066, 0.044), (0.040, 0.044), (0.036, 0.052), (0, 0.053)], _lid(), 24)
    for i in range(7):
        a = i * 2.4; soft((0.09, 0.07, 0.05), e, (0.30 * math.cos(a) + 0.06 * math.sin(i), 0.26 * math.sin(a), 0.028), (0, 0, a), 0.3, i, 0.7, 3)


def binoculars():
    bl = surface("lacquer", (0.05, 0.05, 0.055), (0.10, 0.10, 0.105), 0.4, 0.2, 40, bump=0.08, edge=((0.55, 0.45, 0.26), 0.0022))
    sk = surface("grainy", (0.055, 0.050, 0.048), (0.11, 0.10, 0.095), 0.85, 0, 140, bump=1.0, worn=(0.24, 0.20, 0.17))
    gl = surface("lens", (0.10, 0.16, 0.24), (0.24, 0.34, 0.46), 0.08, 0.3, 9, bump=0.0)
    for s in (-1, 1):
        x = s * 0.040
        o = lathe([(0, 0.0), (0.0300, 0.0), (0.0310, 0.004), (0.0310, 0.016), (0.0285, 0.020), (0.0255, 0.060), (0.0245, 0.072), (0, 0.072)], bl, 24); o.matrix_world = Matrix.Translation((x * 1.12, -0.012, 0.034)) @ Matrix.Rotation(math.pi / 2, 4, "X")
        o = lathe([(0, 0.0725), (0.0215, 0.0725), (0.0225, 0.0735), (0, 0.0765)], gl, 20); o.matrix_world = Matrix.Translation((x * 1.12, -0.012, 0.034)) @ Matrix.Rotation(math.pi / 2, 4, "X")
        lathe([(0.0225, 0), (0.0262, 0.0), (0.0262, 0.004), (0.0225, 0.004)], bl, 24, (x * 1.12, -0.084, 0.034), (math.pi / 2, 0, 0))
        plate([(-0.012, 0.004), (0.044, 0.006), (0.050, 0.014), (0.050, 0.054), (0.044, 0.062), (-0.012, 0.064)], 0.046, sk, 0.008, 3, x * 1.02)
        o = lathe([(0, 0), (0.0130, 0), (0.0130, 0.022), (0.0175, 0.026), (0.0180, 0.034), (0.0140, 0.036), (0, 0.034)], bl, 18); o.matrix_world = Matrix.Translation((x * 0.82, 0.048, 0.040)) @ Matrix.Rotation(-math.pi / 2, 4, "X")
    along([(0, -0.012), (0.0070, -0.012), (0.0070, 0.048), (0.0110, 0.050), (0.0110, 0.062), (0, 0.063)], bl, 14, 0, 0.040); box((0.050, 0.010, 0.006), bl, (0, 0.040, 0.058), bevel=0.002); box((0.050, 0.010, 0.006), bl, (0, -0.004, 0.058), bevel=0.002)
    rope([(-0.066, 0.030, 0.045), (-0.100, 0.060, 0.010), (-0.080, 0.125, 0.006), (0.0, 0.150, 0.005), (0.095, 0.130, 0.006), (0.125, 0.060, 0.006), (0.100, 0.0, 0.008), (0.066, 0.030, 0.045)], 0.0042, LEATHER(), 6)


def _leg(meat, bone, fat, at=(0, 0, 0), rot=(0, 0, 0), k=1.0, seed=1.0):
    """A joint with its bone sticking out, lying along y."""
    prof = [(0, -0.088), (0.020, -0.087), (0.040, -0.076), (0.052, -0.052), (0.054, -0.022), (0.045, 0.010), (0.031, 0.040), (0.021, 0.062), (0.017, 0.074), (0.010, 0.077), (0, 0.077)]
    turn = Matrix.Translation(at) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[0], 4, "X") @ Matrix.Rotation(-math.pi / 2, 4, "X") @ Matrix.Scale(k, 4)
    o = lathe(prof, meat, 20)
    for v in o.data.vertices:
        v.co += v.co.normalized() * noise.noise(v.co * 24 + Vector((seed, 0, 0))) * 0.008
        v.co.x *= 1.12
    o.matrix_world = turn
    b = lathe([(0, 0.066), (0.0075, 0.066), (0.0070, 0.104), (0.0105, 0.110), (0.0120, 0.117), (0.0085, 0.123), (0, 0.121)], bone, 12)
    b.matrix_world = turn
    if fat:
        f = rope([(0.030 * math.sin(i * 0.5), 0.030 + 0.012 * math.cos(i * 0.9), -0.075 + i * 0.016) for i in range(8)], 0.0065, fat, 6)
        f.matrix_world = turn
    return o


def _cloth(m, size=0.24, seed=3.0):
    bm = bmesh.new()
    n = 18
    g = [[bm.verts.new(((i / n - 0.5) * size, (j / n - 0.5) * size, 0.004 + abs(noise.noise(Vector((i * 0.33, j * 0.33, seed)))) * 0.020 * (0.35 + max(abs(i / n - 0.5), abs(j / n - 0.5)) * 1.7))) for j in range(n + 1)] for i in range(n + 1)]
    for i in range(n):
        for j in range(n):
            bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1])).smooth = True
    me = bpy.data.meshes.new("cl"); bm.to_mesh(me); bm.free()
    return obj("cl", me, m)


def meat_raw():
    red = surface("raw", (0.42, 0.07, 0.06), (0.66, 0.17, 0.14), 0.35, 0, 26, bump=0.35, grain=2, spots=((0.80, 0.56, 0.48), 16, 0.36))
    bone = surface("bone", (0.72, 0.64, 0.50), (0.90, 0.84, 0.72), 0.5, 0, 40, bump=0.1)
    fat = surface("fat", (0.80, 0.66, 0.54), (0.92, 0.82, 0.70), 0.4, 0, 30, bump=0.2)
    _cloth(surface("linen", (0.62, 0.57, 0.46), (0.76, 0.71, 0.60), 0.95, 0, 14, bump=0.3, weave=140))
    _leg(red, bone, fat, (-0.022, -0.005, 0.058), (0.05, 0, 0.45), 1.0, 1)
    _leg(red, bone, fat, (0.050, -0.030, 0.050), (0.0, 0, -0.35), 0.82, 6)


def bait():
    """A shoulder of boar with the skin still on it."""
    red = surface("raw", (0.30, 0.045, 0.045), (0.52, 0.11, 0.10), 0.35, 0, 26, bump=0.35, grain=2, spots=((0.72, 0.50, 0.42), 16, 0.34))
    hide = surface("hide", (0.055, 0.042, 0.035), (0.17, 0.13, 0.10), 0.95, 0, 120, bump=1.0, grain=1)
    bone = surface("bone", (0.72, 0.64, 0.50), (0.90, 0.84, 0.72), 0.5, 0, 40, bump=0.1)
    _leg(red, bone, None, (0, 0, 0.060), (0.03, 0, 0.5), 1.25, 4)
    soft((0.150, 0.200, 0.040), hide, (0.008, 0.012, 0.094), (0.05, 0.10, 0.5), 0.25, 2, 0.85, 6)
    rope([(-0.085, 0.02, 0.04), (-0.05, 0.02, 0.122), (0.03, 0.0, 0.128), (0.09, -0.02, 0.05), (0.03, -0.01, 0.002), (-0.05, 0.01, 0.002), (-0.085, 0.02, 0.04)], 0.0045, ROPE(), 6)


def roast():
    brown = surface("roast", (0.20, 0.09, 0.035), (0.52, 0.26, 0.10), 0.30, 0, 22, bump=0.6, spots=((0.09, 0.035, 0.015), 15, 0.42), worn=(0.68, 0.38, 0.16))
    bone = surface("bone", (0.62, 0.50, 0.34), (0.84, 0.74, 0.56), 0.5, 0, 40, bump=0.1)
    w = WOOD(0)
    # A board with the marks of many knives.
    box((0.27, 0.19, 0.014), w, (0, 0, 0.007), bevel=0.005)
    _leg(brown, bone, None, (-0.040, 0.0, 0.066), (0.05, 0, 0.55), 1.0, 2)
    _leg(brown, bone, None, (0.046, -0.022, 0.060), (0.0, 0, -0.25), 0.84, 9)
    leaf = surface("mint", (0.12, 0.26, 0.07), (0.28, 0.46, 0.14), 0.7, 0, 60, bump=0.3)
    for i in range(7):
        a = i * 2.4
        soft((0.030, 0.017, 0.004), leaf, (0.085 + 0.016 * math.cos(a), 0.052 + 0.016 * math.sin(a), 0.018 + 0.003 * (i % 3)), (0.3 * math.sin(a), 0.3, a), 0.1, i, 0.9, 3)


def _fish(skin, belly, fin, eye, at, rot, k=1.0):
    """Lies on its side along y, the head forward."""
    turn = Matrix.Translation(at) @ Matrix.Rotation(rot, 4, "Z") @ Matrix.Scale(k, 4)
    out = []
    prof = [(0.0, 0.115), (0.010, 0.108), (0.021, 0.090), (0.029, 0.062), (0.032, 0.030), (0.029, -0.004), (0.022, -0.040), (0.013, -0.072), (0.0075, -0.092), (0.0, -0.094)]
    bm = bmesh.new()
    n = 18
    rows = []
    for r, y in prof:
        rows.append([bm.verts.new((math.cos(math.tau * i / n) * r, y, 0.016 + math.sin(math.tau * i / n) * r * 0.46)) for i in range(n)] if r > 0 else [bm.verts.new((0, y, 0.016))])
    for a, b in zip(rows, rows[1:]):
        for i in range(n):
            j = (i + 1) % n
            q = list(dict.fromkeys([a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]))
            f = bm.faces.new(q); f.smooth = True
            # The belly is the side towards +x.
            f.material_index = 1 if sum(v.co.x for v in q) / len(q) > max(v.co.x for v in rows[4]) * 0.42 else 0
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new("f"); bm.to_mesh(me); bm.free()
    me.materials.append(skin); me.materials.append(belly)
    out.append(obj("f", me))
    out.append(plate_flat([(0.0, -0.084), (0.034, -0.132), (0.012, -0.120), (0.0, -0.112), (-0.012, -0.120), (-0.034, -0.132)], 0.004, fin, 0.016))
    out.append(plate_flat([(-0.026, 0.045), (-0.044, 0.018), (-0.036, -0.010), (-0.022, -0.022)], 0.003, fin, 0.016))
    out.append(plate_flat([(0.012, 0.050), (0.034, 0.026), (0.020, 0.020)], 0.003, fin, 0.032))
    out.append(lathe([(0, 0), (0.0052, 0), (0.0040, 0.0022), (0, 0.003)], eye, 10, (-0.004, 0.092, 0.0245)))
    for o in out:
        o.matrix_world = turn @ o.matrix_world
    return out


def plate_flat(pts, thick, m, z):
    bm = bmesh.new()
    a = [bm.verts.new((x, y, z - thick / 2)) for x, y in pts]
    b = [bm.verts.new((x, y, z + thick / 2)) for x, y in pts]
    bm.faces.new(a[::-1]); bm.faces.new(b)
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new("p"); bm.to_mesh(me); bm.free()
    return obj("p", me, m)


def fish_raw():
    back = surface("scales", (0.17, 0.25, 0.30), (0.36, 0.46, 0.50), 0.28, 0.35, 26, bump=0.35, weave=120)
    belly = surface("belly", (0.70, 0.73, 0.70), (0.88, 0.89, 0.85), 0.28, 0.35, 26, bump=0.2, weave=120)
    fin = surface("fin", (0.30, 0.28, 0.24), (0.52, 0.47, 0.38), 0.5, 0, 60, bump=0.3, grain=1)
    eye = surface("eye", (0.02, 0.02, 0.02), (0.06, 0.05, 0.04), 0.15, 0, 10, bump=0)
    for at, rot, k in (((-0.052, 0.004, 0), 0.10, 1.0), ((0.008, -0.004, 0.003), -0.04, 1.08), ((0.066, 0.010, 0), -0.16, 0.92)):
        _fish(back, belly, fin, eye, at, rot, k)
    # The string they hang on.
    rope([(-0.066, 0.106, 0.030), (-0.030, 0.150, 0.010), (0.012, 0.116, 0.036), (0.052, 0.150, 0.010), (0.080, 0.104, 0.030), (0.112, 0.150, 0.005), (0.080, 0.185, 0.005)], 0.0030, ROPE(), 6)


def fish_grilled():
    skin = surface("charred", (0.22, 0.12, 0.05), (0.62, 0.38, 0.15), 0.42, 0, 24, bump=0.6, stripes=((0.05, 0.025, 0.012), 14, 1), weave=110)
    gold_ = surface("crisp", (0.58, 0.36, 0.14), (0.82, 0.60, 0.29), 0.42, 0, 24, bump=0.5, stripes=((0.07, 0.035, 0.015), 14, 1))
    fin = surface("burnt", (0.05, 0.03, 0.02), (0.20, 0.11, 0.05), 0.7, 0, 60, bump=0.3)
    eye = surface("white", (0.70, 0.66, 0.56), (0.84, 0.80, 0.70), 0.5, 0, 10, bump=0)
    tin = surface("plate", (0.55, 0.56, 0.55), (0.72, 0.73, 0.71), 0.36, 0.7, 30, bump=0.08, spots=((0.34, 0.33, 0.31), 24, 0.36))
    lathe([(0, 0.006), (0.105, 0.006), (0.122, 0.014), (0.140, 0.019), (0.143, 0.016), (0.126, 0.009), (0.108, 0.0), (0, 0.0)], tin, 34)
    for at, rot, k in (((-0.034, 0.004, 0.006), 0.42, 0.96), ((0.036, -0.004, 0.006), 0.34, 1.0)):
        _fish(skin, gold_, fin, eye, at, rot, k)
    lemon = surface("lemon", (0.86, 0.70, 0.16), (0.95, 0.84, 0.34), 0.4, 0, 60, bump=0.3)
    lathe([(0, 0), (0.020, 0), (0.0205, 0.006), (0.015, 0.016), (0, 0.021)], lemon, 16, (0.082, 0.066, 0.012), (0.3, 0, 0))


def soup():
    tin = surface("pot", (0.13, 0.13, 0.13), (0.34, 0.33, 0.31), 0.55, 0.55, 26, bump=0.2, spots=((0.05, 0.05, 0.05), 12, 0.50), worn=(0.62, 0.61, 0.58))
    broth = surface("broth", (0.46, 0.20, 0.06), (0.66, 0.35, 0.12), 0.18, 0, 14, bump=0.2)
    meat = surface("bits", (0.26, 0.13, 0.07), (0.44, 0.24, 0.13), 0.5, 0, 50, bump=0.4)
    root = surface("carrot", (0.80, 0.36, 0.08), (0.92, 0.52, 0.16), 0.4, 0, 50, bump=0.2)
    leaf = surface("mint", (0.12, 0.28, 0.07), (0.30, 0.48, 0.14), 0.6, 0, 60, bump=0.3)
    lathe([(0, 0.004), (0.074, 0.004), (0.082, 0.010), (0.086, 0.030), (0.087, 0.098), (0.092, 0.101), (0.092, 0.105), (0.084, 0.105), (0.083, 0.030), (0.074, 0.012), (0, 0.012)], tin, 32)
    lathe([(0, 0.0765), (0.050, 0.076), (0.0835, 0.0745)], broth, 26)
    r = np.random.default_rng(8)
    for i in range(15):
        a, q = i * 2.39996, 0.066 * math.sqrt((i + 0.5) / 15)
        m = (meat, root, meat, leaf)[i % 4]
        size = (0.024, 0.019, 0.015) if m is not leaf else (0.024, 0.013, 0.003)
        soft([x * r.uniform(0.8, 1.2) for x in size], m, (math.cos(a) * q, math.sin(a) * q, 0.079), (r.uniform(-0.3, 0.3), r.uniform(-0.3, 0.3), r.uniform(0, 6)), 0.2, i, 0.7, 3)
    # The wire it hangs on over the fire, laid to one side.
    rope([(-0.092, 0, 0.096), (-0.108, -0.030, 0.108), (-0.080, -0.105, 0.120), (0.0, -0.140, 0.124), (0.080, -0.105, 0.120), (0.108, -0.030, 0.108), (0.092, 0, 0.096)], 0.0034, STEEL(), 6)



THINGS = {
    # name: (how to make it, texture side, most triangles, turn on the picture, height of the eye)
    "bread": (bread, 256, 1500, 0.4, 0.55), "can": (can, 512, 1500, 0.0, 0.42), "dates": (dates, 256, 2600, 0.0, 0.75), "flask": (lambda: canteen(OLIVE(), True), 256, 1400, 0.35, 0.30),
    "flask_empty": (lambda: canteen(None, False), 256, 1400, 0.2, 0.55), "rags": (rags, 256, 1600, 0.5, 0.55), "rounds": (rounds, 256, 2200, 0.35, 0.65), "rounds_smg": (rounds_smg, 256, 2600, 0.35, 0.60),
    "wood": (wood, 256, 900, 0.85, 0.45), "scrap": (scrap, 512, 2400, 0.2, 0.70), "charge": (charge, 256, 1600, 0.65, 0.55), "tent": (tent, 256, 1600, 0.9, 0.42), "coat": (coat, 512, 1900, 0.35, 0.62), "big_bag": (big_bag, 512, 2600, 0.45, 0.22),
    "keys": (keys, 256, 1500, 0.3, 0.75), "crowbar": (crowbar, 256, 700, 0.5, 0.45), "gun_parts": (gun_parts, 256, 1900, 0.2, 0.70), "coat_thick": (coat_thick, 512, 2100, 0.35, 0.60), "boots": (boots, 512, 2600, -0.75, 0.30),
    "knife": (blade, 256, 1200, 0.9, 0.80), "cigarettes": (cigarettes, 256, 1100, 0.25, 0.62), "gold": (gold, 256, 2200, 0.2, 0.60), "letter": (letter, 256, 700, 0.15, 0.95),
    "uniform": (uniform, 512, 2600, 0.30, 0.45), "tripwire": (tripwire, 256, 2400, 0.35, 0.60), "road_mine": (road_mine, 256, 1700, 0.35, 0.55), "binoculars": (binoculars, 512, 2800, 0.45, 0.60),
    "bait": (bait, 256, 1500, 0.35, 0.60), "meat_raw": (meat_raw, 256, 1500, 0.25, 0.70), "roast": (roast, 256, 1700, 0.25, 0.65), "fish_raw": (fish_raw, 256, 1700, 0.35, 0.95), "fish_grilled": (fish_grilled, 256, 1700, 0.25, 0.80), "soup": (soup, 256, 1800, 0.3, 0.62),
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


def plate(points, wide, m, bevel=0.003, seg=2, x=0.0):
    """An outline seen from the side, (forward, up), as thick as `wide`."""
    bm = bmesh.new()
    a = [bm.verts.new((x - wide / 2, y, z)) for y, z in points]; b = [bm.verts.new((x + wide / 2, y, z)) for y, z in points]
    bm.faces.new(a); bm.faces.new(b)
    for i in range(len(a)):
        j = (i + 1) % len(a); bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new("pl"); bm.to_mesh(me); bm.free(); o = obj("pl", me, m)
    bpy.context.view_layer.objects.active = o
    v = o.modifiers.new("b", "BEVEL"); v.width = bevel; v.segments = seg; v.limit_method = "ANGLE"; v.angle_limit = 0.9
    bpy.ops.object.modifier_apply(modifier="b")
    for p in o.data.polygons:
        p.use_smooth = seg > 1
    return o


def along(profile, m, n=16, x=0.0, z=0.0):
    """Turned round a line that runs forward: (radius, how far forward)."""
    return lathe([(r, -y) for r, y in profile], m, n, (x, 0, z), (math.pi / 2, 0, 0))


def _gun_stuff():
    st = surface("gunmetal", (0.13, 0.14, 0.16), (0.21, 0.22, 0.24), 0.32, 0.75, 38, bump=0.08, edge=((0.62, 0.62, 0.60), 0.0030), spots=((0.26, 0.19, 0.14), 30, 0.31))
    dk = surface("gundark", (0.06, 0.065, 0.07), (0.12, 0.12, 0.13), 0.45, 0.6, 38, bump=0.08, edge=((0.48, 0.48, 0.47), 0.0025))
    wo = surface("stock", (0.20, 0.11, 0.055), (0.42, 0.25, 0.13), 0.38, 0.0, 42, bump=0.2, grain=1, edge=((0.62, 0.44, 0.27), 0.0040))
    return st, dk, wo


def pistol():
    """An old service revolver."""
    st, dk, wo = _gun_stuff()
    along([(0, 0.096), (0.0112, 0.096), (0.0098, 0.112), (0.0088, 0.222), (0.0098, 0.226), (0.0098, 0.236), (0.0062, 0.237), (0.0055, 0.225), (0, 0.225)], st, 16, 0, 0.045)
    along([(0, 0.096), (0.0052, 0.096), (0.0052, 0.170), (0.0036, 0.174), (0, 0.175)], dk, 10, 0, 0.0305)
    plate([(0.120, 0.0525), (0.234, 0.0525), (0.234, 0.0560), (0.120, 0.0575)], 0.0052, st, 0.0008, 1); plate([(0.212, 0.055), (0.230, 0.055), (0.229, 0.0675), (0.226, 0.0675)], 0.0028, dk, 0.0005, 1)
    # The frame, and the drum with its six flutes.
    plate([(0.100, 0.058), (0.030, 0.0605), (-0.008, 0.0600), (-0.020, 0.052), (-0.026, 0.036), (-0.020, 0.012), (-0.004, 0.0045), (0.052, 0.0045), (0.092, 0.0110), (0.100, 0.020)], 0.0190, st, 0.0030)
    bm = bmesh.new(); N = 48; rows = []
    for y, deep in ((0.0350, 0.0), (0.0362, 0.0), (0.0480, 0.0), (0.0530, 1.0), (0.0790, 1.0), (0.0802, 1.0)):
        ring = []
        for i in range(N):
            t = math.tau * i / N; q = max(math.cos(6 * t) - 0.30, 0) / 0.70
            r = (0.0206 if y not in (0.0350, 0.0802) else 0.0196) - 0.0046 * deep * q ** 0.7
            ring.append(bm.verts.new((r * math.cos(t), y, 0.0335 + r * math.sin(t))))
        rows.append(ring)
    for p, q in zip(rows, rows[1:]):
        for i in range(N):
            bm.faces.new((p[i], p[(i + 1) % N], q[(i + 1) % N], q[i])).smooth = True
    bm.faces.new(rows[0]); bm.faces.new(rows[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new("drum"); bm.to_mesh(me); bm.free(); obj("drum", me, dk)
    plate([(-0.012, 0.050), (-0.020, 0.064), (-0.031, 0.073), (-0.036, 0.071), (-0.029, 0.060), (-0.027, 0.046)], 0.0070, st, 0.0012, 1)
    rope([(0, 0.056, 0.006), (0, 0.052, -0.013), (0, 0.030, -0.021), (0, 0.006, -0.018), (0, -0.004, 0.006)], 0.0026, st, 6); rope([(0, 0.026, 0.008), (0, 0.030, -0.004), (0, 0.022, -0.015)], 0.0024, dk, 6)
    plate([(-0.012, 0.030), (-0.024, 0.042), (-0.034, 0.030), (-0.040, 0.004), (-0.054, -0.040), (-0.066, -0.076), (-0.060, -0.086), (-0.036, -0.086), (-0.026, -0.076), (-0.020, -0.046), (-0.008, -0.010), (-0.002, 0.006)], 0.0280, wo, 0.0085, 3)
    lathe([(0, 0), (0.0042, 0), (0.0036, 0.0012), (0, 0.0014)], st, 10, (0.0138, -0.032, -0.028), (0, math.pi / 2, 0)); lathe([(0, 0), (0.0042, 0), (0.0036, 0.0012), (0, 0.0014)], st, 10, (-0.0138, -0.032, -0.028), (0, -math.pi / 2, 0))
    rope([(0.004, -0.050, -0.092), (0.0, -0.053, -0.100), (-0.004, -0.050, -0.092)], 0.0016, st, 5)


def smg():
    """A plain gun of tubes and pressed plates, its magazine before the trigger, its stock of wire."""
    st, dk, wo = _gun_stuff()
    along([(0, -0.078), (0.0165, -0.078), (0.0195, -0.070), (0.0195, 0.188), (0.0, 0.188)], st, 18, 0, 0.040); along([(0, -0.092), (0.012, -0.092), (0.014, -0.078), (0, -0.078)], dk, 14, 0, 0.040)
    along([(0, 0.186), (0.0205, 0.186), (0.0205, 0.202), (0.0170, 0.204), (0.0170, 0.330), (0.0185, 0.332), (0.0185, 0.344), (0.0125, 0.346), (0, 0.346)], st, 18, 0, 0.040); along([(0, 0.34), (0.0088, 0.34), (0.0088, 0.396), (0.0105, 0.398), (0.0105, 0.410), (0.0052, 0.411), (0, 0.404)], dk, 14, 0, 0.040)
    hole = surface("hole", (0.01, 0.01, 0.01), (0.02, 0.02, 0.02), 1.0)
    for k in range(6):
        a = math.tau * (k + 0.5) / 6
        for y in (0.222, 0.252, 0.282, 0.312):
            lathe([(0, 0), (0.0056, 0), (0.0052, 0.0006), (0, 0.0007)], hole, 10, (0.0168 * math.sin(a), y, 0.040 + 0.0168 * math.cos(a)), (0, a, 0))
    plate([(0.186, 0.030), (0.186, 0.002), (0.176, -0.028), (0.118, -0.028), (0.114, 0.002), (0.030, 0.004), (-0.055, 0.006), (-0.060, 0.030)], 0.0270, st, 0.0035)
    plate([(0.172, -0.020), (0.176, -0.150), (0.174, -0.176), (0.128, -0.172), (0.126, -0.150), (0.124, -0.020)], 0.0215, dk, 0.0030)
    for y in (0.138, 0.150, 0.162):
        plate([(y - 0.0022, -0.036), (y - 0.0010, -0.158), (y + 0.0034, -0.158), (y + 0.0022, -0.036)], 0.0235, dk, 0.0008, 1)
    plate([(0.178, -0.174), (0.178, -0.182), (0.124, -0.178), (0.124, -0.170)], 0.0245, st, 0.0015, 1)
    plate([(0.002, 0.008), (-0.006, -0.020), (-0.026, -0.078), (-0.034, -0.090), (-0.058, -0.086), (-0.062, -0.074), (-0.046, -0.028), (-0.040, 0.008)], 0.0250, wo, 0.0070, 3)
    rope([(0, -0.004, -0.014), (0, 0.004, -0.028), (0, 0.030, -0.029), (0, 0.050, -0.022), (0, 0.056, 0.004)], 0.0026, st, 6); rope([(0, 0.024, 0.006), (0, 0.030, -0.006), (0, 0.022, -0.018)], 0.0024, dk, 6)
    box((0.026, 0.010, 0.009), st, (0.026, 0.095, 0.048), bevel=0.002); lathe([(0, 0), (0.0062, 0), (0.0062, 0.012), (0, 0.014)], dk, 10, (0.034, 0.095, 0.048), (0, math.pi / 2, 0))
    plate([(0.324, 0.056), (0.340, 0.056), (0.338, 0.074), (0.332, 0.074)], 0.0030, dk, 0.0005, 1); plate([(-0.052, 0.056), (-0.030, 0.056), (-0.034, 0.072), (-0.046, 0.072)], 0.0140, dk, 0.0012, 1); box((0.004, 0.02, 0.006), hole, (0, -0.040, 0.0715), bevel=0.0004, seg=1)
    for x in (-0.0155, 0.0155):
        rope([(x, -0.050, 0.050), (x, -0.15, 0.046), (x, -0.262, 0.038), (x, -0.276, 0.024), (x, -0.281, -0.030), (x * 0.9, -0.284, -0.062), (0, -0.285, -0.067)], 0.0043, st, 8)
    rope([(-0.0155, -0.279, -0.010), (0, -0.2795, -0.010), (0.0155, -0.279, -0.010)], 0.0034, st, 6); rope([(0.022, 0.176, 0.034), (0.030, 0.186, 0.030), (0.028, 0.198, 0.034), (0.021, 0.194, 0.038)], 0.0016, st, 5)


def lmg():
    """A light machine gun with a curved magazine on top and its legs folded forward."""
    st, dk, wo = _gun_stuff()
    along([(0, 0.28), (0.0195, 0.28), (0.0195, 0.315), (0.0150, 0.320), (0.0125, 0.55), (0.0105, 0.745), (0, 0.745)], dk, 18, 0, 0.045)
    along([(0, 0.742), (0.0120, 0.742), (0.0130, 0.752), (0.0215, 0.838), (0.0215, 0.846), (0.0160, 0.846), (0.0070, 0.790), (0, 0.790)], st, 18, 0, 0.045)
    for y in (0.34, 0.375, 0.41, 0.445):
        along([(0, y), (0.0190, y), (0.0190, y + 0.008), (0, y + 0.008)], dk, 18, 0, 0.045)
    along([(0, 0.27), (0.0085, 0.27), (0.0085, 0.600), (0.0105, 0.604), (0.0105, 0.640), (0, 0.642)], st, 12, 0, 0.012); box((0.020, 0.024, 0.046), st, (0, 0.622, 0.030), bevel=0.004)
    plate([(0.300, 0.062), (0.110, 0.070), (-0.060, 0.066), (-0.110, 0.052), (-0.110, 0.004), (-0.020, -0.004), (0.180, -0.004), (0.300, 0.006)], 0.0420, st, 0.0050); box((0.0445, 0.10, 0.020), dk, (0, 0.08, 0.030), bevel=0.003)
    # The magazine bends forward.
    c = lambda t, r: (0.392 - r * math.cos(t), 0.066 + r * math.sin(t))
    ts = [i * 0.62 / 9 for i in range(10)]
    plate([c(t, 0.232) for t in ts] + [c(t, 0.164) for t in reversed(ts)], 0.0270, dk, 0.0035)
    for r in (0.180, 0.198, 0.216):
        plate([c(t, r + 0.003) for t in ts[1:-1]] + [c(t, r - 0.003) for t in reversed(ts[1:-1])], 0.0290, dk, 0.0008, 1)
    plate([(0.232, 0.060), (0.232, 0.076), (0.152, 0.076), (0.152, 0.060)], 0.0330, st, 0.0025)
    # Wood: the stock, the grip, the handle one carries it by.
    plate([(-0.106, 0.050), (-0.180, 0.036), (-0.330, 0.044), (-0.344, 0.038), (-0.344, -0.062), (-0.330, -0.068), (-0.250, -0.040), (-0.180, -0.012), (-0.106, 0.002)], 0.0400, wo, 0.0100, 3); plate([(-0.342, 0.044), (-0.352, 0.044), (-0.352, -0.068), (-0.342, -0.068)], 0.0420, st, 0.0030)
    plate([(-0.012, 0.0), (-0.024, -0.030), (-0.046, -0.086), (-0.056, -0.098), (-0.080, -0.092), (-0.082, -0.080), (-0.066, -0.030), (-0.062, 0.0)], 0.0300, wo, 0.0085, 3)
    rope([(0, -0.024, -0.026), (0, -0.012, -0.036), (0, 0.022, -0.036), (0, 0.040, -0.026), (0, 0.044, -0.002)], 0.0030, st, 6); rope([(0, 0.010, -0.002), (0, 0.016, -0.014), (0, 0.008, -0.026)], 0.0027, dk, 6)
    rope([(0, 0.300, 0.060), (0.018, 0.300, 0.085), (0.040, 0.300, 0.100), (0.040, 0.330, 0.106)], 0.0042, st, 6); lathe([(0, 0), (0.0100, 0), (0.0125, 0.03), (0.0125, 0.07), (0.0100, 0.10), (0, 0.10)], wo, 14, (0.040, 0.332, 0.106), (-math.pi / 2, 0, 0))
    for x in (-1, 1):
        rope([(x * 0.012, 0.632, 0.004), (x * 0.026, 0.56, -0.006), (x * 0.036, 0.44, -0.012), (x * 0.040, 0.345, -0.014)], 0.0056, st, 8); box((0.026, 0.030, 0.006), dk, (x * 0.041, 0.332, -0.015), (0.2, 0, 0), 0.002)
    plate([(0.700, 0.052), (0.722, 0.052), (0.719, 0.088), (0.712, 0.088)], 0.0036, dk, 0.0006, 1); plate([(-0.070, 0.064), (-0.040, 0.066), (-0.046, 0.092), (-0.060, 0.092)], 0.0150, dk, 0.0015, 1)
    box((0.030, 0.013, 0.012), st, (0.030, 0.02, 0.044), bevel=0.003); lathe([(0, 0), (0.0080, 0), (0.0080, 0.016), (0, 0.019)], dk, 12, (0.042, 0.02, 0.044), (0, math.pi / 2, 0))


def silent():
    """A quiet pistol: a long fat tube round a short barrel, worked by hand for every shot."""
    st, dk, wo = _gun_stuff()
    along([(0, -0.060), (0.0150, -0.060), (0.0172, -0.055), (0.0172, 0.258), (0.0150, 0.264), (0.0062, 0.265), (0.0055, 0.250), (0, 0.250)], dk, 22, 0, 0.040)
    for y in (0.070, 0.080, 0.232):
        along([(0.0170, y), (0.0182, y + 0.001), (0.0182, y + 0.005), (0.0170, y + 0.006)], st, 22, 0, 0.040)
    # The knob at the back that is turned and drawn for the next round.
    along([(0, -0.092), (0.0128, -0.092), (0.0150, -0.088), (0.0150, -0.070), (0.0110, -0.066), (0.0110, -0.058), (0, -0.058)], st, 16, 0, 0.040)
    for k in range(10):
        a = math.tau * k / 10
        box((0.0026, 0.016, 0.0026), st, (0.0150 * math.sin(a), -0.079, 0.040 + 0.0150 * math.cos(a)), (0, a, 0), 0.0006, 1)
    plate([(0.066, 0.028), (0.066, 0.014), (0.020, 0.010), (-0.036, 0.012), (-0.042, 0.028)], 0.0200, st, 0.0028)
    # The grip is the magazine, in a sleeve of rubber.
    rub = surface("rubber", (0.055, 0.055, 0.055), (0.11, 0.105, 0.10), 0.95, 0, 90, bump=0.6, worn=(0.20, 0.19, 0.18))
    plate([(0.008, 0.012), (-0.002, -0.040), (-0.012, -0.088), (-0.044, -0.084), (-0.036, -0.036), (-0.030, 0.012)], 0.0270, rub, 0.0070, 3); plate([(-0.011, -0.086), (-0.013, -0.098), (-0.046, -0.094), (-0.044, -0.082)], 0.0240, st, 0.0020)
    rope([(0, 0.008, 0.008), (0, 0.018, -0.012), (0, 0.040, -0.014), (0, 0.054, -0.006), (0, 0.056, 0.012)], 0.0024, st, 6); rope([(0, 0.030, 0.012), (0, 0.034, 0.002), (0, 0.028, -0.008)], 0.0024, dk, 6)
    plate([(0.240, 0.056), (0.252, 0.056), (0.250, 0.0665), (0.246, 0.0665)], 0.0028, st, 0.0005, 1); plate([(-0.050, 0.056), (-0.036, 0.056), (-0.038, 0.066), (-0.048, 0.066)], 0.0110, st, 0.0010, 1)


def scoped():
    """The army's rifle with a glass on it, wrapped in rags so that nothing shines."""
    bpy.ops.import_scene.gltf(filepath=f"{OUT}/rifle.glb")
    for x in list(bpy.data.objects):
        if x.type != "MESH":
            bpy.data.objects.remove(x)
    st, dk, wo = _gun_stuff()
    gl = surface("lens", (0.10, 0.16, 0.24), (0.24, 0.34, 0.46), 0.08, 0.3, 9, bump=0.0)
    z = 0.094
    along([(0, -0.055), (0.0165, -0.055), (0.0180, -0.052), (0.0180, -0.022), (0.0130, -0.008), (0.0125, 0.170), (0.0135, 0.176), (0.0205, 0.196), (0.0215, 0.236), (0.0200, 0.238), (0.0185, 0.232), (0, 0.231)], dk, 24, 0, z)
    along([(0, 0.2315), (0.0184, 0.2318), (0, 0.2345)], gl, 20, 0, z); along([(0, -0.0560), (0.0150, -0.0556), (0.0150, -0.0550), (0, -0.0550)], gl, 20, 0, z)
    lathe([(0, 0.010), (0.0090, 0.010), (0.0090, 0.022), (0.0075, 0.024), (0, 0.024)], st, 14, (0, 0.075, z)); lathe([(0, 0.010), (0.0090, 0.010), (0.0090, 0.022), (0.0075, 0.024), (0, 0.024)], st, 14, (0, 0.075, z), (0, math.pi / 2, 0))
    for y in (0.020, 0.140):
        along([(0.0125, y - 0.008), (0.0160, y - 0.008), (0.0160, y + 0.008), (0.0125, y + 0.008)], st, 20, 0, z); box((0.018, 0.016, 0.040), st, (0, y, z - 0.028), bevel=0.003)
    rag = surface("wrap", (0.34, 0.31, 0.21), (0.48, 0.44, 0.31), 1.0, 0, 22, bump=0.8, weave=90, worn=(0.60, 0.56, 0.42)); rag2 = surface("wrap2", (0.24, 0.27, 0.17), (0.33, 0.36, 0.24), 1.0, 0, 22, bump=0.8, weave=90)
    round_ = lambda y: (0.0195, 0.0275, 0.0415)
    for y, m in ((0.46, rag), (0.485, rag2), (0.51, rag), (0.60, rag), (0.625, rag2)):
        strap(y, round_(y), 0.032, m, 0.004)
    a, b, c = round_(0.52)
    rope([(a, 0.51, c), (a + 0.012, 0.515, c - 0.03), (a + 0.006, 0.505, c - 0.065)], 0.0045, rag, 5); rope([(-a, 0.62, c), (-a - 0.010, 0.63, c - 0.03), (-a - 0.004, 0.62, c - 0.055)], 0.0042, rag2, 5)


def gun(name, only_picture=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    side, budget, f = GUNS[name]
    f()
    o = join(name)
    # From the side, muzzle to the left, as guns are drawn.
    print("PICTURE", name, picture(name, [o], -math.pi / 2, 0.12), flush=True)
    if not only_picture:
        export(paint(o, side, budget), name)


GUNS = {"smg": (512, 2900, smg), "pistol": (512, 2000, pistol), "lmg": (512, 3000, lmg), "silent": (512, 1700, silent), "scoped": (512, 3600, scoped)}
TRAPS = {"trap_wire": (trap_wire, 256, 900), "trap_mine": (trap_mine, 256, 900)}


def wreck(name):
    """A car that burnt out years ago: no glass, no cloth, no tyres, sunk into the ground and full of rust. Made from the one that drives."""
    src, sink, lean, budget = {"wreck_a": ("jeep", 0.24, 0.07, 1500), "wreck_b": ("truck", 0.42, -0.05, 2200)}[name]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{ROOT}/art/places/{src}.glb")
    o = join(name)
    mats = [m.name.split(".")[0] if m else "" for m in o.data.materials]
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if mats[f.material_index] in ("glass", "canvas", "lamp_glass", "tyre", "cloth", "sack")], context="FACES")
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > 0.45], cuts=3, use_grid_fill=True)
    for v in bm.verts:
        c = v.co.copy()
        v.co += Vector((noise.noise(c * 1.3), noise.noise(c * 1.3 + Vector((5, 1, 2))), noise.noise(c * 1.3 + Vector((9, 4, 7))) - 0.12 * max(c.z - 0.6, 0))) * 0.12
    bm.to_mesh(o.data); bm.free()
    # What is left of the wheels: bare rims, one of them gone.
    for m in bpy.data.materials:
        m.name = "old_" + m.name
    rust, dark = bpy.data.materials.new("rusted"), bpy.data.materials.new("dark")
    for i, m in enumerate(mats):
        o.data.materials[i] = dark if m == "dark" else rust
    b = o.data.vertices; xs = max(abs(v.co.x) for v in b); lo = min(v.co.y for v in b); hi = max(v.co.y for v in b)
    for x, y in ((-1, 0.20), (1, 0.20), (1, 0.80)):
        q = lathe([(0, -0.05), (0.20, -0.06), (0.24, -0.09), (0.25, 0), (0.24, 0.09), (0.20, 0.06), (0, 0.05)], rust, 14, (x * xs * 0.86, lo + (hi - lo) * y, sink + 0.20), (0, math.pi / 2, 0))
    soft((xs * 1.9, (hi - lo) * 0.36, 0.05), dark, (0.05, lo + (hi - lo) * 0.45, sink - 0.005), (0, 0, 0.2), 0.3, 4, 0.8, 7)
    o = join(name)
    # Black where it burnt hottest, orange where the rain runs.
    while o.data.color_attributes:
        o.data.color_attributes.remove(o.data.color_attributes[0])
    layer = o.data.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    o.data.color_attributes.active_color = layer; o.data.color_attributes.render_color_index = 0
    for l in o.data.loops:
        c = o.data.vertices[l.vertex_index].co; n = noise.noise(c * 1.1) * 0.5 + noise.noise(c * 3.7) * 0.3
        k = min(max(0.60 + n * 1.5 + (c.z - 0.9) * 0.14, 0.13), 1.0)
        ash = min(max((0.45 - k) * 3.0, 0.0), 1.0)
        layer.data[l.index].color = (k, k * (0.92 + ash * 0.25), k * (0.84 + ash * 0.60), 1)
    o.data.transform(Matrix.Translation((0, 0, -sink)) @ Matrix.Rotation(lean, 4, "Y") @ Matrix.Rotation(lean * 0.6, 4, "X"))
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.gltf(filepath=f"{ROOT}/art/places/{name}.glb", use_selection=True, export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=True)
    print("ITEM", name, sum(len(p.vertices) - 2 for p in o.data.polygons), "tris", [round(v, 2) for v in o.dimensions], flush=True)


WRECKS = ("wreck_a", "wreck_b")


if __name__ == "__main__":
    quick = "pictures" in sys.argv
    for n in [a for a in sys.argv[1:] if a != "pictures"] or list(THINGS) + list(SCANS) + list(FURNITURE) + list(GUNS) + list(TRAPS) + list(WRECKS):
        if n in FURNITURE:
            furnish(n)
        elif n in GUNS:
            gun(n, quick)
        elif n in WRECKS:
            wreck(n)
        elif n in TRAPS:
            bpy.ops.wm.read_factory_settings(use_empty=True)
            TRAPS[n][0]()
            export(paint(join(n), TRAPS[n][1], TRAPS[n][2]), n)
        elif n in THINGS:
            make(n, quick)
        else:
            pid, turn, high = SCANS[n]
            bpy.ops.wm.read_factory_settings(use_empty=True)
            scan(pid)
            print("PICTURE", n, picture(n, everything(), turn, high), flush=True)
