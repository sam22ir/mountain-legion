"""How much sky every spot of the valley floor sees, where it is wet and where wheels have pressed it.

    godot --headless -s tools/godot/bake_world.gd     # writes build/layout.json
    python3 tools/blender/bake_ground.py [mountain]   # writes world/detail.png (r sky, g wet, b pressed)
"""
import json
import math
import os
import random
import sys
import numpy as np
import bpy
from mathutils import Matrix
from PIL import Image
from scipy.ndimage import gaussian_filter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PART = "_mountain" if "mountain" in sys.argv else ""
L = json.load(open(f"{ROOT}/build/layout{PART}.json"))
W, D = map(int, L["size"])
X0, Z0 = L["origin"]
PX = 8
TMP = f"{ROOT}/build/sky{PART}.exr"


def sky():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    flat = bpy.data.materials.new("black")
    # The ground, one square to the metre, just as the game has it.
    h = np.array(L["heights"], np.float32).reshape(D, W)
    v = [(X0 + x, -(Z0 + z), float(h[z, x])) for z in range(D) for x in range(W)]
    f = [(z * W + x, (z + 1) * W + x, (z + 1) * W + x + 1, z * W + x + 1) for z in range(D - 1) for x in range(W - 1)]
    me = bpy.data.meshes.new("ground")
    me.from_pydata(v, [], f)
    me.shade_smooth()
    g = bpy.data.objects.new("ground", me)
    sc.collection.objects.link(g)
    m = bpy.data.materials.new("sky")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out, em = nt.nodes.new("ShaderNodeOutputMaterial"), nt.nodes.new("ShaderNodeEmission")
    near, far = nt.nodes.new("ShaderNodeAmbientOcclusion"), nt.nodes.new("ShaderNodeAmbientOcclusion")
    near.samples, near.inputs["Distance"].default_value = 16, 0.55
    far.samples, far.inputs["Distance"].default_value = 16, 2.2
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    nt.links.new(near.outputs["AO"], mul.inputs[0])
    nt.links.new(far.outputs["AO"], mul.inputs[1])
    nt.links.new(mul.outputs[0], em.inputs[0])
    nt.links.new(em.outputs[0], out.inputs[0])
    me.materials.append(m)
    known = {}
    turn = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    for name, t in L["things"]:
        if name.split("/")[1].startswith(("wire", "mast", "washing", "tuft", "flower")):
            continue
        if name not in known:
            bpy.ops.object.select_all(action="DESELECT")
            bpy.ops.import_scene.gltf(filepath=f"{ROOT}/art/{name}.glb")
            o = next(q for q in bpy.context.selected_objects if q.type == "MESH")
            mesh = o.data
            mesh.transform(o.matrix_world)
            for q in list(bpy.context.selected_objects):
                bpy.data.objects.remove(q)
            for i in range(len(mesh.materials)):
                mesh.materials[i] = flat
            known[name] = mesh
        o = bpy.data.objects.new(name, known[name])
        o.visible_camera = False
        sc.collection.objects.link(o)
        M = Matrix(((t[0], t[3], t[6], t[9]), (t[1], t[4], t[7], t[10]), (t[2], t[5], t[8], t[11]), (0, 0, 0, 1)))
        o.matrix_world = turn @ M @ turn.inverted()
    c = bpy.data.cameras.new("c")
    c.type = "ORTHO"
    c.ortho_scale = max(W, D)
    c.clip_end = 500
    co = bpy.data.objects.new("c", c)
    co.location = (X0 - 0.25 + W / 2, -(Z0 - 0.25 + D / 2), 200)
    sc.collection.objects.link(co)
    sc.camera = co
    r = sc.render
    r.engine = "CYCLES"
    r.resolution_x, r.resolution_y = W * PX, D * PX
    r.image_settings.file_format = "OPEN_EXR"
    r.filepath = TMP
    sc.cycles.samples = 6
    sc.cycles.use_denoising = False
    sc.cycles.max_bounces = 0
    sc.view_settings.view_transform = "Raw"
    bpy.ops.render.render(write_still=True)


