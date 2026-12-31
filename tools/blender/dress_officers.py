"""The three officers with a name, each to be told from above and from afar by his hat, his shoulders and his colour.

python3 tools/blender/dress_officers.py [picture folder] [names]        needs only bpy; reads officer.glb and gunner.glb of art/people

hound  a hunter: broad hat, short cape of loden, brown
eye    a marksman: a hood and a cloak the colour of straw
wall   a heavy man: long dark coat, thick vest, helmet with a white band

The clothes stay those of build_characters.py; their picture gets other colours, cell by cell, and what is new is made here and hangs on the same bones.
The cell of the cap is empty once the cap is gone: the cloth of the new things is painted into it."""
import math
import os
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
WHO = os.path.join(ROOT, "art", "people")
# Cells of the picture (x0, y0, x1, y1), from its upper left corner. The first quarter is skin.
CELL = {"shirt": (0.5, 0.0, 1.0, 0.5), "legs": (0.0, 0.5, 0.5, 1.0), "boots": (0.5, 0.5, 0.75, 0.75), "vest": (0.75, 0.5, 1.0, 0.75), "cap": (0.5, 0.75, 0.75, 1.0), "belt": (0.75, 0.75, 1.0, 1.0)}
SWATCH = {"a": (0.505, 0.755, 0.62, 0.87), "b": (0.63, 0.755, 0.745, 0.87), "c": (0.505, 0.88, 0.62, 0.995), "d": (0.63, 0.88, 0.745, 0.995)}
LOOK = {
    "hound": {"of": "officer", "shirt": (0.27, 0.25, 0.15), "legs": (0.33, 0.28, 0.20), "boots": (0.17, 0.10, 0.06), "vest": (0.24, 0.15, 0.08), "belt": (0.30, 0.16, 0.08),
              "a": (0.20, 0.13, 0.08), "b": (0.21, 0.24, 0.15), "c": (0.62, 0.12, 0.08), "d": (0.50, 0.42, 0.30)},
    "eye": {"of": "officer", "shirt": (0.44, 0.42, 0.31), "legs": (0.38, 0.37, 0.28), "boots": (0.21, 0.17, 0.12), "vest": (0.33, 0.30, 0.21), "belt": (0.26, 0.21, 0.14),
            "a": (0.60, 0.55, 0.38), "b": (0.50, 0.47, 0.32), "c": (0.30, 0.30, 0.20), "d": (0.68, 0.62, 0.44)},
    "wall": {"of": "gunner", "shirt": (0.13, 0.14, 0.17), "legs": (0.15, 0.15, 0.18), "boots": (0.06, 0.06, 0.07), "vest": (0.20, 0.21, 0.24), "belt": (0.22, 0.12, 0.07),
             "a": (0.115, 0.125, 0.155), "b": (0.80, 0.78, 0.72), "c": (0.50, 0.07, 0.06), "d": (0.24, 0.25, 0.28)},
}


def box(c, side):
    return slice(int(c[1] * side), int(c[3] * side)), slice(int(c[0] * side), int(c[2] * side))


