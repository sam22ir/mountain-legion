"""Fetches CC0 scans from Poly Haven and cuts them down to what a phone can draw.

    python3 tools/blender/fetch_props.py [name ...]
"""
import json
import os
import sys
import urllib.request
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CACHE = os.environ.get("CACHE", "/home/claude/dl/ph")
OUT = os.path.join(ROOT, "art", "props")
os.makedirs(OUT, exist_ok=True)

# poly haven id: (our name, triangles, texture side, use normal map)
PROPS = {
    "bolt_action_rifle_7_62": ("rifle_scan", 2600, 512, True),
    "wooden_military_crate": ("crate_ammo", 900, 512, True),
    "wooden_crate_01": ("crate_wood", 500, 512, True),
    "medical_box": ("medical_box", 500, 256, True),
    "ammo_box": ("ammo_box", 700, 256, True),
    "vintage_radio_transceiver": ("radio", 2400, 512, True),
    "stone_fire_pit": ("fire_pit", 1200, 512, True),
    "Barrel_01": ("barrel", 700, 512, True),
    "metal_jerrycan_green": ("jerrycan", 900, 256, True),
    "wooden_picnic_table": ("table", 900, 512, True),
    "Lantern_01": ("lantern", 1600, 256, True),
    "stick_grenade": ("grenade", 500, 256, True),
    "old_tyre": ("tyre", 700, 256, True),
    "wicker_basket_01": ("basket", 1200, 256, True),
    "ceramic_vase_03": ("jar", 700, 256, True),
    "wooden_bucket_01": ("bucket", 700, 256, True),
    "namaqualand_boulder_02": ("boulder_a", 1100, 512, True),
    "namaqualand_boulder_03": ("boulder_b", 1000, 512, True),
    "namaqualand_boulder_05": ("boulder_c", 1000, 512, True),
    "namaqualand_boulder_06": ("boulder_d", 1100, 512, True),
    "rock_07": ("rock_a", 500, 512, True),
    "rock_09": ("rock_b", 500, 512, True),
    "namaqualand_cliff_01": ("cliff_a", 3000, 1024, True),
    "namaqualand_cliff_02": ("cliff_b", 3500, 1024, True),
    "dead_tree_trunk": ("dead_trunk", 1800, 512, True),
    "tree_stump_01": ("stump", 900, 512, True),
    "shrub_03": ("shrub_a", 2600, 512, False),
    "shrub_sorrel_01": ("shrub_b", 1700, 512, False),
    "rusted_spade_01": ("spade", 700, 256, True),
    "old_military_compressor": ("compressor", 3000, 512, True),
    # What stands in the houses and streets of the open world.
    "old_bed_frame": ("bed", 900, 256, True),
    "wooden_bookshelf_worn": ("shelf", 500, 256, True),
    "painted_wooden_chair_01": ("chair", 600, 256, True),
    "barrel_stove": ("stove", 900, 256, True),
    "street_lamp_01": ("street_lamp", 1000, 256, True),
    "painted_wooden_bench": ("bench", 600, 256, True),
    "russian_food_cans_01": ("cans", 700, 256, True),
    "vintage_suitcase": ("suitcase", 700, 256, True),
    "wooden_ladder": ("ladder", 400, 256, True),
}


# What can be opened: the body, and by itself every door, drawer and lid, each with its hinge at its own origin.
# They are called <name>__o (body), <name>__a, <name>__b; the closed ones of the two valleys keep their plain names. The hinges are in scripts/search.gd.
# id: (our name, size, triangles of the body and of a part, texture side, {part: node}, nodes left out)
PARTED = {
    "painted_wooden_cabinet": ("cabinet", 1.0, 560, 130, 512, {"a": "painted_wooden_cabinet_door_02", "b": "painted_wooden_cabinet_door_01"}, ()),
    "painted_wooden_cabinet_02": ("dresser", 0.82, 480, 170, 512, {"a": "painted_wooden_cabinet_02_door", "b": "painted_wooden_cabinet_02_drawer"}, ()),
    "vintage_wooden_drawer_01": ("drawers", 0.68, 700, 170, 512, {"a": "vintage_wooden_drawer_01_drawer02", "b": "vintage_wooden_drawer_01_drawer06"}, ()),
    "painted_wooden_nightstand": ("nightstand", 0.95, 180, 200, 256, {"a": "painted_wooden_nightstand_drawer"}, ()),
    "metal_office_desk": ("desk", 0.92, 700, 120, 256, {"a": "metal_office_desk_drawer_01", "b": "metal_office_desk_drawer_05"}, ()),
    "metal_toolbox": ("toolbox", 1.25, 420, 260, 256, {"a": "metal_toolbox_lid"}, ()),
    "wooden_military_crate": ("crate_ammo", 1.0, 700, 260, 512, {"a": "wooden_military_crate_lid"}, ()),
    "old_military_crate": ("crate_old", 1.0, 700, 260, 512, {"a": "old_military_crate_lid_a"}, ("_b",)),
    "wooden_crate_01": ("crate_wood", 1.0, 420, 140, 512, {"a": "wooden_crate_01_lid"}, ()),
    "medical_box": ("medical_box", 1.0, 360, 200, 256, {"a": "medical_box_lid"}, ()),
}