def read():
    im = bpy.data.images.load(TMP)
    a = np.empty(im.size[0] * im.size[1] * 4, np.float32)
    im.pixels.foreach_get(a)
    return a.reshape(im.size[1], im.size[0], 4)[::-1, :, 0].copy()


yy, xx = np.mgrid[0:D * PX, 0:W * PX].astype(np.float32)
GX, GZ = X0 - 0.25 + (xx + 0.5) / PX, Z0 - 0.25 + (yy + 0.5) / PX


def noise(scale, seed):
    n = np.random.default_rng(seed).normal(size=GX.shape).astype(np.float32)
    n = gaussian_filter(n, scale * PX)
    return n / n.std()


def plants(a):
    """Bushes, trunks and stones too small for the picture above: a soft dark patch each."""
    kinds = {"bush_a": (0.95, 0.62), "bush_b": (0.75, 0.55), "cactus_a": (0.85, 0.6), "cactus_b": (0.7, 0.6), "tuft_a": (0.42, 0.22), "tuft_b": (0.42, 0.16), "tuft_c": (0.28, 0.20),
             "rock_a": (0.16, 0.6), "rock_b": (0.16, 0.6), "olive_a": (0.75, 0.6), "olive_b": (0.7, 0.6), "pine_a": (0.8, 0.6), "pine_b": (0.7, 0.6), "pine_c": (0.8, 0.6)}
    wide = {"olive_a": 2.6, "olive_b": 2.2, "pine_a": 3.0, "pine_b": 2.6, "pine_c": 3.2}
    for k, list_ in L["plants"].items():
        if k not in kinds:
            continue
        for x, z, s in list_:
            for rad, dark in ((kinds[k][0] * s, kinds[k][1]),) + (((wide[k] * s, 0.30),) if k in wide else ()):
                px, pz, pr = (x - X0 + 0.25) * PX, (z - Z0 + 0.25) * PX, rad * PX * 1.35
                x0, x1, z0, z1 = max(int(px - pr), 0), min(int(px + pr) + 2, W * PX), max(int(pz - pr), 0), min(int(pz + pr) + 2, D * PX)
                if x1 <= x0 or z1 <= z0:
                    continue
                d = np.hypot(xx[z0:z1, x0:x1] + 0.5 - px, yy[z0:z1, x0:x1] + 0.5 - pz) / pr
                a[z0:z1, x0:x1] *= 1 - dark * np.clip(1 - d, 0, 1) ** 1.3
    return a


def along(line):
    """Distance to the line, which side of it, and how far along."""
    # Nobody walks or drives in corners.
    for _ in range(3):
        line = [line[0]] + [q for a, b in zip(line, line[1:]) for q in ([a[0] * .75 + b[0] * .25, a[1] * .75 + b[1] * .25], [a[0] * .25 + b[0] * .75, a[1] * .25 + b[1] * .75])] + [line[-1]]
    best = np.full(GX.shape, 1e9, np.float32)
    side, run = np.zeros_like(best), np.zeros_like(best)
    total = 0.0
    for (ax, az), (bx, bz) in zip(line, line[1:]):
        dx, dz = bx - ax, bz - az
        n = math.hypot(dx, dz)
        t = np.clip(((GX - ax) * dx + (GZ - az) * dz) / (n * n), 0, 1)
        px, pz = GX - ax - t * dx, GZ - az - t * dz
        d = np.hypot(px, pz)
        w = d < best
        best[w] = d[w]
        side[w] = np.sign(px * dz - pz * dx)[w]
        run[w] = (total + t * n)[w]
        total += n
    return best, side, run


