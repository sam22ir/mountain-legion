"""Builds every person in the game from the MakeHuman base mesh and CC0 clothes.

    python3 tools/blender/build_characters.py [name ...]

All people share one body and one skeleton, so one animation library drives them all.
Each person leaves here as a single mesh with a single texture: one draw call on the phone.
Needs: the bpy module, MPFB2 installed as a user extension, and the CC0 packs in $PACKS.
"""
import os
import sys
import math
import glob
import bpy
import bmesh
import numpy as np
from mathutils import Vector
from PIL import Image, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PACKS = os.environ.get("PACKS", "/home/claude/dl/src/packs")
OUT = os.path.join(ROOT, "art", "people")
os.makedirs(OUT, exist_ok=True)

ATLAS = 1024
# Those the films show up close get a finer picture and a rounder head.
SPEAKERS = ("mourad", "lakhdar", "meziane", "yanis", "officer")
# The head in MakeHuman's skin picture (x, y, w, h from the top). In our skin cell it lies on its side and takes the upper 72 %;
# body and hands, mostly under cloth, share the rest.
HEAD = (0.63, 0.18, 0.37, 0.68)
HEAD_PART = 0.72
# Cells of the atlas: x, y, w, h in fractions, y from the top.
CELLS = {
    "skin": (0.0, 0.0, 0.5, 0.5),
    "top": (0.5, 0.0, 0.5, 0.5),
    "legs": (0.0, 0.5, 0.5, 0.5),
    "feet": (0.5, 0.5, 0.25, 0.25),
    "head": (0.75, 0.5, 0.25, 0.25),
    "extra": (0.5, 0.75, 0.25, 0.25),
    "leather": (0.75, 0.75, 0.25, 0.25),
}

SHIRT = "sys/clothes/male_casualsuit01/male_casualsuit01.mhclo"
JACKET = "sys/clothes/male_casualsuit05/male_casualsuit05.mhclo"
ROBE = "suits02/clothes/donitz_monk_robe/*.mhclo"
HOOD_DOWN = "suits02/clothes/donitz_monk_robe_hood_off/*.mhclo"
CARGO = "pants01/clothes/cortu_cargo_pants/*.mhclo"
WOOL = "pants01/clothes/toigo_wool_pants/*.mhclo"
SWEATER = "shirts01/clothes/toigo_fisherman_sweater/*.mhclo"
BOOTS = "shoes01/clothes/culturalibre_male_boots/*.mhclo"
ANKLE = "shoes01/clothes/toigo_ankle_boots_male/*.mhclo"
HELMET = "hats02/clothes/*m1_helmet/*.mhclo"
CAP = "hats01/clothes/*newsboy_cap/*.mhclo"
HAIR = "sys/hair/short04/short04.mhclo"
EYES = "sys/eyes/low-poly/low-poly.mhclo"
BROWS = "sys/eyebrows/eyebrow{0}/eyebrow{0}.mhclo"
BEARD = "bodyparts05/clothes/*scruffy_beard/*.mhclo"

SKIN = "sys/skins/{0}/{0}.mhmat"

