"""Photographs real scanned plants once, so a whole tree on the phone is a few dozen flat leaves of them.

    python3 tools/blender/bake_cards.py [name ...]
Each picture: colour with the outline in alpha, lit flat. Saved to art/cards/.
"""
import math
import os
import sys
sys.path.insert(0, os.path.dirname(__file__))
import bpy
from mathutils import Vector
from fetch_props import fetch
from PIL import Image
import numpy as np
from scipy.ndimage import uniform_filter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "art", "cards")
os.makedirs(OUT, exist_ok=True)

# name: (poly haven id, turn round z, height of the camera in degrees, part of the plant shown, which object)
CARDS = {
    "pine_a": ("pine_sapling_small", 20, 25, 1.0, 0),
    "pine_b": ("pine_sapling_small", 140, 70, 1.0, 1),
    "bush_a": ("searsia_lucida", 0, 25, 1.0, 0),
    "bush_b": ("searsia_lucida", 60, 75, 1.0, 1),
    "tuft_a": ("grass_medium_01", 40, 6, 1.0, 8),
    "tuft_b": ("grass_medium_01", 0, 6, 1.0, 1),
}


def shoot(name, pid, yaw, el, part, which, side=512):
    src = fetch(pid)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    ms = sorted([o for o in bpy.data.objects if o.type == "MESH"], key=lambda o: o.name)
    print("CARD", name, [(o.name, tuple(round(v, 2) for v in o.dimensions)) for o in ms])
    keep = ms[which % len(ms)]
    for o in ms:
        o.hide_render = o is not keep
    bpy.context.view_layer.update()
    pts = [keep.matrix_world @ Vector(c) for c in keep.bound_box]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    c = (lo + hi) / 2
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = 24
    s.cycles.use_denoising = False
    s.cycles.transparent_max_bounces = 24
    s.render.film_transparent = True
    s.render.resolution_x = s.render.resolution_y = side * 2
    s.view_settings.view_transform = "Standard"
    yawr, elr = math.radians(yaw), math.radians(el)
    d = Vector((math.sin(yawr) * math.cos(elr), -math.cos(yawr) * math.cos(elr), math.sin(elr)))
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    q = (-d).to_track_quat("-Z", "Y")
    r = [q.inverted() @ (p - c) for p in pts]
    cam.ortho_scale = max(max(abs(p.x) for p in r), max(abs(p.y) for p in r)) * 2 * part
    co = bpy.data.objects.new("c", cam)
    co.location = c + d * 10
    co.rotation_euler = q.to_euler()
    cam.clip_end = 50
    s.collection.objects.link(co)
    s.camera = co
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (1, 1, 1, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 1.15
    tmp = "/tmp/card.png"
    s.render.filepath = tmp
    bpy.ops.render.render(write_still=True)
    im = Image.open(tmp).convert("RGBA")
    # Crop to the plant, then square it again.
    box = im.getchannel("A").point(lambda v: 255 if v > 60 else 0).getbbox()
    im = im.crop(box)
    im = im.resize((side, side), Image.LANCZOS)
    a = np.asarray(im).astype(float)
    # Bleed the leaf colour outwards: no pale rim once the texture is shrunk.
    rgb, al = a[..., :3], a[..., 3:] / 255
    acc, wt = rgb * al, al.copy()
    for r_ in (2, 5, 12, 40):
        b = uniform_filter(acc, (2 * r_ + 1, 2 * r_ + 1, 1))
        bw = uniform_filter(wt, (2 * r_ + 1, 2 * r_ + 1, 1))
        fill = b / np.maximum(bw, 1e-4)
        acc = np.where(wt > 0.4, acc, fill)
        wt = np.where(wt > 0.4, wt, (bw > 1e-3) * 1.0)
    out = np.concatenate([np.where(al > 0.4, rgb, acc), np.clip(al * 1.6, 0, 1) * 255], -1)
    Image.fromarray(np.clip(out, 0, 255).astype("uint8")).save(f"{OUT}/{name}.png")


if __name__ == "__main__":
    for n in sys.argv[1:] or CARDS:
        shoot(n, *CARDS[n])