def main():
    if "--keep" not in sys.argv:
        sky()
    a = np.clip(read(), 0, 1)
    a = np.clip(a * 1.08, 0, 1) ** 0.85
    a = gaussian_filter(plants(a), 0.7)
    # The water line of the stream.
    x = GX
    river = 47.5 + np.sin(x * 0.045) * 5 + np.sin(x * 0.017 + 1) * 4 - (math.sin(0.36) * 5 + math.sin(8 * 0.017 + 1) * 4)
    mid = river + np.sin(x * 0.33) * 0.9 + np.sin(x * 0.11 + 2) * 0.8
    far = np.abs(GZ - mid) - (1.35 + 0.55 * np.sin(x * 0.21 + 1) + 0.3 * np.sin(x * 0.67)) + noise(0.35, 1) * 0.16
    wet = np.clip(1 - far / 0.9, 0, 1) ** 1.2
    if PART:
        far = along(L["water"])[0] - 1.6 + noise(0.35, 1) * 0.16
        wet = np.clip(1 - far / 0.9, 0, 1) ** 1.2
        worn = np.zeros_like(a)
        for line, wide, deep in ((L["track"], 0.8, 0.6), (L["trails"], 0.8, 0.6), (L["falls"], 0.45, 0.5), (L["ledge"], 0.45, 0.45), (L["beyond"], 0.5, 0.5)):
            d = along(line)[0] + noise(1.2, 5) * 0.14
            worn = np.maximum(worn, np.clip(1.3 - d / wide, 0, 1) * deep * np.clip(0.8 + noise(0.8, 12) * 0.3, 0.1, 1))
        for x0, z0, rad in ((-9, -67, 16), (19, -13, 10), (-44, 102, 7)):
            inside = np.clip((rad - np.hypot(GX - x0, GZ - z0)) / 4, 0, 1)
            worn = np.maximum(worn, inside * np.clip(noise(1.1, 7) * 0.45 + 0.30, 0, 0.85))
        # Little moonlight reaches the bottom of the gorge.
        gorge = -91 + (np.sin(GX * 0.07) * 4 + np.sin(GX * 0.031 + 2) * 3) * np.clip((np.abs(GX + 8) - 5) / 17, 0, 1)
        a = a * (1 - 0.72 * np.clip((7.2 - np.abs(GZ - gorge)) / 3.4, 0, 1))
        return save(a, wet, worn)
    # Wheels: two pairs of ruts that wander a little, with the bars of the tread in them.
    d, side, run = along(L["road"])
    off = d * side + noise(6.0, 2) * 0.10
    worn = np.zeros_like(a)
    for shift, deep in ((0.0, 1.0), (0.55, 0.55), (-0.4, 0.4)):
        for w in (-0.86, 0.86):
            q = off - w - shift
            rut = np.clip(1.25 - np.abs(q) / 0.20, 0, 1)
            tread = 0.72 + 0.28 * np.sign(np.sin(run * math.tau / 0.26 + np.abs(q) * 14))
            worn = np.maximum(worn, rut * tread * deep * np.clip(0.75 + noise(1.6, 3) * 0.35, 0, 1))
    # Boots: the paths, and the ground men cross all day in the outpost.
    for line, wide, deep in ((L["track"], 0.75, 0.55), (L["trails"], 0.45, 0.5)):
        d = along(line)[0] + noise(1.2, 5) * 0.14
        worn = np.maximum(worn, np.clip(1.3 - d / wide, 0, 1) * deep * np.clip(0.8 + noise(0.8, 12) * 0.3, 0.1, 1))
    inside = np.clip(np.minimum.reduce([GX - 9, 53 - GX, GZ + 87, -41 - GZ]) / 2, 0, 1)
    worn = np.maximum(worn, inside * np.clip(noise(1.1, 7) * 0.45 + 0.30, 0, 0.85))
    for pts in ([[25, -42], [27, -52], [27, -68], [20, -78]], [[34, -45], [37, -54], [31, -62], [24, -66]], [[31, -62], [42, -60], [44, -70], [38, -78]], [[16, -50], [22, -58], [31, -62]]):
        d = along(pts)[0] + noise(1.0, 9) * 0.18
        worn = np.maximum(worn, np.clip(1.25 - d / 0.55, 0, 1) * np.clip(0.5 + noise(0.9, 11) * 0.25, 0.1, 0.8))
    save(a, wet, worn)


def save(a, wet, worn):
    worn *= np.clip(a * 1.3, 0, 1)
    out = np.stack([a, wet, np.clip(worn, 0, 1)], 2)
    Image.fromarray((out * 255 + 0.5).astype(np.uint8)).save(f"{ROOT}/world/detail{PART}.png", optimize=True)
    print("DETAIL", out.reshape(-1, 3).mean(0).round(3))


main()