# part: (cell, tint rgb 0..1, how much of the original colour stays, brightness)
PEOPLE = {
    # The hero: a short striped wool kachabia over work trousers, a pale chèche.
    "mourad": dict(
        skin="young_caucasian_male2", skin_tint=(0.86, 0.70, 0.56),
        parts=[(ROBE, "top", (0.50, 0.37, 0.24), "kachabia"), (HOOD_DOWN, "extra", (0.46, 0.34, 0.22), None),
               (WOOL, "legs", (0.36, 0.34, 0.29), None), (ANKLE, "feet", (0.33, 0.22, 0.14), None)],
        cut_robe=0.60, turban=(0.84, 0.78, 0.64), bandolier=True),
    # The old soldier who leads the band.
    "lakhdar": dict(
        skin="old_caucasian_male", skin_tint=(0.84, 0.66, 0.51), brow=(0.34, 0.32, 0.30), brows="006",
        parts=[(JACKET, "top", (0.36, 0.36, 0.25), None), (WOOL, "legs", (0.42, 0.36, 0.27), None),
               (BOOTS, "feet", (0.26, 0.18, 0.12), None), (BEARD, "extra", (0.42, 0.40, 0.38), None)],
        keep_top_only=True, turban=(0.50, 0.33, 0.20), bandolier=True),
    # A young fighter from the town.
    "meziane": dict(
        skin="young_caucasian_male", skin_tint=(0.82, 0.66, 0.52),
        parts=[(SWEATER, "top", (0.46, 0.22, 0.16), None), (CARGO, "legs", (0.40, 0.35, 0.26), None),
               (ANKLE, "feet", (0.22, 0.16, 0.12), None), (HAIR, "head", (0.10, 0.07, 0.05), None),
               (CAP, "extra", (0.30, 0.27, 0.22), None)],
        bandolier=True),
    # The brother held in the outpost.
    "yanis": dict(
        skin="young_caucasian_male2", skin_tint=(0.84, 0.68, 0.54),
        parts=[(SHIRT, "top", (0.74, 0.70, 0.62), None), (ANKLE, "feet", (0.30, 0.21, 0.14), None),
               (HAIR, "head", (0.09, 0.06, 0.05), None)],
        ),
    # Colonial infantry.
    "soldier": dict(
        skin="young_caucasian_male", skin_tint=(1.0, 0.90, 0.82),
        parts=[(JACKET, "top", (0.43, 0.42, 0.28), None), (CARGO, "legs", (0.40, 0.39, 0.26), None),
               (BOOTS, "feet", (0.15, 0.12, 0.10), None)],
        keep_top_only=True, webbing=(0.60, 0.54, 0.38), helmet=(0.30, 0.31, 0.21)),
    # Their sergeant, bare-headed under a dark beret.
    "sergeant": dict(
        skin="middleage_caucasian_male", skin_tint=(1.0, 0.90, 0.83),
        parts=[(JACKET, "top", (0.45, 0.43, 0.29), "camo"), (CARGO, "legs", (0.43, 0.41, 0.28), "camo"),
               (BOOTS, "feet", (0.14, 0.11, 0.10), None), (HAIR, "head", (0.22, 0.16, 0.10), None)],
        keep_top_only=True, webbing=(0.55, 0.50, 0.36), beret=(0.42, 0.10, 0.09)),
    # Told apart from above by their heads and shoulders, which is all the camera sees of them.
    "officer": dict(
        skin="middleage_caucasian_male", skin_tint=(1.0, 0.90, 0.83),
        parts=[(JACKET, "top", (0.70, 0.62, 0.44), None), (CARGO, "legs", (0.62, 0.55, 0.38), None),
               (BOOTS, "feet", (0.20, 0.12, 0.08), None), (HAIR, "head", (0.24, 0.17, 0.10), None), (CAP, "extra", (0.16, 0.18, 0.26), None)],
        keep_top_only=True, webbing=(0.34, 0.20, 0.11)),
    "gunner": dict(
        skin="young_caucasian_male", skin_tint=(1.0, 0.88, 0.80),
        parts=[(SWEATER, "top", (0.30, 0.31, 0.22), None), (CARGO, "legs", (0.38, 0.37, 0.25), None),
               (BOOTS, "feet", (0.14, 0.11, 0.09), None)],
        bandolier=True, helmet=(0.22, 0.23, 0.17)),
    "grenadier": dict(
        skin="young_caucasian_male", skin_tint=(1.0, 0.90, 0.82),
        parts=[(JACKET, "top", (0.38, 0.40, 0.32), "camo"), (CARGO, "legs", (0.36, 0.37, 0.28), "camo"),
               (BOOTS, "feet", (0.14, 0.11, 0.10), None), (HAIR, "head", (0.18, 0.13, 0.08), None)],
        keep_top_only=True, webbing=(0.66, 0.58, 0.38), beret=(0.12, 0.26, 0.15)),
    "farmer": dict(
        skin="middleage_caucasian_male", skin_tint=(0.78, 0.61, 0.47),
        parts=[(SHIRT, "top", (0.80, 0.76, 0.66), None),
               (ANKLE, "feet", (0.30, 0.21, 0.14), None), (BEARD, "extra", (0.62, 0.60, 0.56), None)],
        turban=(0.88, 0.84, 0.74)),
    # Strangers of the open land: each on his own side until he says otherwise.
    "drifter_a": dict(
        skin="young_caucasian_male2", skin_tint=(0.80, 0.64, 0.50),
        parts=[(SWEATER, "top", (0.24, 0.32, 0.40), None), (WOOL, "legs", (0.33, 0.28, 0.22), None),
               (ANKLE, "feet", (0.24, 0.17, 0.12), None), (BEARD, "extra", (0.12, 0.09, 0.07), None)],
        turban=(0.42, 0.47, 0.30), bandolier=True),
    "drifter_b": dict(
        skin="middleage_caucasian_male", skin_tint=(0.82, 0.66, 0.52),
        parts=[(JACKET, "top", (0.40, 0.27, 0.17), None), (CARGO, "legs", (0.30, 0.30, 0.32), None),
               (BOOTS, "feet", (0.20, 0.14, 0.10), None), (HAIR, "head", (0.13, 0.10, 0.08), None), (CAP, "extra", (0.40, 0.36, 0.30), None)],
        keep_top_only=True, webbing=(0.40, 0.30, 0.20)),
    "drifter_c": dict(
        skin="young_caucasian_male", skin_tint=(0.78, 0.62, 0.48),
        parts=[(ROBE, "top", (0.30, 0.31, 0.33), "kachabia"), (HOOD_DOWN, "extra", (0.26, 0.27, 0.29), None),
               (WOOL, "legs", (0.26, 0.23, 0.20), None), (ANKLE, "feet", (0.26, 0.18, 0.12), None)],
        cut_robe=0.60, turban=(0.66, 0.36, 0.22), bandolier=True),
}


def enable_mpfb():
    bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
    from bl_ext.user_default.mpfb.services.humanservice import HumanService
    from bl_ext.user_default.mpfb.services.targetservice import TargetService
    return HumanService, TargetService


