"""Generate five supplementary, fully procedural medieval interior furnishing kits.

Run:
  blender -b --python tools/houses/make_furnishing_pack.py -- OUT_DIR

No third-party models, textures, downloads, paid services, or external assets are used.
The output is one GLB per existing house identity; these are additive prop kits, not
replacement houses. Blender coordinates are Z-up; GLB export converts to glTF Y-up.
"""
import json
import os
import sys

import bpy
from mathutils import Vector

OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
os.makedirs(OUT, exist_ok=True)

PALETTE = {
    "oak": (0.24, 0.105, 0.045, 1), "oak_light": (0.43, 0.25, 0.11, 1),
    "iron": (0.075, 0.085, 0.095, 1), "iron_worn": (0.22, 0.24, 0.25, 1),
    "stone": (0.32, 0.31, 0.28, 1), "linen": (0.68, 0.61, 0.47, 1),
    "red_cloth": (0.36, 0.055, 0.045, 1), "green_glaze": (0.12, 0.24, 0.16, 1),
    "clay": (0.42, 0.19, 0.105, 1), "bread": (0.58, 0.34, 0.13, 1),
    "ember": (1.0, 0.19, 0.025, 1), "paper": (0.72, 0.64, 0.45, 1),
}
MATS = {}

def mat(name):
    if name not in MATS:
        m = bpy.data.materials.new(name)
        m.diffuse_color = PALETTE[name]
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = PALETTE[name]
        bsdf.inputs["Roughness"].default_value = 0.78 if name not in ("iron", "iron_worn") else 0.42
        if name in ("iron", "iron_worn"):
            bsdf.inputs["Metallic"].default_value = 0.72
        MATS[name] = m
    return MATS[name]

