"""Mourad in the uniform of the army: the soldier's clothes and helmet with Mourad's own head and hands.

python3 tools/blender/dress_hero.py [picture folder]        needs only bpy; reads soldier.glb and mourad.glb of art/people

Both were built on the same body and the same skeleton, and in both the upper left quarter of the picture is skin."""
import math
import os
import sys

import bpy
import bmesh
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
WHO = os.path.join(ROOT, "art", "people")
SIDE = 2048


def person(name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(WHO, name + ".glb"))
    new = [o for o in bpy.data.objects if o not in before]
    rig = next(o for o in new if o.type == "ARMATURE")
    body = next(o for o in new if o.type == "MESH" and o.vertex_groups)
    for o in new:
        if o not in (rig, body):
            bpy.data.objects.remove(o)
    return rig, body, bpy.data.images[name]


def keep(body, skin):
    """Leaves only the skin, or everything but the skin. Told apart by where a face lies in the picture."""
    bm = bmesh.new()
    bm.from_mesh(body.data)
    uv = bm.loops.layers.uv.active
    dead = []
    for f in bm.faces:
        u = sum(l[uv].uv.x for l in f.loops) / len(f.loops)
        v = sum(l[uv].uv.y for l in f.loops) / len(f.loops)
        c = f.calc_center_median()
        # His legs and belly would show through these clothes in places.
        if (u < 0.5 and v > 0.5) != skin or skin and c.z < 1.15 and abs(c.x) < 0.36:
            dead.append(f)
    print(body.name, "skin" if skin else "clothes", len(bm.faces) - len(dead))
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bm.to_mesh(body.data)
    bm.free()


def pixels(img, side):
    c = img.copy()
    if c.size[0] != side:
        c.scale(side, side)
    a = np.empty(side * side * 4, dtype=np.float32)
    c.pixels.foreach_get(a)
    return a.reshape(side, side, 4)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rig, clothes, cloth_pic = person("soldier")
    rig2, skin, skin_pic = person("mourad")
    keep(clothes, False)
    keep(skin, True)
    out = pixels(cloth_pic, SIDE)
    own = pixels(skin_pic, SIDE)
    half = SIDE // 2
    # Rows run from the bottom: the upper left quarter is the skin.
    out[half:, :half] = own[half:, :half]
    img = bpy.data.images.new("mourad_army", SIDE, SIDE)
    img.pixels.foreach_set(out.ravel())
    path = os.path.join(WHO, "mourad_army.png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    m = clothes.data.materials[0]
    m.name = "mourad_army"
    for n in m.node_tree.nodes:
        if n.type == "TEX_IMAGE":
            n.image = img
    skin.data.materials.clear()
    skin.data.materials.append(m)
    # The same bones under both: the skin moves over to the soldier's.
    for g in skin.vertex_groups:
        assert g.name in rig.data.bones, g.name
    bpy.ops.object.select_all(action="DESELECT")
    skin.select_set(True)
    clothes.select_set(True)
    bpy.context.view_layer.objects.active = clothes
    bpy.ops.object.join()
    bpy.data.objects.remove(rig2)
    clothes.name = clothes.data.name = "Body"
    if len(sys.argv) > 1:
        look(sys.argv[1])
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    clothes.select_set(True)
    to = os.path.join(WHO, "mourad_army.glb")
    bpy.ops.export_scene.gltf(filepath=to, use_selection=True, export_animations=False, export_yup=True, export_image_format="JPEG", export_jpeg_quality=90,
                              export_skins=True, export_def_bones=False, export_rest_position_armature=True)
    os.remove(path)
    print("BUILT mourad_army", len(clothes.data.polygons), os.path.getsize(to) // 1024, "KB")


def look(folder):
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = 24
    s.render.resolution_x, s.render.resolution_y = 700, 900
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
    from mathutils import Vector
    for i, (at, to) in enumerate([((0.9, -4.2, 1.5), (0, 0, 0.95)), ((0.35, -1.2, 1.7), (0, 0, 1.6)), ((-1.5, 3.8, 1.5), (0, 0, 1.0))]):
        cam.location = at
        cam.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        s.render.filepath = os.path.join(folder, "army%d.png" % i)
        bpy.ops.render.render(write_still=True)


main()