def find(pattern):
    hits = sorted(glob.glob(os.path.join(PACKS, pattern)))
    if not hits:
        raise SystemExit("missing asset " + pattern)
    return hits[0]


def diffuse_of(mhfile):
    """The diffuse picture that a .mhclo or .mhmat points at."""
    folder = os.path.dirname(mhfile)
    mat = mhfile
    if mhfile.endswith(".mhclo"):
        mat = None
        for line in open(mhfile, errors="ignore"):
            if line.startswith("material "):
                mat = os.path.join(folder, line.split(None, 1)[1].strip())
        if not mat or not os.path.exists(mat):
            mats = glob.glob(folder + "/*.mhmat")
            mat = mats[0] if mats else None
    if mat:
        for line in open(mat, errors="ignore"):
            if line.startswith("diffuseTexture"):
                p = os.path.join(os.path.dirname(mat), line.split(None, 1)[1].strip())
                if os.path.exists(p):
                    return p
    pics = [p for p in glob.glob(folder + "/*.png") + glob.glob(folder + "/*.jpg") if "norm" not in p.lower() and "bump" not in p.lower()]
    return pics[0] if pics else None


def clean_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def apply_modifiers(obj, keep_armature=True):
    """Bakes masks and shapes into the mesh, leaves the armature alone."""
    bpy.context.view_layer.objects.active = obj
    if obj.data.shape_keys:
        obj.shape_key_add(name="all", from_mix=True)
        while len(obj.data.shape_keys.key_blocks) > 1:
            obj.shape_key_remove(obj.data.shape_keys.key_blocks[0])
        obj.shape_key_remove(obj.data.shape_keys.key_blocks[0])
    for m in list(obj.modifiers):
        if m.type == "ARMATURE":
            continue
        if m.type == "SUBSURF":
            obj.modifiers.remove(m)
            continue
        with bpy.context.temp_override(object=obj, active_object=obj):
            bpy.ops.object.modifier_move_to_index(modifier=m.name, index=0)
            bpy.ops.object.modifier_apply(modifier=m.name)