def paint(old, name, look):
    """A new picture: the old one is packed, and its first state is what would be written."""
    side = old.size[0]
    a = np.empty(side * side * 4, dtype=np.float32)
    old.pixels.foreach_get(a)
    a = a.reshape(side, side, 4)[::-1].copy()
    rng = np.random.default_rng(7)
    for k in ["shirt", "legs", "boots", "vest", "belt"]:
        s = box(CELL[k], side)
        g = a[s][..., :3] @ np.array([0.3, 0.59, 0.11], dtype=np.float32)
        # Its folds stay, its colour goes.
        g = np.clip(g / max(float(np.median(g)), 0.02), 0.35, 1.9)
        a[s] = np.concatenate([np.clip(g[..., None] ** 0.9 * np.array(look[k], dtype=np.float32), 0, 1), np.ones(g.shape + (1,), np.float32)], axis=2)
    for k in ["a", "b", "c", "d"]:
        s = box(SWATCH[k], side)
        h, w = a[s].shape[:2]
        small = rng.random((h // 24 + 2, w // 24 + 2)).astype(np.float32)
        big = np.kron(small, np.ones((24, 24), np.float32))[:h, :w]
        for _ in range(3):
            big = (big + np.roll(big, 7, 0) + np.roll(big, 7, 1) + np.roll(big, -7, 0) + np.roll(big, -7, 1)) / 5
        thread = 0.94 + 0.06 * ((np.indices((h, w)).sum(0) // 2) % 2)
        g = (0.82 + 0.36 * big) * thread
        a[s] = np.concatenate([np.clip(g[..., None] * np.array(look[k], np.float32), 0, 1), np.ones((h, w, 1), np.float32)], axis=2)
    img = bpy.data.images.new(name, side, side)
    img.pixels.foreach_set(a[::-1].ravel())
    return img


class Sheet:
    """Rings of points, one above the other, on bones."""

    def __init__(self, name):
        self.v, self.f, self.w, self.uv, self.name = [], [], [], [], name

    def rings(self, rings, swatch, weigh, arc=(0.0, 1.0), n=20, close=False, wave=0.0):
        """rings: (z, half width, half depth, centre y). arc: part of the round, 0 = his back, clockwise from above."""
        c = SWATCH[swatch]
        full = arc[1] - arc[0] >= 0.999
        base = len(self.v)
        for j, (z, rx, ry, cy) in enumerate(rings):
            for i in range(n + 1):
                t = (arc[0] + (arc[1] - arc[0]) * i / n) * math.tau
                k = 1.0 + wave * math.sin(t * 7.0) * j / max(len(rings) - 1, 1)
                p = Vector((math.sin(t) * rx * k, cy + math.cos(t) * ry * k, z))
                self.v.append(p)
                self.w.append(weigh(p))
                self.uv.append((c[0] + (c[2] - c[0]) * (0.05 + 0.9 * i / n), 1.0 - (c[1] + (c[3] - c[1]) * (0.05 + 0.9 * j / max(len(rings) - 1, 1)))))
        for j in range(len(rings) - 1):
            for i in range(n):
                a = base + j * (n + 1) + i
                self.f.append((a, a + n + 1, a + n + 2, a + 1))
        if close:
            z, _, _, cy = rings[0]
            self.v.append(Vector((0, cy, z)))
            self.w.append(weigh(self.v[-1]))
            self.uv.append(((c[0] + c[2]) / 2, 1.0 - (c[1] + c[3]) / 2))
            for i in range(n):
                self.f.append((len(self.v) - 1, base + i, base + i + 1))
        assert full or not close

    def make(self, mat, names, thick=0.012):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(self.v, [], self.f)
        uv = me.uv_layers.new(name="UVMap")
        for l in me.loops:
            uv.data[l.index].uv = self.uv[l.vertex_index]
        me.materials.append(mat)
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        for g in names:
            o.vertex_groups.new(name=g)
        for i, w in enumerate(self.w):
            s = sum(w.values())
            for g, k in w.items():
                o.vertex_groups[g].add([i], k / s, "REPLACE")
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        for p in me.polygons:
            p.use_smooth = True
        bpy.context.view_layer.objects.active = o
        s = o.modifiers.new("thick", "SOLIDIFY")
        s.thickness = thick
        s.offset = 1.0
        bpy.ops.object.modifier_apply(modifier="thick")
        return o


def on(bone):
    return lambda p: {bone: 1.0}


def shoulders(p):
    """A cape: the neck of it on the spine, its sides follow the arms a little."""
    k = min(max((abs(p.x) - 0.12) / 0.16, 0.0), 1.0) * 0.55
    side = "clavicle_l" if p.x > 0 else "clavicle_r"
    low = min(max((1.36 - p.z) / 0.35, 0.0), 1.0) * 0.6
    return {"spine_03": 1.0 - k * 0.8 - low * 0.5, side: k + 0.001, "spine_01": low * 0.5 + 0.001}


def skirt(p):
    k = min(max((1.0 - p.z) / 0.45, 0.0), 1.0) * 0.75
    t = min(max(p.x / 0.16 * 0.5 + 0.5, 0.0), 1.0)
    return {"pelvis": 1.0 - k + 0.001, "thigh_l": k * t + 0.001, "thigh_r": k * (1.0 - t) + 0.001}


def things(who):
    s = Sheet(who)
    if who == "hound":
        # Crown, dent and a brim turned up on one side.
        s.rings([(1.842, 0.055, 0.075, -0.03), (1.852, 0.085, 0.105, -0.03), (1.812, 0.100, 0.122, -0.03), (1.728, 0.110, 0.132, -0.03)], "a", on("head"), close=True)
        s.rings([(1.758, 0.112, 0.134, -0.03), (1.731, 0.114, 0.136, -0.03)], "c", on("head"))
        s.rings([(1.731, 0.106, 0.128, -0.03), (1.716, 0.175, 0.200, -0.032), (1.728, 0.225, 0.250, -0.034)], "a", on("head"), n=26)
        # A collar of fur over a short cape, open in front.
        s.rings([(1.545, 0.085, 0.090, 0.000), (1.500, 0.150, 0.125, 0.006), (1.455, 0.165, 0.135, 0.010)], "d", on("spine_03"), arc=(-0.42, 0.42))
        s.rings([(1.500, 0.120, 0.110, 0.004), (1.445, 0.235, 0.150, 0.010), (1.340, 0.290, 0.180, 0.016), (1.180, 0.315, 0.215, 0.024)], "b", shoulders, arc=(-0.36, 0.36), wave=0.03)
    elif who == "eye":
        # A hood that leaves only the face, and a long cloak.
        s.rings([(1.822, 0.020, 0.030, 0.015), (1.808, 0.080, 0.100, 0.000), (1.758, 0.120, 0.146, -0.010), (1.690, 0.135, 0.162, -0.010), (1.600, 0.130, 0.150, 0.005), (1.520, 0.150, 0.130, 0.012)], "a", on("head"), arc=(-0.395, 0.395), n=24)
        s.rings([(1.824, 0.001, 0.001, 0.010), (1.808, 0.082, 0.104, -0.004)], "a", on("head"))
        s.rings([(1.530, 0.120, 0.110, 0.004), (1.450, 0.240, 0.155, 0.010), (1.330, 0.300, 0.190, 0.018), (1.140, 0.325, 0.225, 0.030), (0.900, 0.330, 0.250, 0.045)], "b", shoulders, arc=(-0.40, 0.40), wave=0.05, n=26)
        s.rings([(1.456, 0.246, 0.160, 0.010), (1.400, 0.284, 0.180, 0.013)], "c", shoulders, arc=(-0.40, 0.40), n=26)
    else:
        # The coat below the belt, wide epaulettes, a high red collar, and the band on the helmet.
        s.rings([(1.030, 0.185, 0.150, 0.010), (0.900, 0.225, 0.190, 0.010), (0.700, 0.255, 0.225, 0.012), (0.480, 0.280, 0.250, 0.016)], "a", skirt, arc=(-0.46, 0.46), n=28, wave=0.03)
        s.rings([(1.545, 0.088, 0.092, -0.010), (1.485, 0.108, 0.108, -0.002)], "c", on("spine_03"), arc=(-0.45, 0.45))
        s.rings([(1.500, 0.120, 0.105, 0.004), (1.462, 0.225, 0.130, 0.004), (1.405, 0.272, 0.135, 0.004)], "d", shoulders, arc=(-0.5, 0.5), n=26)
    return s


def build(who):
    look = LOOK[who]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(WHO, look["of"] + ".glb"))
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    body = next(o for o in bpy.data.objects if o.type == "MESH" and o.vertex_groups)
    for o in list(bpy.data.objects):
        if o not in (rig, body):
            bpy.data.objects.remove(o)
    img = bpy.data.images[look["of"]]
    if who != "wall":
        bm = bmesh.new()
        bm.from_mesh(body.data)
        uv = bm.loops.layers.uv.active
        c = CELL["cap"]
        dead = []
        for f in bm.faces:
            u = sum(l[uv].uv.x for l in f.loops) / len(f.loops)
            v = 1.0 - sum(l[uv].uv.y for l in f.loops) / len(f.loops)
            if c[0] < u < c[2] and c[1] < v < c[3]:
                dead.append(f)
        print(who, "cap", len(dead))
        bmesh.ops.delete(bm, geom=dead, context="FACES")
        bm.to_mesh(body.data)
        bm.free()
    top = max((rig.matrix_world @ v.co).z for v in body.data.vertices)
    print(who, "top", round(top, 3))
    img = paint(img, who, look)
    path = os.path.join(WHO, who + ".png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    m = body.data.materials[0]
    m.name = who
    for n in m.node_tree.nodes:
        if n.type == "TEX_IMAGE":
            n.image = img
    names = [g.name for g in body.vertex_groups]
    s = things(who)
    if who == "wall":
        ring = [v.co for v in body.data.vertices if v.co.z > top - 0.14]
        rx = max(abs(p.x) for p in ring)
        ys = [p.y for p in ring]
        z = top - 0.125
        mid = (max(ys) + min(ys)) / 2
        ry = (max(ys) - min(ys)) / 2
        s.rings([(z + 0.018, rx * 0.985, ry * 0.985, mid), (z - 0.016, rx * 1.01, ry * 1.01, mid)], "b", on("head"), n=26)
    o = s.make(m, names)
    if o.data.uv_layers[0].name != body.data.uv_layers[0].name:
        o.data.uv_layers[0].name = body.data.uv_layers[0].name
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    body.name = body.data.name = "Body"
    if len(sys.argv) > 1 and sys.argv[1] != "-":
        photo(sys.argv[1], who)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    body.select_set(True)
    to = os.path.join(WHO, who + ".glb")
    bpy.ops.export_scene.gltf(filepath=to, use_selection=True, export_animations=False, export_yup=True, export_image_format="JPEG", export_jpeg_quality=90,
                              export_skins=True, export_def_bones=False, export_rest_position_armature=True)
    os.remove(path)
    print("BUILT", who, len(body.data.polygons), os.path.getsize(to) // 1024, "KB")


def photo(folder, who):
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = 16
    s.render.resolution_x, s.render.resolution_y = 420, 620
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.55, 0.6, 1)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3
    sun.rotation_euler = (0.9, 0.2, 0.5)
    s.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 70
    s.collection.objects.link(cam)
    s.camera = cam
    for i, (at, to) in enumerate([((0.9, -4.6, 1.6), (0, 0, 0.95)), ((-1.5, 4.2, 1.8), (0, 0, 1.0)), ((0.6, -3.0, 4.6), (0, 0, 1.0))]):
        cam.location = at
        cam.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        s.render.filepath = os.path.join(folder, "%s%d.png" % (who, i))
        bpy.ops.render.render(write_still=True)


for w in (sys.argv[2:] or LOOK):
    build(w)
