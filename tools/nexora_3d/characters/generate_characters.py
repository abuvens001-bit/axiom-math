import bpy, math, os
from mathutils import Vector

OUT = os.path.abspath("assets/generated/characters")
os.makedirs(OUT, exist_ok=True)

def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.materials, bpy.data.armatures, bpy.data.actions):
        pass

def mat(name, color, metallic=0.0, roughness=0.72):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1)
    m.use_nodes=True
    bs=m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value=(*color,1)
    bs.inputs["Metallic"].default_value=metallic
    bs.inputs["Roughness"].default_value=roughness
    return m

STONE=mat("Leather_dark",(0.12,0.075,0.045))
CLOTH=mat("Cloth_deep_blue",(0.035,0.12,0.28))
STEEL=mat("Forged_steel",(0.34,0.39,0.43),0.72,0.32)
GOLD=mat("Brass_trim",(0.62,0.36,0.08),0.65,0.3)
SKIN=mat("Skin_warm",(0.55,0.32,0.21))
WOOD=mat("Weapon_wood",(0.20,0.105,0.045))
DARK=mat("Boot_leather",(0.055,0.045,0.04))

def make_armature():
    data=bpy.data.armatures.new("NEXORA_Humanoid_Skeleton")
    arm=bpy.data.objects.new("NEXORA_Humanoid_Rig",data); bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active=arm; arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bones=[
      ("root",(0,0,0),(0,0,0.95),None),
      ("pelvis",(0,0,0.95),(0,0,1.22),"root"),
      ("spine",(0,0,1.22),(0,0,1.72),"pelvis"),
      ("head",(0,0,1.72),(0,0,2.05),"spine"),
      ("upper_arm.L",(-0.22,0,1.62),(-0.48,0,1.38),"spine"),
      ("lower_arm.L",(-0.48,0,1.38),(-0.55,0,1.12),"upper_arm.L"),
      ("upper_arm.R",(0.22,0,1.62),(0.48,0,1.38),"spine"),
      ("lower_arm.R",(0.48,0,1.38),(0.55,0,1.12),"upper_arm.R"),
      ("upper_leg.L",(-0.12,0,0.98),(-0.15,0,0.55),"pelvis"),
      ("lower_leg.L",(-0.15,0,0.55),(-0.15,0,0.12),"upper_leg.L"),
      ("upper_leg.R",(0.12,0,0.98),(0.15,0,0.55),"pelvis"),
      ("lower_leg.R",(0.15,0,0.55),(0.15,0,0.12),"upper_leg.R")]
    for name,h,t,parent in bones:
        b=data.edit_bones.new(name); b.head=h; b.tail=t
        if parent: b.parent=data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    arm.select_set(False)
    return arm

def bind(obj, arm, bone):
    obj.parent=arm
    vg=obj.vertex_groups.new(name=bone)
    vg.add(list(range(len(obj.data.vertices))),1.0,"REPLACE")
    mod=obj.modifiers.new("NEXORA_Armature","ARMATURE"); mod.object=arm
    obj["rig_bone"]=bone

def finish_mesh(obj,name,material,arm,bone,bevel=0):
    obj.name=name
    if material: obj.data.materials.append(material)
    if bevel:
        mod=obj.modifiers.new("Soft_edges","BEVEL"); mod.width=bevel; mod.segments=2
        obj.modifiers.new("Weighted_normals","WEIGHTED_NORMAL")
    bind(obj,arm,bone)
    return obj

def uv(name,loc,scale,material,arm,bone,segments=16,rings=10):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1, location=loc)
    o=bpy.context.object; o.scale=scale
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return finish_mesh(o,name,material,arm,bone)

def cube(name,loc,scale,material,arm,bone,bevel=.035):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    o=bpy.context.object; o.dimensions=scale
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return finish_mesh(o,name,material,arm,bone,bevel)

def cylinder(name,loc,radius,depth,material,arm,bone,rotation=None,vertices=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices,radius=radius,depth=depth,location=loc,rotation=rotation or (0,0,0))
    return finish_mesh(bpy.context.object,name,material,arm,bone)