def tris(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def decimate(obj, target):
    n = tris(obj)
    if n <= target:
        return
    m = obj.modifiers.new("dec", "DECIMATE")
    m.ratio = target / n
    with bpy.context.temp_override(object=obj, active_object=obj):
        bpy.ops.object.modifier_move_to_index(modifier=m.name, index=0)
        bpy.ops.object.modifier_apply(modifier=m.name)


def move_uvs(obj, cell):
    x, y, w, h = CELLS[cell]
    pad = 0.004
    uv = obj.data.uv_layers.active.data
    arr = np.empty(len(uv) * 2)
    uv.foreach_get("uv", arr)
    arr = arr.reshape(-1, 2)
    arr = np.clip(arr, 0, 1) if arr.min() > -0.2 and arr.max() < 1.2 else arr % 1.0
    arr[:, 0] = x + pad + arr[:, 0] * (w - 2 * pad)
    arr[:, 1] = (1 - y - h) + pad + arr[:, 1] * (h - 2 * pad)
    uv.foreach_set("uv", arr.ravel())


def fabric(size, tint, seed=0, amount=0.10):
    """A plain woven cloth, so nothing reads as flat plastic."""
    r = np.random.default_rng(seed)
    n = r.normal(0, 1, (size, size))
    big = np.asarray(Image.fromarray(((r.random((24, 24))) * 255).astype("uint8")).resize((size, size), Image.BICUBIC)) / 255 - 0.5
    y, x = np.mgrid[0:size, 0:size]
    weave = np.sin(x * math.pi / 2) * 0.5 + np.sin(y * math.pi / 2) * 0.5
    v = 1 + amount * (0.45 * n + 0.10 * weave + 1.7 * big)
    return np.clip(np.array(tint)[None, None] * v[..., None], 0, 1)


def cloth_picture(path, size, tint, pattern, seed):
    base = fabric(size, tint, seed)
    if path:
        im = Image.open(path).convert("RGBA").resize((size, size), Image.LANCZOS)
        a = np.asarray(im).astype(float) / 255
        lum = a[..., :3] @ np.array([0.3, 0.59, 0.11])
        solid = a[..., 3] > 0.5
        mean = lum[solid].mean() if solid.any() else 0.5
        # Folds, seams and pockets come from the original; the colour is ours.
        blur = np.asarray(Image.fromarray((lum * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(size / 14))) / 255
        folds = np.clip(1 + 1.1 * (lum - blur) + 0.55 * (blur - mean), 0.35, 1.7)
        base = np.clip(base * folds[..., None], 0, 1)
    y, x = np.mgrid[0:size, 0:size] / size
    if pattern == "kachabia":
        s = (np.sin(x * math.tau * 26) > 0.55).astype(float) * 0.34 + (np.sin(x * math.tau * 78) > 0.8) * 0.10
        base = base * (1 - s[..., None]) + np.array([0.80, 0.72, 0.58]) * s[..., None] * base.mean() * 2.0
    if pattern == "camo":
        r = np.random.default_rng(5)
        def blob(k, w, h):
            return np.asarray(Image.fromarray((r.random((h, w)) * 255).astype("uint8")).resize((size, size), Image.BICUBIC)) / 255
        g, b = blob(1, 9, 26), blob(2, 9, 26)
        base = np.where((g > 0.62)[..., None], base * np.array([0.55, 0.72, 0.48]), base)
        base = np.where((b > 0.66)[..., None], base * np.array([0.78, 0.55, 0.40]), base)
    return np.clip(base, 0, 1)


def skin_picture(path, tint):
    """The skin as MakeHuman lays it out, 2048 dots wide; brows and hair are painted on it before pack_skin cuts it up."""
    im = Image.open(path).convert("RGB").resize((2048, 2048), Image.LANCZOS)
    a = np.asarray(im).astype(float) / 255
    # Lips and ears of the original are a child's red.
    g = a @ np.array([0.3, 0.59, 0.11])
    red = np.clip((a[..., 0] - a[..., 1] - 0.22) * 4.0, 0, 1)[..., None]
    a = a * (1 - 0.45 * red) + (g[..., None] * np.array([1.22, 0.93, 0.80])) * 0.45 * red
    return np.clip(a * np.array(tint), 0, 1)


def pack_skin(a, size):
    n = a.shape[0]
    x, y, w, h = [int(v * n) for v in HEAD]
    top = int(size * HEAD_PART)
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8"))
    head = im.crop((x, y, x + w, y + h)).transpose(Image.ROTATE_90).resize((size, top), Image.LANCZOS)
    rest = im.resize((size, size - top), Image.LANCZOS)
    out = Image.new("RGB", (size, size))
    out.paste(head, (0, 0))
    out.paste(rest, (0, top))
    return np.asarray(out).astype(float) / 255


def move_skin_uvs(obj):
    """Follows pack_skin: every face goes with the head or with the rest."""
    x, y, w, h = HEAD
    cx, cy, cw, ch = CELLS["skin"]
    uv = obj.data.uv_layers.active.data
    for p in obj.data.polygons:
        q = [(uv[i].uv[0], 1 - uv[i].uv[1]) for i in p.loop_indices]
        mx, my = sum(a for a, _ in q) / len(q), sum(b for _, b in q) / len(q)
        # Tongue and gums lie elsewhere in the picture; the makers' mark at the right edge is nobody's skin.
        head = mx > x and y < my < y + h
        for i, (a, b) in zip(p.loop_indices, q):
            if head:
                u, v = (b - y) / h, (1 - (a - x) / w) * HEAD_PART
            else:
                u, v = a, HEAD_PART + b * (1 - HEAD_PART)
            u, v = min(max(u, 0.002), 0.998), min(max(v, 0.002), 0.998)
            uv[i].uv = (cx + u * cw, 1 - (cy + v * ch))


def thin_hair(obj, picture):
    a = np.asarray(Image.open(picture).convert("RGBA")).astype(float)[..., 3] / 255
    a = np.asarray(Image.fromarray((a * 255).astype("uint8")).resize((256, 256), Image.BOX)).astype(float) / 255
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    uvl = bm.loops.layers.uv.active
    dead = []
    for f in bm.faces:
        s = [a[int((1 - l[uvl].uv[1] % 1.0) * 255), int((l[uvl].uv[0] % 1.0) * 255)] for l in f.loops]
        if min(s) < 0.8 or sum(s) / len(s) < 0.9:
            dead.append(f)
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bm.to_mesh(obj.data)
    bm.free()


def paint_on(skin, body, obj, picture, colour, strength=1.0, soft=2.0, near=0.02):
    """Paints brows, or the root of the hair, on the skin below them: a card with holes looks cut out with scissors."""
    import mathutils
    n = skin.shape[0]
    a = np.asarray(Image.open(picture).convert("RGBA")).astype(float)[..., 3] / 255
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.faces.ensure_lookup_table()
    uvl = bm.loops.layers.uv.active
    tree = mathutils.bvhtree.BVHTree.FromBMesh(bm)
    acc = np.zeros((n, n))
    from mathutils.geometry import barycentric_transform
    me = obj.data
    me.calc_loop_triangles()
    uvs = me.uv_layers.active.data
    r = np.random.default_rng(2)
    for t in me.loop_triangles:
        p = [me.vertices[i].co for i in t.vertices]
        q = [uvs[i].uv for i in t.loops]
        k = int(max(12, t.area * 9.0e6))
        for u, v in r.random((min(k, 9000), 2)):
            if u + v > 1:
                u, v = 1 - u, 1 - v
            s = q[0] * (1 - u - v) + q[1] * u + q[2] * v
            al = a[int((1 - s[1] % 1.0) * (a.shape[0] - 1)), int((s[0] % 1.0) * (a.shape[1] - 1))]
            if al < 0.15:
                continue
            hit, _, face, d = tree.find_nearest(p[0] * (1 - u - v) + p[1] * u + p[2] * v, near)
            if hit is None:
                continue
            ls = bm.faces[face].loops
            w = barycentric_transform(hit, ls[0].vert.co, ls[1].vert.co, ls[2].vert.co, *[Vector((l[uvl].uv[0], l[uvl].uv[1], 0)) for l in ls])
            i, j = int((1 - w[1]) * n), int(w[0] * n)
            if 0 <= i < n and 0 <= j < n:
                acc[i, j] = max(acc[i, j], al)
    bm.free()
    m = Image.fromarray((acc * 255).astype("uint8")).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(soft))
    m = np.clip(np.asarray(m).astype(float) / 255 * 1.5, 0, 1)[..., None] * strength
    return skin * (1 - m) + np.array(colour) * m


def head_bone(rig):
    return rig.data.bones["head"]


def add_strap(rig, body_objs, colour_cell, kind):
    """Belts and straps: a flat ring fitted to the clothes by shooting rays inwards."""
    import mathutils
    dg = bpy.context.evaluated_depsgraph_get()
    trees = [mathutils.bvhtree.BVHTree.FromObject(o, dg) for o in body_objs]
    bones = rig.data.bones
    pelvis, chest = bones["pelvis"].head_local, bones["spine_03"].head_local
    neck = bones["neck_01"].head_local
    shoulder = bones["upperarm_l"].head_local

    # Never as far out as the hands.
    REACH = 0.235 if kind == "belt" else 0.42

    def hit(origin, direction):
        best = None
        for t in trees:
            loc, _, _, d = t.ray_cast(origin + direction * REACH, -direction, REACH)
            if loc and (best is None or (loc - origin).length > (best - origin).length):
                best = loc
        return best or origin + direction * 0.17

    rings = []
    n = 28
    if kind == "belt":
        c = Vector((0, pelvis.y, pelvis.z + 0.075))
        ring = []
        for i in range(n):
            a = math.tau * i / n
            d = Vector((math.cos(a), math.sin(a), 0))
            ring.append((hit(c, d) + d * 0.012, Vector((0, 0, 0.024)), d))
        rings.append(ring)
    else:
        # A bandolier: a plane tilted from one shoulder to the other hip.
        side = 1 if kind == "sash" else -1
        top = Vector((side * abs(shoulder.x) * 0.62, neck.y, neck.z - 0.03))
        low = Vector((-side * 0.16, pelvis.y, pelvis.z + 0.06))
        c = (top + low) / 2
        up = (top - low).normalized()
        fwd = Vector((0, -1, 0))
        ring = []
        for i in range(n):
            a = math.tau * i / n
            d = (up * math.cos(a) * 1.0 + fwd * math.sin(a)).normalized()
            p = hit(c, d)
            w = up.cross(fwd).normalized() * 0.026
            ring.append((p + d * 0.014, w, d))
        rings.append(ring)

    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    for ring in rings:
        vs = []
        for p, w, d in ring:
            vs.append((bm.verts.new(p - w), bm.verts.new(p + w), bm.verts.new(p - w - d * 0.012), bm.verts.new(p + w - d * 0.012)))
        m = len(vs)
        for i in range(m):
            a, b = vs[i], vs[(i + 1) % m]
            for q in ((a[0], b[0], b[1], a[1]), (a[2], b[2], b[0], a[0]), (a[1], b[1], b[3], a[3])):
                f = bm.faces.new(q)
                f.smooth = True
                for l, (u, v) in zip(f.loops, ((i / m * 0.98, 0.1), ((i + 1) / m * 0.98, 0.1), ((i + 1) / m * 0.98, 0.9), (i / m * 0.98, 0.9))):
                    l[uvl].uv = (u, v)
        # Pouches on the belt, cartridges on the sash.
        for i, (p, w, d) in enumerate(ring):
            pouch = kind == "belt" and i % 4 == 1 and abs(d.x) > 0.25
            shell = kind != "belt" and d.y < 0.35
            if not (pouch or shell):
                continue
            t = w.cross(d).normalized()
            sx, sy, sz = (0.036, 0.036, 0.030) if pouch else (0.010, 0.026, 0.011)
            wn = w.normalized()
            o = p + d * (sz * 0.7) - (wn * 0.02 if pouch else Vector())
            corners = [bm.verts.new(o + t * sx * a + wn * sy * b + d * sz * c2) for a in (-1, 1) for b in (-1, 1) for c2 in (-1, 1)]
            for idx in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (1, 5, 7, 3)):
                f = bm.faces.new([corners[k] for k in idx])
                for l, (u, v) in zip(f.loops, ((0.02, 0.2), (0.2, 0.2), (0.2, 0.8), (0.02, 0.8))):
                    l[uvl].uv = (u, v)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(kind)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(kind, me)
    bpy.context.collection.objects.link(o)
    move_uvs(o, colour_cell)
    return o