def cube(name, loc, scale, material, bevel=0.025):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.object
    o.name = name
    o.dimensions = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(mat(material))
    if bevel:
        mod = o.modifiers.new("worn_edges", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        o.modifiers.new("weighted_normals", "WEIGHTED_NORMAL")
    return o

def cylinder(name, loc, radius, depth, material, vertices=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc)
    o = bpy.context.object
    o.name = name
    o.data.materials.append(mat(material))
    bevel = o.modifiers.new("soft_rims", "BEVEL")
    bevel.width = min(radius * 0.12, 0.025)
    bevel.segments = 2
    o.modifiers.new("weighted_normals", "WEIGHTED_NORMAL")
    return o

def beam(name, a, b, width, depth, material):
    a, b = Vector(a), Vector(b)
    delta = b - a
    o = cube(name, (a + b) / 2, (width, depth, delta.length), material, 0.018)
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = delta.to_track_quat("Z", "Y")
    return o

def table(x, y, z=0.0, w=1.0, d=0.65, h=0.78):
    cube("table_top", (x, y, z+h), (w, d, 0.11), "oak_light")
    for dx in (-w*0.4, w*0.4):
        for dy in (-d*0.38, d*0.38):
            cube("table_leg", (x+dx, y+dy, z+h/2), (0.09, 0.09, h), "oak")
    cube("table_apron", (x, y, z+h*0.68), (w*0.82, d*0.78, 0.12), "oak")
    for i in range(3):
        cube("top_plank_seam", (x-w*0.28+i*w*0.28, y, z+h+0.058), (0.012, d*0.82, 0.006), "oak")

def stool(x, y, z=0.0):
    cylinder("stool_seat", (x, y, z+0.48), 0.22, 0.09, "oak_light", 10)
    for i in range(3):
        import math
        a = i * 2.094
        beam("stool_leg", (x+0.12*math.cos(a), y+0.12*math.sin(a), z+0.43),
             (x+0.19*math.cos(a), y+0.19*math.sin(a), z+0.04), 0.065, 0.065, "oak")

def chest(x, y, z=0.0):
    cube("chest_body", (x, y, z+0.28), (0.72, 0.43, 0.48), "oak")
    cube("chest_lid", (x, y, z+0.54), (0.76, 0.47, 0.12), "oak_light")
    for dx in (-0.25, 0.25):
        cube("iron_strap", (x+dx, y-0.218, z+0.29), (0.055, 0.018, 0.47), "iron")
    cube("chest_lock", (x, y-0.25, z+0.39), (0.10, 0.025, 0.12), "iron_worn")

def shelf(x, y, z=0.0, w=1.1, levels=3):
    for dx in (-w/2, w/2):
        cube("shelf_upright", (x+dx, y, z+0.82), (0.08, 0.24, 1.64), "oak")
    for i in range(levels):
        zz = z+0.25+i*0.52
        cube("shelf_board", (x, y, zz), (w, 0.30, 0.065), "oak_light")
        for j in range(3):
            xx = x-w*0.34+j*w*0.34
            cylinder("stored_jar", (xx, y, zz+0.13), 0.07, 0.22, "green_glaze", 10)
            cylinder("jar_lid", (xx, y, zz+0.25), 0.075, 0.035, "clay", 10)

def bed(x, y, z=0.0):
    cube("bed_frame", (x, y, z+0.28), (0.9, 1.75, 0.28), "oak")
    cube("mattress", (x, y, z+0.47), (0.82, 1.62, 0.18), "linen", 0.07)
    cube("blanket", (x, y-0.22, z+0.58), (0.84, 1.0, 0.06), "red_cloth", 0.035)
    cube("pillow", (x, y+0.62, z+0.59), (0.54, 0.30, 0.14), "linen", 0.07)
    for dy, height in ((-0.86, 0.78), (0.86, 0.58)):
        cube("bed_post", (x, y+dy, z+height/2), (0.10, 0.10, height), "oak_light")

def barrel(x, y, z=0.0):
    cylinder("barrel_body", (x, y, z+0.34), 0.24, 0.66, "oak_light", 12)
    for zz in (0.12, 0.56):
        cylinder("barrel_hoop", (x, y, z+zz), 0.252, 0.045, "iron", 12)
    cylinder("barrel_lid", (x, y, z+0.69), 0.22, 0.035, "oak", 12)

def anvil(x, y, z=0.0):
    cube("anvil_foot", (x, y, z+0.16), (0.42, 0.32, 0.28), "iron")
    cube("anvil_body", (x, y, z+0.38), (0.28, 0.24, 0.22), "iron_worn")
    cube("anvil_face", (x, y, z+0.53), (0.72, 0.30, 0.12), "iron")
    beam("anvil_horn", (x+0.34, y, z+0.53), (x+0.67, y, z+0.53), 0.17, 0.17, "iron_worn")

def smith_tools(x, y, z=0.0):
    cube("tool_rack", (x, y, z+1.25), (0.05, 0.95, 0.08), "oak")
    for i in range(4):
        yy = y-0.36+i*0.24
        beam("tool_handle", (x+0.03, yy, z+0.62), (x+0.03, yy, z+1.18), 0.045, 0.045, "oak_light")
        cube("tool_head", (x+0.03, yy, z+1.19), (0.22, 0.09, 0.10), "iron_worn")

def market_goods(x, y, z=0.0):
    for i, m in enumerate(("bread", "clay", "green_glaze", "linen")):
        cube("market_goods", (x-0.30+i*0.20, y, z+0.93), (0.15, 0.16, 0.18+(i%2)*0.08), m, 0.04)
    for i in range(3):
        cylinder("coin_stack", (x+0.24, y-0.14+i*0.12, z+0.86), 0.07, 0.025, "iron_worn", 16)

def hunting_rack(x, y, z=0.0):
    beam("rack_crossbar", (x-0.5,y,z+1.65),(x+0.5,y,z+1.65),0.08,0.08,"oak")
    for i in range(3):
        yy = y-0.3+i*0.3
        beam("hanging_gear", (x-0.25,yy,z+1.55),(x-0.25,yy,z+0.85),0.08,0.08,"oak_light")
        cube("gear_hook", (x-0.25,yy,z+1.58),(0.16,0.08,0.08),"iron")

def build_kit(kind):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if kind == "cottage":
        bed(1.0, 0.65); table(-0.8, 0.0, w=0.75); stool(-0.8,-0.48); chest(1.1,-0.8)
        shelf(-1.2,0.9,w=0.65,levels=2); barrel(-1.3,-0.9)
    elif kind == "townhouse":
        bed(1.0,0.7,2.8); table(-0.8,-0.2,2.8); stool(-0.8,-0.7,2.8)
        shelf(-1.2,0.75,2.8,w=0.9,levels=3); chest(1.3,-0.9,2.8)
    elif kind == "smithy":
        anvil(0.4,-0.1); smith_tools(0.95,0.4); table(-0.9,-0.5,w=0.8)
        barrel(0.9,-0.9); chest(-1.2,0.7); cylinder("quench_bucket",(-0.5,0.65,0.2),0.22,0.4,"iron_worn")
    elif kind == "merchant":
        table(-0.5,-0.2,w=1.5,d=0.7); market_goods(-0.5,-0.2)
        shelf(1.2,0.65,w=1.0,levels=3); barrel(1.5,-0.8); chest(-1.4,0.7)
    elif kind == "lodge":
        bed(0.8,0.65); bed(0.8,-0.75); table(-0.65,0.2,w=0.8)
        stool(-0.65,-0.3); hunting_rack(-1.1,0.8); barrel(1.25,-0.9); chest(-1.2,-0.8)
    else:
        raise ValueError(kind)
    # Give every mesh an explicit UV map; all geometry is authored locally.
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH":
            continue
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(island_margin=0.02)
        bpy.ops.object.mode_set(mode="OBJECT")
        obj.select_set(False)
    path = os.path.join(OUT, kind + "_furnishings.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True)
    return {"file": os.path.basename(path), "bytes": os.path.getsize(path),
            "mesh_objects": sum(o.type == "MESH" for o in bpy.context.scene.objects),
            "triangles": sum(len(p.vertices)-2 for o in bpy.context.scene.objects if o.type == "MESH" for p in o.data.polygons)}

report = {kind: build_kit(kind) for kind in ("cottage","townhouse","smithy","merchant","lodge")}
with open(os.path.join(OUT, "furnishing_report.json"), "w") as f:
    json.dump(report, f, indent=2)
for name, stats in report.items():
    print("FURNISHING_KIT", name, stats)
