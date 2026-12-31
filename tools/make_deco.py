"""يبني قطع زينة الديكوترا (كروم) بالبلندر ويطلعها GLB.
المقاسات لقاطرة نص عرضها 1 متر (الكود يكبرها حسب عرض القاطرة).
الاتجاه: قدام = +Y بالبلندر (= -Z بكودو)، فوك = +Z.
الاستعمال: python3 tools/make_deco.py truck/models/deco
"""
import sys, os, math
import bpy, bmesh
from mathutils import Vector, Matrix

OUT = sys.argv[-1]
os.makedirs(OUT, exist_ok=True)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name, col, metal, rough):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*col, 1)
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rough
    return m


def obj_from_bm(bm, name, m):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def rbox(name, size, loc, m, bevel=0.03, seg=3, rot=(0, 0, 0)):
    """صندوق بحواف مدورة"""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bevel, min(size) * 0.45), segments=seg, affect="EDGES", profile=0.5)
    o = obj_from_bm(bm, name, m)
    o.location = loc
    o.rotation_euler = rot
    return o


def cyl(name, r, depth, loc, m, rot=(0, 0, 0), seg=24, r2=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=depth)
    o = obj_from_bm(bm, name, m)
    o.location = loc
    o.rotation_euler = rot
    # الوجوه الجانبية ناعمة والأغطية حادة
    for p in o.data.polygons:
        p.use_smooth = len(p.vertices) == 4
    return o


def torus(name, R, r, loc, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=28, minor_segments=10, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    return o


def export(name):
    for o in bpy.context.scene.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=False,
                              export_apply=True, export_yup=True)


CHROME = (0.86, 0.87, 0.9)
DARK = (0.04, 0.04, 0.05)


# ---------------------------------------------------------------- B1: دعامية كروم بأضواء
def b1():
    reset()
    ch = mat("chrome", CHROME, 1.0, 0.1)
    dk = mat("dark", DARK, 0.3, 0.5)
    W, H, D = 2.1, 0.34, 0.3
    # البار الرئيسي
    rbox("bar", (W - 0.3, D, H), (0, 0, 0), ch, bevel=0.07, seg=5)
    # ضلعين كروم بارزات على الوجه الأمامي
    for z in (0.105, -0.105):
        cyl("rib", 0.022, W - 0.42, (0, D * 0.5 + 0.004, z), ch, rot=(0, math.pi / 2, 0), seg=14)
    # شريط غامق بالنص (ورا المصابيح)
    rbox("strip", (W - 0.5, 0.02, 0.1), (0, D * 0.5 - 0.004, 0), dk, bevel=0.008, seg=2)
    # الزوايا الملفوفة على الجنبين
    for sx in (-1, 1):
        c = rbox("corner", (0.32, D, H), (sx * (W * 0.5 - 0.12), -0.06, 0), ch, bevel=0.07, seg=5, rot=(0, 0, -sx * math.radians(28)))
    # ماسكات ورا
    for sx in (-0.55, 0.55):
        rbox("mount", (0.12, 0.25, 0.16), (sx, -D * 0.5 - 0.1, 0), dk, bevel=0.01, seg=1)
    export("B1")


# ---------------------------------------------------------------- V1: مظلة شمس بأضواء
def v1():
    reset()
    ch = mat("chrome", CHROME, 1.0, 0.1)
    dk = mat("dark", DARK, 0.3, 0.5)
    W, D, T = 2.0, 0.45, 0.05
    # اللوح
    rbox("panel", (W, D, T), (0, 0, 0), ch, bevel=0.022, seg=3)
    # الحافة الأمامية نازلة لجوة (وراها تنصف المصابيح)
    rbox("lip", (W, 0.035, 0.12), (0, D * 0.5 - 0.01, -0.06), ch, bevel=0.015, seg=3)
    # ضلع كروم مدور على طول الحافة
    cyl("edge", 0.024, W, (0, D * 0.5, 0.0), ch, rot=(0, math.pi / 2, 0), seg=16)
    # الجنبين
    for sx in (-1, 1):
        rbox("side", (0.035, D, 0.12), (sx * (W * 0.5 - 0.01), 0, -0.05), ch, bevel=0.012, seg=2)
    # ماسكات ورا نازلة للسقف
    for sx in (-0.7, 0.0, 0.7):
        rbox("strut", (0.06, 0.05, 0.22), (sx, -D * 0.5 + 0.06, -0.1), dk, bevel=0.01, seg=1, rot=(math.radians(-20), 0, 0))
    export("V1")


# ---------------------------------------------------------------- L1: إطار مصباح المارك
def l1():
    reset()
    ch = mat("chrome", CHROME, 1.0, 0.1)
    dk = mat("dark", DARK, 0.3, 0.5)
    # حلقة كروم حول العدسة (العدسة نفسها تجي من الكود وتضوي)
    torus("ring", 0.068, 0.016, (0, 0.004, 0), ch, rot=(math.pi / 2, 0, 0))
    # كوب ورا العدسة
    cyl("cup", 0.074, 0.05, (0, -0.022, 0), ch, rot=(math.pi / 2, 0, 0), seg=24, r2=0.06)
    cyl("base", 0.058, 0.012, (0, 0.0, 0), dk, rot=(math.pi / 2, 0, 0), seg=20)
    export("L1")


# V1 (مظلة الشمس) هسه من تصميم إبراهيم (Truck-Visor.glb) فما نولدها هنا
for f in (b1, l1):
    f()
print("DECO DONE", sorted(os.listdir(OUT)))
