"""The guns and the knife, all pointing down -Z in the game with the trigger at the origin."""
import math
import os
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "art", "props")


def mat(name, rgb, rough, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[c ** 2.2 for c in rgb], 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


def save(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
    if len(bpy.context.selected_objects) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.name = o.data.name = name
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_animations=False, export_image_format="JPEG", export_jpeg_quality=88)
    print("GUN", name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 3) for v in o.dimensions])


def box(size, at, m, bevel=0.003, rot=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at)
    o = bpy.context.object
    o.scale = size
    if rot:
        o.rotation_euler = rot
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    b = o.modifiers.new("b", "BEVEL")
    b.width = bevel
    b.segments = 1
    bpy.ops.object.modifier_apply(modifier="b")
    o.data.materials.append(m)
    return o


def tube(r, a, b, m, n=10):
    a, b = Vector(a), Vector(b)
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=(b - a).length, vertices=n, location=(a + b) / 2)
    o = bpy.context.object
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = (b - a).to_track_quat("Z", "Y")
    for p in o.data.polygons:
        p.use_smooth = len(p.vertices) == 4
    o.data.materials.append(m)
    return o


def rifle():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{ROOT}/art/src/rifle_scan.glb")
    o = next(x for x in bpy.data.objects if x.type == "MESH")
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for x in list(bpy.data.objects):
        if x is not o:
            bpy.data.objects.remove(x)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    seen, dead = set(), []
    for f in bm.faces:
        if f in seen:
            continue
        isl, stack = [], [f]
        seen.add(f)
        while stack:
            g = stack.pop()
            isl.append(g)
            for v in g.verts:
                for h in v.link_faces:
                    if h not in seen:
                        seen.add(h)
                        stack.append(h)
        c = sum((g.calc_center_median() for g in isl), Vector()) / len(isl)
        # Plain service rifle: no scope, no long magazine, no loose round.
        if -0.30 < c.x < -0.13 and (c.z > 0.042 or c.z < -0.03) and not (-0.33 < c.x < -0.245 and c.z < 0):
            dead += isl
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bmesh.ops.transform(bm, matrix=Matrix.Rotation(math.pi / 2, 4, "Z") @ Matrix.Translation((0.285, 0, 0.0)), verts=bm.verts)
    bm.to_mesh(o.data)
    bm.free()
    save("rifle")


def smg():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel = mat("steel", (0.20, 0.21, 0.22), 0.45, 0.5)
    dark = mat("dark", (0.13, 0.13, 0.13), 0.6)
    box((0.036, 0.25, 0.050), (0, 0.06, 0.035), steel)
    tube(0.020, (0, 0.18, 0.04), (0, 0.33, 0.04), dark)
    tube(0.010, (0, 0.33, 0.04), (0, 0.40, 0.04), steel)
    box((0.028, 0.045, 0.19), (0, 0.15, -0.07), dark)
    box((0.030, 0.052, 0.05), (0, 0.15, -0.005), steel)
    box((0.028, 0.040, 0.10), (0, -0.035, -0.035), dark, rot=(-0.25, 0, 0))
    for x in (-0.016, 0.016):
        tube(0.0045, (x, -0.06, 0.05), (x, -0.27, 0.035), steel, 6)
    tube(0.0045, (-0.016, -0.27, 0.035), (-0.016, -0.28, -0.06), steel, 6)
    tube(0.0045, (0.016, -0.27, 0.035), (0.016, -0.28, -0.06), steel, 6)
    tube(0.0045, (-0.016, -0.28, -0.06), (0.016, -0.28, -0.06), steel, 6)
    box((0.006, 0.006, 0.014), (0, 0.31, 0.066), dark, 0.001)
    save("smg")