def build_character(kind):
    clear(); arm=make_armature()
    # Shared humanoid proportions; every body piece is weighted to the reusable skeleton.
    uv("Pelvis",(0,0,1.06),(.22,.14,.17),CLOTH,arm,"pelvis")
    cube("Torso_tunic",(0,0,1.48),(.48,.28,.55),CLOTH,arm,"spine",.08)
    uv("Neck",(0,0,1.77),(.09,.09,.12),SKIN,arm,"head")
    uv("Head",(0,-.005,1.91),(.17,.15,.22),SKIN,arm,"head",20,14)
    # helmet and brow on military variants
    if kind in ("guard","archer"):
        uv("Helmet_dome",(0,0,2.04),(.19,.17,.15),STEEL,arm,"head")
        cube("Helmet_brow",(0,-.15,1.99),(.27,.045,.055),GOLD,arm,"head",.015)
        cube("Chest_plate",(0,-.16,1.52),(.39,.055,.37),STEEL,arm,"spine",.04)
        cube("Chest_emblem",(0,-.198,1.54),(.10,.018,.15),GOLD,arm,"spine",.008)
    else:
        uv("Worker_cap",(0,0,2.04),(.19,.17,.09),WOOD,arm,"head")
    # arms
    for side,sgn in (("L",-1),("R",1)):
        uv("Shoulder_"+side,(sgn*.27,0,1.62),(.15,.16,.16),STEEL if kind!="worker" else CLOTH,arm,"spine")
        cylinder("Upper_arm_"+side,(sgn*.39,0,1.43),.085,.34,CLOTH,arm,"upper_arm."+side,rotation=(0,sgn*math.radians(45),0))
        uv("Elbow_"+side,(sgn*.48,0,1.30),(.09,.09,.09),STEEL,arm,"lower_arm."+side)
        cylinder("Forearm_"+side,(sgn*.52,-.005,1.17),.075,.27,STEEL if kind!="worker" else CLOTH,arm,"lower_arm."+side,rotation=(0,sgn*math.radians(8),0))
        uv("Hand_"+side,(sgn*.55,-.01,1.02),(.075,.065,.09),SKIN,arm,"lower_arm."+side)
    # legs and boots
    for side,sgn in (("L",-1),("R",1)):
        cylinder("Thigh_"+side,(sgn*.14,0,.77),.105,.40,CLOTH,arm,"upper_leg."+side)
        uv("Knee_"+side,(sgn*.15,-.01,.55),(.11,.12,.11),STEEL,arm,"lower_leg."+side)
        cylinder("Greave_"+side,(sgn*.15,0,.34),.085,.34,STEEL if kind=="guard" else CLOTH,arm,"lower_leg."+side)
        cube("Boot_"+side,(sgn*.15,-.075,.10),(.19,.32,.16),DARK,arm,"lower_leg."+side,.035)
    # belts, shoulder accents and role-specific silhouette pieces
    cube("Belt",(0,-.16,1.19),(.47,.07,.09),GOLD,arm,"pelvis",.015)
    if kind=="guard":
        cube("Shield",(0.69,-.08,1.30),(.34,.10,.46),CLOTH,arm,"lower_arm.R",.05)
        uv("Shield_boss",(.69,-.145,1.30),(.07,.025,.07),GOLD,arm,"lower_arm.R")
        cylinder("Sword_grip",(-.58,-.04,.98),.035,.24,WOOD,arm,"lower_arm.L")
        cube("Sword_blade",(-.58,-.035,.72),(.075,.035,.42),STEEL,arm,"lower_arm.L",.012)
    elif kind=="archer":
        cylinder("Bow_grip",(.61,0,1.25),.025,.55,WOOD,arm,"lower_arm.R",rotation=(0,0,math.radians(12)))
        cylinder("Quiver",(-.20,.14,1.55),.07,.40,WOOD,arm,"spine")
    else:
        cube("Tool_handle",(.59,0,1.00),(.06,.06,.48),WOOD,arm,"lower_arm.R",.015)
        cube("Tool_head",(.59,0,1.25),(.22,.10,.12),STEEL,arm,"lower_arm.R",.02)
    # root and locomotion actions
    bpy.context.view_layer.objects.active=arm
    arm.select_set(True); bpy.ops.object.mode_set(mode="POSE")
    def key_action(name,frames):
        bpy.context.scene.frame_start=1; bpy.context.scene.frame_end=max(frame for _, poses in frames for frame, _ in poses)
        for bone_name, poses in frames:
            pb=arm.pose.bones[bone_name]
            for frame,rot in poses:
                pb.rotation_mode="XYZ"; pb.rotation_euler=rot
                pb.keyframe_insert(data_path="rotation_euler",frame=frame,group=bone_name)
        action=arm.animation_data.action
        action.name=name
        # Blender 5 uses layered/slotted Actions; avoid legacy Action.fcurves access.
        # Keep Blender's default keyframe interpolation for broad version compatibility.
    key_action("Idle_Loop",[
      ("spine",[(1,(0,0,0)),(16,(.025,0,0)),(31,(0,0,0))]),
      ("upper_arm.L",[(1,(0,0,0)),(16,(0,0,.04)),(31,(0,0,0))]),
      ("upper_arm.R",[(1,(0,0,0)),(16,(0,0,-.04)),(31,(0,0,0))])])
    bpy.ops.object.mode_set(mode="OBJECT")
    # Preserve idle action as NLA strip before creating walk action
    idle=arm.animation_data.action
    track=arm.animation_data.nla_tracks.new(); track.name="Idle_Loop"
    strip=track.strips.new("Idle_Loop",1,idle); arm.animation_data.action=None
    bpy.context.view_layer.objects.active=arm; arm.select_set(True); bpy.ops.object.mode_set(mode="POSE")
    key_action("Walk_Loop",[
      ("upper_leg.L",[(1,(.42,0,0)),(13,(-.42,0,0)),(25,(.42,0,0))]),
      ("upper_leg.R",[(1,(-.42,0,0)),(13,(.42,0,0)),(25,(-.42,0,0))]),
      ("upper_arm.L",[(1,(-.25,0,0)),(13,(.25,0,0)),(25,(-.25,0,0))]),
      ("upper_arm.R",[(1,(.25,0,0)),(13,(-.25,0,0)),(25,(.25,0,0))])])
    walk=arm.animation_data.action
    track2=arm.animation_data.nla_tracks.new(); track2.name="Walk_Loop"
    strip2=track2.strips.new("Walk_Loop",1,walk); arm.animation_data.action=None
    bpy.ops.object.mode_set(mode="OBJECT")
    # Export selected character + skeleton with animation clips.
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    for o in bpy.context.scene.objects:
        if o.type=="MESH": o.select_set(True)
    bpy.context.view_layer.objects.active=arm
    filename=os.path.join(OUT,kind+".glb")
    bpy.ops.export_scene.gltf(filepath=filename,export_format="GLB",use_selection=True,
        export_animations=True,export_nla_strips=True,export_skins=True,export_apply=True)
    return filename

for character in ("worker","guard","archer"):
    print("GENERATING",character,build_character(character))