def wrap_ring(rig, kind):
    """A scarf round the neck, a turban or a beret: stacked, uneven rolls of cloth."""
    bones = rig.data.bones
    head = bones["head"]
    h, t = head.head_local, head.tail_local
    neck = bones["neck_01"].head_local
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    r = np.random.default_rng(3)

    lean = 0.0

    def tube(center, rx, ry, thick, tilt=0.0, wob=0.0, n=26, k=8, phase=0.0, tall=1.0):
        rows = []
        for i in range(n):
            a = math.tau * i / n
            rad = 1 + wob * math.sin(a * 3 + phase)
            c = Vector((math.cos(a) * rx * rad, math.sin(a) * ry * rad, math.sin(a + phase) * tilt - math.sin(a) * lean))
            d = Vector((math.cos(a), math.sin(a), 0))
            row = []
            for j in range(k):
                b = math.tau * j / k
                th = thick * (1 + 0.14 * math.sin(a * 5 + b * 2 + phase))
                row.append(bm.verts.new(center + c + d * math.cos(b) * th + Vector((0, 0, 1)) * math.sin(b) * th * tall))
            rows.append(row)
        for i in range(n):
            for j in range(k):
                q = (rows[i][j], rows[(i + 1) % n][j], rows[(i + 1) % n][(j + 1) % k], rows[i][(j + 1) % k])
                f = bm.faces.new(q)
                f.smooth = True
                for l, (u, v) in zip(f.loops, ((i / n, j / k), ((i + 1) / n, j / k), ((i + 1) / n, (j + 1) / k), (i / n, (j + 1) / k))):
                    l[uvl].uv = (u * 0.98 + 0.01, v * 0.98 + 0.01)

    def dome(center, rx, ry, rz, n=20, m=6, shift=Vector()):
        rows = []
        for j in range(m + 1):
            b = math.pi / 2 * j / m
            rows.append([bm.verts.new(center + shift * math.sin(b) + Vector((math.cos(math.tau * i / n) * rx * math.cos(b), math.sin(math.tau * i / n) * ry * math.cos(b), rz * math.sin(b)))) for i in range(n)])
        for j in range(m):
            for i in range(n):
                f = bm.faces.new((rows[j][i], rows[j][(i + 1) % n], rows[j + 1][(i + 1) % n], rows[j + 1][i]))
                f.smooth = True
                for l, (u, v) in zip(f.loops, ((i / n, j / m), ((i + 1) / n, j / m), ((i + 1) / n, (j + 1) / m), (i / n, (j + 1) / m))):
                    l[uvl].uv = (u * 0.98 + 0.01, v * 0.98 + 0.01)

    crown = Vector((0, h.y - 0.012, t.z - 0.095))
    if kind == "turban":
        # Clear of the brows, and higher in front than behind.
        crown.z += 0.021
        lean = 0.016
    if kind == "scarf":
        c = Vector((0, neck.y - 0.012, neck.z + 0.028))
        tube(c, 0.088, 0.088, 0.034, tilt=0.012, wob=0.05, phase=0.4)
        tube(c + Vector((0, -0.006, 0.036)), 0.080, 0.080, 0.028, tilt=0.016, wob=0.06, phase=2.1)
    elif kind == "turban":
        tube(crown + Vector((0, 0, 0.004)), 0.084, 0.103, 0.027, tilt=0.014, wob=0.03, phase=0.3, tall=1.1)
        tube(crown + Vector((0, 0.004, 0.036)), 0.080, 0.099, 0.027, tilt=-0.016, wob=0.04, phase=1.7, tall=1.1)
        tube(crown + Vector((0, 0.006, 0.066)), 0.062, 0.078, 0.027, tilt=0.012, wob=0.04, phase=3.0)
        dome(crown + Vector((0, 0.004, 0.066)), 0.066, 0.084, 0.034)
    elif kind == "beret":
        tube(crown + Vector((0, 0.002, 0.018)), 0.084, 0.106, 0.010, n=22, k=6)
        dome(crown + Vector((0, 0.002, 0.030)), 0.112, 0.130, 0.086, shift=Vector((0.030, 0.0, -0.004)))
        dome(crown + Vector((0, 0.002, 0.030)), 0.112, 0.130, -0.014)
    elif kind == "helmet":
        c = crown + Vector((0, 0.004, -0.002))
        dome(c, 0.112, 0.134, 0.128, n=24, m=9)
        tube(c + Vector((0, -0.004, -0.004)), 0.117, 0.142, 0.006, n=24, k=6, tilt=0.0)
        # The strap under the chin.
        tube(c + Vector((0, -0.028, -0.052)), 0.082, 0.020, 0.005, n=16, k=5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(kind)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(kind, me)
    bpy.context.collection.objects.link(o)
    return o


def weight_all(obj, bone):
    g = obj.vertex_groups.new(name=bone)
    g.add(range(len(obj.data.vertices)), 1.0, "REPLACE")


def weights_from(obj, sources, rig):
    """Copies skin weights from the nearest point of the clothes under a strap."""
    import mathutils
    pts, ws = [], []
    for s in sources:
        names = {g.index: g.name for g in s.vertex_groups}
        for v in s.data.vertices:
            pts.append(v.co.copy())
            ws.append({names[g.group]: g.weight for g in v.groups if names[g.group] in rig.data.bones})
    kd = mathutils.kdtree.KDTree(len(pts))
    for i, p in enumerate(pts):
        kd.insert(p, i)
    kd.balance()
    for v in obj.data.vertices:
        acc = {}
        for _, i, d in kd.find_n(v.co, 4):
            for n, w in ws[i].items():
                acc[n] = acc.get(n, 0) + w / (d + 0.01)
        tot = sum(acc.values()) or 1
        for n, w in acc.items():
            g = obj.vertex_groups.get(n) or obj.vertex_groups.new(name=n)
            g.add([v.index], w / tot, "REPLACE")


def cut_below(obj, z, wave=0.0):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    dead = [f for f in bm.faces if f.calc_center_median().z < z + wave * math.sin(f.calc_center_median().x * 40)]
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bm.to_mesh(obj.data)
    bm.free()


def cut_above(obj, z):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().z > z], context="FACES")
    bm.to_mesh(obj.data)
    bm.free()