def lmg():
    """A light machine gun with a curved magazine on top and its legs folded forward."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel = mat("steel", (0.17, 0.18, 0.19), 0.45, 0.5)
    dark = mat("dark", (0.11, 0.11, 0.11), 0.6)
    wood = mat("wood", (0.36, 0.22, 0.12), 0.55)
    box((0.046, 0.40, 0.065), (0, 0.10, 0.03), steel)
    tube(0.016, (0, 0.28, 0.045), (0, 0.78, 0.045), dark)
    tube(0.026, (0, 0.76, 0.045), (0, 0.84, 0.045), steel)
    for i, (y, z, r) in enumerate(((0.16, 0.10, 0.0), (0.175, 0.155, -0.12), (0.20, 0.205, -0.26))):
        box((0.030, 0.085, 0.062), (0, y, z), dark, rot=(r, 0, 0))
    box((0.040, 0.24, 0.085), (0, -0.22, 0.005), wood, 0.010)
    box((0.034, 0.05, 0.11), (0, -0.05, -0.045), wood, 0.008, rot=(-0.25, 0, 0))
    tube(0.012, (0, 0.24, 0.10), (0, 0.34, 0.13), wood, 8)
    for x in (-1, 1):
        tube(0.007, (x * 0.012, 0.62, 0.025), (x * 0.075, 0.40, -0.03), steel, 6)
    save("lmg")


def pistol():
    """An old service revolver. The butt the arms reach for lies far behind it, so it is held out in both hands."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel = mat("steel", (0.23, 0.23, 0.24), 0.40, 0.6)
    dark = mat("dark", (0.15, 0.15, 0.15), 0.5, 0.3)
    wood = mat("wood", (0.40, 0.25, 0.14), 0.5)
    box((0.026, 0.115, 0.040), (0, 0.045, 0.030), steel, 0.005)
    tube(0.021, (0, 0.035, 0.034), (0, 0.082, 0.034), dark, 12)
    tube(0.0105, (0, 0.095, 0.045), (0, 0.235, 0.045), steel, 10)
    box((0.012, 0.115, 0.012), (0, 0.150, 0.030), steel, 0.002)
    box((0.005, 0.014, 0.012), (0, 0.226, 0.060), dark, 0.001)
    box((0.010, 0.020, 0.024), (0, -0.018, 0.058), dark, 0.002, rot=(0.5, 0, 0))
    box((0.030, 0.042, 0.105), (0, -0.036, -0.030), wood, 0.009, rot=(-0.32, 0, 0))
    for a, b in (((0, 0.012, 0.012), (0, 0.020, -0.016)), ((0, 0.020, -0.016), (0, 0.048, -0.016)), ((0, 0.048, -0.016), (0, 0.055, 0.012))):
        tube(0.003, a, b, steel, 6)
    save("pistol")


def knife():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    box((0.022, 0.11, 0.030), (0, -0.02, 0), mat("horn", (0.33, 0.22, 0.13), 0.6), 0.006)
    b = box((0.005, 0.20, 0.030), (0, 0.13, 0), mat("blade", (0.72, 0.74, 0.76), 0.25, 0.8), 0.001)
    for v in b.data.vertices:
        if v.co.y > 0.05:
            v.co.z = 0.012
    save("knife")


def wood():
    """Three boards, one across the others."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    a = mat("board", (0.58, 0.42, 0.26), 0.8)
    b = mat("board_dark", (0.45, 0.31, 0.19), 0.85)
    box((0.13, 0.80, 0.030), (-0.08, 0, 0.015), a, 0.004)
    box((0.13, 0.74, 0.030), (0.07, 0.03, 0.015), b, 0.004)
    box((0.12, 0.78, 0.028), (0.0, 0.0, 0.045), a, 0.004, rot=(0, 0, 0.35))
    save("wood")


def scrap():
    """A cog, a length of pipe and a bracket."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rust = mat("rust", (0.62, 0.36, 0.22), 0.8, 0.2)
    iron = mat("iron", (0.62, 0.63, 0.65), 0.5, 0.4)
    tube(0.115, (0, 0, 0), (0, 0, 0.040), iron, 16)
    tube(0.040, (0, 0, 0.0), (0, 0, 0.062), rust, 10)
    for i in range(8):
        a = i * math.pi / 4
        box((0.045, 0.045, 0.036), (math.cos(a) * 0.125, math.sin(a) * 0.125, 0.020), iron, 0.004, rot=(0, 0, a))
    tube(0.024, (-0.24, 0.16, 0.026), (0.20, 0.24, 0.026), rust, 10)
    box((0.050, 0.26, 0.018), (0.23, -0.02, 0.012), rust, 0.003, rot=(0, 0, 0.3))
    save("scrap")


def charge():
    """Sticks in a bundle, a band round them, and the fuse."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    red = mat("paper", (0.62, 0.20, 0.14), 0.75)
    band = mat("band", (0.13, 0.12, 0.11), 0.6)
    cord = mat("cord", (0.75, 0.70, 0.58), 0.9)
    for x, z in ((-0.036, 0.022), (0, 0.022), (0.036, 0.022), (-0.018, 0.053), (0.018, 0.053)):
        tube(0.0175, (x, -0.11, z), (x, 0.11, z), red, 10)
    for y in (-0.05, 0.05):
        box((0.118, 0.020, 0.076), (0, y, 0.037), band, 0.012)
    tube(0.004, (0, 0.11, 0.053), (0.02, 0.17, 0.085), cord, 6)
    tube(0.004, (0.02, 0.17, 0.085), (0.06, 0.20, 0.07), cord, 6)
    save("charge")


MAKE = {"wood": wood, "scrap": scrap, "charge": charge, "rifle": rifle, "smg": smg, "knife": knife, "lmg": lmg, "pistol": pistol}
# One by name, or all of them.
for n in [a for a in sys.argv[1:] if a in MAKE] or MAKE:
    MAKE[n]()