def get(url, path):
    if os.path.exists(path):
        return path
    os.makedirs(os.path.dirname(path), exist_ok=True)
    req = urllib.request.Request(url, headers={"User-Agent": "mountain-legion-build"})
    with urllib.request.urlopen(req, timeout=120) as r, open(path + ".part", "wb") as f:
        f.write(r.read())
    os.rename(path + ".part", path)
    return path


def fetch(pid):
    files = json.load(open(get("https://api.polyhaven.com/files/" + pid, f"{CACHE}/{pid}/files.json")))
    g = files["gltf"]["1k"]["gltf"]
    main = get(g["url"], f"{CACHE}/{pid}/{pid}.gltf")
    for rel, inc in g["include"].items():
        get(inc["url"], f"{CACHE}/{pid}/{rel}")
    return main


def parted(pid):
    name, size, body, part, side, parts, out = PARTED[pid]
    of = {v: k for k, v in parts.items()}
    names = lambda: [o for o in bpy.data.objects if o.type == "MESH"]
    where = {}
    for key in [None] + list(parts):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=fetch(pid))
        bpy.context.view_layer.update()
        shift = Vector((0, 0, 0))
        if pid == "old_military_crate":
            shift = Vector((0.5, 0, 0))
        for o in names():
            n = o.name.split(".")[0]
            if any(n.endswith(q) for q in out) or (n in of if key is None else n != parts[key]):
                bpy.data.objects.remove(o)
        for o in names():
            at = (o.matrix_world.translation + shift) * size if key else Vector((0, 0, 0))
            m = o.matrix_world.copy()
            o.parent = None
            if key:
                m.translation = (0, 0, 0)
                # Blender stands on z, the game on y.
                where[key] = [round(at.x, 3), round(at.z, 3), round(-at.y, 3)]
            else:
                m.translation += shift
            o.matrix_world = Matrix.Scale(size, 4) @ m
        build(pid, name + "__" + (key or "o"), part if key else body, side, True, names())
    print("PARTS", name, where, flush=True)


def build(pid, name, budget, side, normal, meshes=None):
    if meshes is None:
        src = fetch(pid)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=src)
        meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in meshes:
        o.data = o.data.copy()
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    if len(meshes) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    for x in list(bpy.data.objects):
        if x is not o:
            bpy.data.objects.remove(x)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if n > budget:
        # Scans carry split vertices along their seams: weld first so nothing tears open.
        w = o.modifiers.new("w", "WELD")
        w.merge_threshold = 0.0002
        bpy.ops.object.modifier_apply(modifier="w")
        d = o.modifiers.new("d", "DECIMATE")
        d.ratio = budget / n
        bpy.ops.object.modifier_apply(modifier="d")
    for m in o.data.materials:
        nt = m.node_tree
        b = next((k for k in nt.nodes if k.type == "BSDF_PRINCIPLED"), None)
        if not b:
            continue
        for sock in ("Metallic", "Roughness"):
            for l in list(b.inputs[sock].links):
                nt.links.remove(l)
        b.inputs["Metallic"].default_value = 0.0
        b.inputs["Roughness"].default_value = 0.55 if name in ("rifle_scan", "radio", "ammo_box", "lantern") else 0.9
        if not normal:
            for l in list(b.inputs["Normal"].links):
                nt.links.remove(l)
        for k in list(nt.nodes):
            if k.type == "TEX_IMAGE" and k.image and max(k.image.size) > side:
                k.image.scale(side, side)
            if name == "barrel" and k.type == "TEX_IMAGE" and "diff" in k.image.name.lower():
                # The scan is bright red; the army's drums are green.
                import numpy as np
                px = np.array(k.image.pixels[:]).reshape(-1, 4)
                lum = px[:, :3].max(axis=1, keepdims=True)
                px[:, :3] = lum * np.array([[0.34, 0.37, 0.22]])
                k.image.pixels[:] = px.ravel()
    o.name = name
    o.data.name = name
    path = f"{OUT}/{name}.glb"
    alpha = any(getattr(m, "surface_render_method", "") == "BLENDED" or name.startswith("shrub") for m in o.data.materials)
    bpy.ops.export_scene.gltf(filepath=path, export_animations=False, export_image_format="AUTO" if alpha else "JPEG", export_jpeg_quality=88)
    t = sum(len(p.vertices) - 2 for p in o.data.polygons)
    print("PROP", name, t, "tris", os.path.getsize(path) // 1024, "KB", "size", tuple(round(v, 2) for v in o.dimensions), "mats", len(o.data.materials))


if __name__ == "__main__":
    want = sys.argv[1:]
    for pid, (name, budget, side, normal) in PROPS.items():
        if want and name not in want and pid not in want:
            continue
        try:
            build(pid, name, budget, side, normal)
        except Exception as e:
            print("PROP FAILED", pid, e)
    for pid, q in PARTED.items():
        if not want or q[0] in want or pid in want:
            try:
                parted(pid)
            except Exception as e:
                print("PROP FAILED", pid, e)