def flare(obj, z_from, z_to, amount):
    """Opens the skirt of the kachabia so the legs can run under it."""
    for v in obj.data.vertices:
        if v.co.z < z_from:
            k = min(1.0, (z_from - v.co.z) / (z_from - z_to))
            v.co.x *= 1 + amount * k
            v.co.y = v.co.y * (1 + amount * 0.9 * k)


def build(name, spec, HumanService, TargetService):
    global ATLAS
    film = name in SPEAKERS
    ATLAS = 2048 if film else 1024
    clean_scene()
    HumanService, TargetService = enable_mpfb()
    macro = TargetService.get_default_macro_info_dict()
    macro.update(gender=1.0, age=0.5, muscle=0.62, weight=0.48, proportions=0.62, height=0.52)
    macro["race"] = {"asian": 0.0, "caucasian": 0.8, "african": 0.2}
    body = HumanService.create_human(macro_detail_dict=macro)
    rig = HumanService.add_builtin_rig(body, "game_engine")
    parts = []
    for i, (pat, cell, tint, pattern) in enumerate(spec["parts"]):
        f = find(pat)
        kind = "Hair" if pat == HAIR else "Clothes"
        o = HumanService.add_mhclo_asset(f, body, asset_type=kind, subdiv_levels=0, material_type="MAKESKIN")
        parts.append((o, cell, tint, pattern, diffuse_of(f), pat))
    eyes = HumanService.add_mhclo_asset(find(EYES), body, asset_type="Eyes", subdiv_levels=0, material_type="MAKESKIN")
    brows = HumanService.add_mhclo_asset(find(BROWS.format(spec.get("brows", "010"))), body, asset_type="Eyebrows", subdiv_levels=0, material_type="MAKESKIN")
    for o in [body, eyes, brows] + [p[0] for p in parts]:
        apply_modifiers(o)

    skin = skin_picture(diffuse_of(find(SKIN.format(spec["skin"]))), spec["skin_tint"])
    skin = paint_on(skin, body, brows, diffuse_of(find(BROWS.format(spec.get("brows", "010")))), spec.get("brow", (0.09, 0.06, 0.045)), 0.92, 1.2)
    for o, cell, tint, pattern, pic, pat in parts:
        if pat in (HAIR, BEARD):
            skin = paint_on(skin, body, o, pic, np.array(tint) * 0.9, 0.9, 5.0, 0.035)
    pics = {}
    meshes = []
    legs_done = any(p[1] == "legs" for p in parts)
    for i, (o, cell, tint, pattern, pic, pat) in enumerate(parts):
        if pat in (JACKET, SHIRT) and spec.get("keep_top_only") and legs_done:
            # The suit is jacket and jeans in one: keep the jacket.
            z = rig.data.bones["thigh_l"].head_local.z - 0.045
            bm = bmesh.new()
            bm.from_mesh(o.data)
            seen, dead = set(), []
            for f in bm.faces:
                if f in seen:
                    continue
                stack, isl = [f], []
                seen.add(f)
                while stack:
                    g = stack.pop()
                    isl.append(g)
                    for e in g.edges:
                        for h in e.link_faces:
                            if h not in seen:
                                seen.add(h)
                                stack.append(h)
                if min(v.co.z for g in isl for v in g.verts) < 0.4:
                    dead += isl
            bmesh.ops.delete(bm, geom=dead, context="FACES")
            bm.to_mesh(o.data)
            bm.free()
        if pat == ROBE:
            z = spec["cut_robe"]
            cut_below(o, z)
            flare(o, 0.95, z, 0.10)
        if spec.get("cut_robe") and cell == "legs":
            cut_above(o, 0.74)
        if any(p[5] == BOOTS for p in parts):
            if cell == "legs":
                cut_below(o, 0.33)
            if pat == BOOTS:
                for v in o.data.vertices:
                    if v.co.z > 0.12:
                        v.co += v.normal * 0.013 * min(1.0, (v.co.z - 0.12) / 0.1)
        if pat == HAIR:
            # Cards that are mostly holes would show as a black, torn edge; the painted root of the hair does their work.
            thin_hair(o, pic)
        budget = {"top": 3000, "legs": 1700, "feet": 900, "head": 900, "extra": 800}[cell]
        decimate(o, budget)
        size = int(CELLS[cell][2] * ATLAS)
        pics[cell] = cloth_picture(pic, size, tint, pattern, i)
        move_uvs(o, cell)
        meshes.append(o)
    # The body keeps head, neck, hands and whatever the clothes leave bare.
    decimate(body, 6400 if film else 3600)
    move_skin_uvs(body)
    # The eyes' own picture goes into a corner of the skin that no face uses.
    size = ATLAS // 2
    pics["skin"] = pack_skin(skin, size)
    e = size // 8
    look = np.asarray(Image.open(find("sys/eyes/materials/brown_eye.png")).convert("RGB").resize((e, e), Image.LANCZOS)).astype(float) / 255
    pics["skin"][:e, size - e:] = np.clip(look * 0.86, 0, 1)
    CELLS["eye"] = (0.5 - 0.5 / 8, 0.0, 0.5 / 8, 0.5 / 8)
    move_uvs(eyes, "eye")
    clothes = [m for m in meshes]
    pics.setdefault("leather", cloth_picture(None, ATLAS // 4, spec.get("webbing", (0.27, 0.17, 0.10)), None, 9))
    tops = [o for (o, c, *_r) in parts if c == "top"]
    straps = []
    if spec.get("bandolier"):
        straps += [add_strap(rig, tops, "leather", "sash"), add_strap(rig, tops, "leather", "belt")]
    if spec.get("webbing"):
        straps += [add_strap(rig, tops, "leather", "belt")]
    for s in straps:
        weights_from(s, tops, rig)
    for kind, bone in (("scarf", None), ("turban", "head"), ("beret", "head"), ("helmet", "head")):
        if spec.get(kind):
            w = wrap_ring(rig, kind)
            cell = "head" if "head" not in pics or kind == "turban" else "extra"
            if cell in pics:
                cell = "leather" if kind == "none" else cell
            free = [c for c in ("head", "extra", "feet") if c not in pics]
            cell = free[0] if free else None
            if cell is None:
                # No free cell: share the corner of the leather one.
                cell = "leather"
                size = ATLAS // 4
                half = cloth_picture(None, size, spec[kind], None, 12)
                pics["leather"][: size // 2] = half[: size // 2]
                move = np.empty(len(w.data.uv_layers.active.data) * 2)
                w.data.uv_layers.active.data.foreach_get("uv", move)
                move[1::2] = 0.52 + move[1::2] * 0.46
                w.data.uv_layers.active.data.foreach_set("uv", move)
                for s in straps:
                    u = np.empty(len(s.data.uv_layers.active.data) * 2)
                    s.data.uv_layers.active.data.foreach_get("uv", u)
                    y0 = 1 - CELLS["leather"][1] - CELLS["leather"][3]
                    u[1::2] = y0 + (u[1::2] - y0) * 0.45
                    s.data.uv_layers.active.data.foreach_set("uv", u)
            else:
                pics[cell] = cloth_picture(None, int(CELLS[cell][2] * ATLAS), spec[kind], None, 12)
            move_uvs(w, cell)
            if bone:
                weight_all(w, bone)
            else:
                weights_from(w, [body] + tops, rig)
            straps.append(w)

    atlas = np.zeros((ATLAS, ATLAS, 3))
    for cell, pic in pics.items():
        x, y, w, h = [int(v * ATLAS) for v in CELLS[cell]]
        atlas[y:y + h, x:x + w] = np.asarray(Image.fromarray((pic * 255).astype("uint8")).resize((w, h))) / 255
    tex = os.path.join(OUT, name + ".png")
    Image.fromarray((atlas * 255).astype("uint8")).save(tex)

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    img = mat.node_tree.nodes.new("ShaderNodeTexImage")
    img.image = bpy.data.images.load(tex)
    mat.node_tree.links.new(img.outputs[0], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.88
    allm = [body, eyes] + meshes + straps
    bpy.data.objects.remove(brows)
    for o in allm:
        o.data.materials.clear()
        o.data.materials.append(mat)
        for p in o.data.polygons:
            p.material_index = 0
            p.use_smooth = True
        for l in list(o.data.uv_layers)[1:]:
            o.data.uv_layers.remove(l)
        o.data.uv_layers[0].name = "UVMap"
        if o.data.shape_keys:
            o.shape_key_clear()
        for g in list(o.vertex_groups):
            if g.name not in rig.data.bones:
                o.vertex_groups.remove(g)
    bpy.ops.object.select_all(action="DESELECT")
    for o in allm:
        o.select_set(True)
        o.hide_set(False)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    body.name = "Body"
    body.data.name = "Body"
    if not any(m.type == "ARMATURE" for m in body.modifiers):
        body.modifiers.new("arm", "ARMATURE").object = rig
    with bpy.context.temp_override(object=body, active_object=body):
        bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
        bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    rig.name = "Rig"
    for o in list(bpy.data.objects):
        if o not in (rig, body):
            bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    body.select_set(True)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_animations=False, export_yup=True,
                              export_image_format="JPEG", export_jpeg_quality=90, export_skins=True, export_def_bones=False,
                              export_rest_position_armature=True)
    os.remove(tex)
    print("BUILT", name, tris(body), "tris", os.path.getsize(path) // 1024, "KB",
          "height %.2f" % max(v.co.z for v in body.data.vertices))


if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if a in PEOPLE] or list(PEOPLE)
    for n in want:
        build(n, PEOPLE[n], None, None)
