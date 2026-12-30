"""Standalone high-detail NEXORA medieval townhouse prototype.
Run: blender -b --python tools/houses/make_townhouse_showcase.py -- OUT_DIR
Blender Z-up. Exports a textured-ready GLB and a camera render for review.
"""
import bpy, math, os, sys
from mathutils import Vector
OUT=os.path.abspath(sys.argv[sys.argv.index("--")+1])
os.makedirs(OUT,exist_ok=True)
def mat(n,c,rough=.8,metal=0):
 m=bpy.data.materials.new(n); m.diffuse_color=(*c,1); m.use_nodes=True
 p=m.node_tree.nodes.get("Principled BSDF"); p.inputs["Base Color"].default_value=(*c,1); p.inputs["Roughness"].default_value=rough; p.inputs["Metallic"].default_value=metal
 return m
stone=mat("weathered limestone",(0.34,.32,.28)); stone2=mat("varied stone",(0.43,.40,.34)); mortar=mat("mortar",(0.20,.19,.17))
plaster=mat("warm lime plaster",(.72,.62,.46)); timber=mat("dark oak frame",(.16,.085,.038)); wood=mat("aged oak",(.34,.19,.085)); wood2=mat("oak highlights",(.48,.29,.13))
roof=mat("terracotta roof tile",(.32,.095,.055)); roof2=mat("sunlit tile",(.48,.17,.09)); glass=mat("old glass",(.12,.22,.25),.18); iron=mat("forged iron",(.075,.08,.075),.35,.65); linen=mat("linen",(.68,.58,.40)); red=mat("deep red cloth",(.34,.055,.035)); fire=mat("fire glow",(1,.22,.025),.3)
def cube(n,loc,scale,ma,bevel=.025):
 bpy.ops.mesh.primitive_cube_add(size=1,location=loc); o=bpy.context.object; o.name=n; o.dimensions=scale; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 if ma:o.data.materials.append(ma)
 if bevel:
  mod=o.modifiers.new("worn softened edges","BEVEL"); mod.width=bevel; mod.segments=2
  o.modifiers.new("weighted corner normals","WEIGHTED_NORMAL")
 return o
def beam(n,a,b,w,d,ma):
 mid=(Vector(a)+Vector(b))/2; v=Vector(b)-Vector(a)
 o=cube(n,mid,(w,d,v.length),ma,.018); o.rotation_mode="QUATERNION"; o.rotation_quaternion=Vector((0,0,1)).rotation_difference(v.normalized()); return o
def sphere(n,loc,scale,ma):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=8,location=loc);o=bpy.context.object;o.name=n;o.scale=scale;o.data.materials.append(ma);return o
# footprint 6.8 x 8.0, two storeys
# foundation masonry + varied individual stones
cube("continuous foundation",(0,0,.42),(7.0,8.2,.75),mortar,.04)
import random
random.seed(17)
for z in [.18,.48,.76]:
 x=-3.42
 while x<3.4:
  w=random.uniform(.48,.95)
  cube("individual hand-cut foundation stone",(x+w/2,-4.13,z),(w-.035,.13,.22),random.choice([stone,stone2]),.035)
  cube("side foundation stone",(3.48,x+4.1,z),(.13,w-.035,.22),random.choice([stone,stone2]),.035)
  x+=w
# floors
cube("ground floor oak planks",(0,0,.94),(6.65,7.75,.18),wood,.025)
# Upper floor deck is split around a real stairwell opening.
# Opening bounds: X [-2.875, -0.15], Y [-2.05, -0.65].
cube("upper floor deck left section",(-3.10,0,4.05),(.45,7.75,.22),wood,.025)
cube("upper floor deck right section",(1.5875,0,4.05),(3.475,7.75,.22),wood,.025)
cube("upper floor deck front bridge",(-1.5125,-2.9625,4.05),(2.725,1.825,.22),wood,.025)
cube("upper floor deck rear bridge",(-1.5125,1.6125,4.05),(2.725,4.525,.22),wood,.025)
for y in [i*.42-3.65 for i in range(18)]:
 cube("floorboard seam",(0,y,1.04),(6.55,.018,.008),wood2,0)
 if -2.05 < y < -.65:
  cube("upper floorboard seam left",( -3.10,y,4.17),(.43,.018,.008),wood2,0)
  cube("upper floorboard seam right",(1.5875,y,4.17),(3.455,.018,.008),wood2,0)
 else:
  cube("upper floorboard seam",(0,y,4.17),(6.55,.018,.008),wood2,0)
# walls segmented to preserve windows/door opening; front y=-4
for x in [-3.28,3.28]:
 cube("side lime plaster wall",(x,0,2.45),(.22,7.7,3.0),plaster)
 if x < 0:
  cube("upper side wall",(x,0,5.45),(.22,7.7,2.8),plaster)
 else:
  # Right upper side wall is segmented around two genuine window openings.
  cube("right upper side wall lower band",(x,0,4.4375),(.22,7.7,.775),plaster)
  cube("right upper side wall upper band",(x,0,6.4125),(.22,7.7,.875),plaster)
  for cy,length in [(-3.0625,1.575),(-.15,2.35),(2.9125,1.875)]:
   cube("right upper side wall window pier",(x,cy,5.4),(.22,length,1.15),plaster)
cube("rear ground wall",(0,3.82,2.45),(6.55,.22,3.0),plaster)
cube("rear upper wall",(0,3.82,5.45),(6.55,.22,2.8),plaster)
# Front lower storey: preserve a centered doorway opening.
for z,h in [(2.35,2.35),(3.55,.7)]:
 cube("front wall left",(-2.05,-3.82,z),(2.45,.22,h),plaster)
 cube("front wall right",(2.05,-3.82,z),(2.45,.22,h),plaster)
cube("front lintel above entry",(0,-3.82,3.75),(1.75,.25,.28),timber)
# Upper storey front facade: solid plaster wall with two actual window openings.
# The window frames sit in the openings; wall segments fill the areas around them.
cube("upper front wall lower band",(0,-3.82,4.55),(6.55,.22,.62),plaster)
cube("upper front wall upper band",(0,-3.82,6.43),(6.55,.22,.58),plaster)
cube("upper front wall left pier",(-2.96,-3.82,5.55),(.64,.22,1.28),plaster)
cube("upper front wall center pier",(0,-3.82,5.55),(3.02,.22,1.28),plaster)
cube("upper front wall right pier",(2.96,-3.82,5.55),(.64,.22,1.28),plaster)
# Recessed dark backing gives the window openings depth rather than a hollow see-through gap.
for wx in [-2.1,2.1]:
 cube("upper window recessed backing",(wx,-3.69,5.55),(1.04,.08,1.18),timber,.015)
# internal partitions
# Ground-floor partition with a real doorway opening.
cube("ground partition left pier",(0.9,-2.1125,2.35),(.16,2.575,2.7),plaster)
cube("ground partition right pier",(0.9,2.0625,2.35),(.16,3.275,2.7),plaster)
cube("ground partition doorway lintel",(0.9,-.2,3.4),(.18,1.25,.6),plaster)
# Upper partition opens directly from the stairwell into the upper room.
# The doorway spans the stairwell travel corridor at Y [-2.125, -0.575].
cube("upper partition left pier",(-.8,-2.6875,5.35),(.14,1.125,2.45),plaster)
cube("upper partition right pier",(-.8,1.5875,5.35),(.14,4.325,2.45),plaster)
cube("upper partition stair passage lintel",(-.8,-1.35,6.375),(.16,1.55,.4),plaster)
# Close the two upper gable ends with real triangular plaster geometry.
def gable_infill(name, y, outward):
    # Match the roof plane at the gable edge: z=8.34-(2.20/3.85)*3.28 ~= 6.465.
    # The old taller triangle protruded through the roof and created the bright diagonal stripe.
    verts=[(-3.28,y,6.465),(3.28,y,6.465),(0,y,8.34)]
    mesh=bpy.data.meshes.new(name+" mesh")
    face=(0,1,2) if outward < 0 else (0,2,1)
    mesh.from_pydata(verts,[],[face])
    mesh.update()
    assert len(mesh.polygons)==1 and mesh.polygons[0].normal.y * outward > 0.0, "gable face must point outward"
    mesh.materials.append(plaster)
    obj=bpy.data.objects.new(name,mesh); bpy.context.collection.objects.link(obj)
    solid=obj.modifiers.new("gable wall thickness","SOLIDIFY"); solid.thickness=.20
    bevel=obj.modifiers.new("soft plaster edges","BEVEL"); bevel.width=.025; bevel.segments=2
    return obj
gable_infill("front triangular plaster gable",-3.82,-1)
gable_infill("rear triangular plaster gable",3.82,1)
# Decorative exposed half-timbering in the front gable.
beam("front gable tie beam",(-3.25,-3.99,6.78),(3.25,-3.99,6.78),.16,.16,timber)
beam("front gable left brace",(-3.0,-3.99,6.82),(0,-3.99,8.38),.13,.14,timber)
beam("front gable right brace",(3.0,-3.99,6.82),(0,-3.99,8.38),.13,.14,timber)
beam("rear gable tie beam",(-3.25,3.99,6.78),(3.25,3.99,6.78),.16,.16,timber)
beam("rear gable left brace",(-3.0,3.99,6.82),(0,3.99,8.38),.13,.14,timber)
beam("rear gable right brace",(3.0,3.99,6.82),(0,3.99,8.38),.13,.14,timber)
# Stone quoins and projecting sills make the street facade less flat.
for side_x in [-3.30,3.30]:
    for z in [1.25,1.62,1.99,2.36,2.73,3.10,3.47,4.30,4.67,5.04,5.41,5.78,6.15,6.52]:
        cube("front facade corner stone",(side_x,-3.98,z),(.28,.20,.28),stone2,.035)
for wx in [-2.1,2.1]:
    cube("projecting carved stone window sill",(wx,-4.10,4.94),(1.22,.32,.14),stone2,.025)
    cube("stone window lintel",(wx,-4.08,6.16),(1.12,.20,.13),stone2,.025)
# timber-framed entry canopy and forged hanging lantern
beam("entry canopy front beam",(-1.05,-4.42,3.45),(1.05,-4.42,3.45),.13,.14,timber)
beam("entry canopy left brace",(-1.02,-4.05,3.35),(-1.02,-4.42,3.02),.10,.10,timber)
beam("entry canopy right brace",(1.02,-4.05,3.35),(1.02,-4.42,3.02),.10,.10,timber)
cube("entry lantern body",(-1.28,-4.12,2.85),(.22,.20,.34),iron,.025)
sphere("lantern warm glass",(-1.28,-4.235,2.85),(.075,.025,.12),fire)
# timber frame posts, plates, diagonal braces
for z in [1.12,3.72,4.25,6.72]:
 for x in [-3.34,-2.25,0,2.25,3.34]:
  beam("oak upright",(x,-3.99,z-.05),(x,-3.99,z+.05),.17,.18,timber)
for z in [1.22,3.68,4.28,6.72]:
 beam("front horizontal oak beam",(-3.4,-3.99,z),(3.4,-3.99,z),.18,.18,timber)
for x in [-3.3,3.3]:
 for y in [-3.3,0,3.3]:
  beam("side timber post",(x,y,1.15),(x,y,6.7),.16,.16,timber)
# door leaf and hardware
cube("heavy oak entrance door",(0,-4.0,2.0),(1.35,.12,2.25),wood,.035)
for z in [1.25,1.7,2.15,2.6]:
 cube("door cross brace",(0,-4.09,z),(1.25,.055,.10),timber,.015)
for x in [-.52,.52]:
 sphere("iron door nail",(x,-4.13,1.7),(.035,.018,.035),iron)
cube("iron door handle",(.48,-4.14,2.0),(.08,.05,.08),iron)
# windows with deep reveals, mullions, shutters on front upper level and sides
def window(x,y,z,front=True):
 # glass + wooden frame; front-facing y
 cube("window dark recess",(x,y,z),(.95,.12,1.15),timber,.025)
 cube("old glass pane",(x,y-.075,z),(.72,.025,.91),glass,.01)
 for dx in [-.43,.43]: cube("window jamb",(x+dx,y-.11,z),(.09,.14,1.22),wood2,.012)
 for dz in [-.56,.56]: cube("window frame",(x,y-.11,z+dz),(.98,.14,.09),wood2,.012)
 cube("window mullion",(x,y-.15,z),(.045,.04,.92),timber,.005)
 cube("window crossbar",(x,y-.15,z),(.75,.04,.045),timber,.005)
 for dx in [-.72,.72]:
  cube("wooden shutter",(x+dx,y-.03,z),(.36,.12,1.12),wood,.02)
  for zz in [-.3,0,.3]: cube("shutter slat",(x+dx,y-.10,z+zz),(.31,.035,.055),wood2,.008)
for x in [-2.1,2.1]: window(x,-3.98,5.55)
for y in [-1.8,1.5]:
 # side windows rotate
 o=cube("side window recess",(3.4,y,5.4),(.12,.95,1.15),timber)
 cube("side window glass",(3.47,y,5.4),(.025,.72,.91),glass)
 for dy in [-.43,.43]: cube("side window frame",(3.49,y+dy,5.4),(.14,.09,1.2),wood2)
 for dz in [-.55,.55]: cube("side window frame",(3.49,y,5.4+dz),(.14,.98,.09),wood2)
# stair flight along left interior; visible stringers + treads
for i in range(13):
 x=-2.55+i*.18; z=1.22+i*.24
 cube("stair oak tread",(x,-1.35,z),(.48,1.15,.13),wood2,.025)
beam("stair stringer",(-2.75,-1.9,1.12),(-.45,-1.9,4.0),.16,.18,timber)
beam("stair stringer",(-2.75,-.8,1.12),(-.45,-.8,4.0),.16,.18,timber)
# stair rail posts + handrail
for i in range(6):
 x=-2.5+i*.36; z=1.45+i*.47
 beam("stair baluster",(x,-.72,z-.25),(x,-.72,z+.25),.055,.055,wood2)
beam("stair handrail",(-2.7,-.72,1.55),(-.55,-.72,4.35),.09,.09,timber)
# Guard the opposite stair edge and the upper landing edge without blocking stair access.
for i in range(6):
    x=-2.55+i*.38
    z=1.38+i*.47
    beam("opposite stair baluster",(x,-1.98,z-.28),(x,-1.98,z+.28),.055,.055,wood2)
beam("opposite stair handrail",(-2.7,-1.98,1.55),(-.55,-1.98,4.35),.09,.09,timber)
for y in [-1.98,-1.53,-1.08,-.63]:
    beam("upper stairwell landing guard post",(-.12,y,4.18),(-.12,y,4.78),.065,.065,wood2)
beam("upper stairwell landing guard rail",(-.12,-2.05,4.75),(-.12,-.58,4.75),.10,.10,timber)
# Roof underlay closes tiny gaps between individual tiles and prevents the gable from showing through.
roof_underlay=mat("dark terracotta roof underlay",(.20,.055,.032))
# roof ridge + two properly pitched planes; ridge runs along the building length (Y)
beam("ridge beam",(0,-4.45,8.55),(0,4.2,8.55),.24,.24,timber)
for side in [-1,1]:
 verts=[(0,-4.45,8.34),(0,4.2,8.34),(side*3.85,4.2,6.14),(side*3.85,-4.45,6.14)]
 mesh=bpy.data.meshes.new("roof underlay mesh")
 # Reverse the face winding so the roof surface normal points outwards/upwards.
 # The old winding pointed down, making the underlay invisible from above and
 # allowing the concealed rafters to show through the tile courses.
 face=(0,3,2,1) if side > 0 else (0,1,2,3)
 mesh.from_pydata(verts,[],[face])
 mesh.update()
 assert len(mesh.polygons)==1 and mesh.polygons[0].normal.z > 0.0, "roof underlay normal must face upward"
 mesh.materials.append(roof_underlay)
 underlay=bpy.data.objects.new("roof underlay plane",mesh)
 bpy.context.collection.objects.link(underlay)
 # Give the sheathing real thickness so no structural beam can show through
 # the small staggered gaps between individual roof tiles.
 solid=underlay.modifiers.new("continuous roof sheathing thickness","SOLIDIFY")
 solid.thickness=.18
 solid.offset=-1.0
 solid.use_rim=True
 # Tiles advance outward from the ridge along X; each tile is tilted with the roof pitch.
 for row in range(11):
  t=(row+.5)/11
  x=side*t*3.72
  z=8.48-t*2.12
  for col in range(15):
   y=-4.28+col*.59+(row%2)*.295
   tile=cube("individual overlapping terracotta roof tile",(x,y,z),(.82,.55,.09),roof if (row+col)%4 else roof2,.035)
   tile.rotation_euler[1]=side*math.radians(30)
 # Rafters run from the ridge to the eaves, spaced along the ridge.
 for y in [-4.0,-2.85,-1.7,-.55,.6,1.75,2.9,4.05]:
  beam("concealed roof rafter",(0,y,8.18),(side*3.62,y,6.04),.13,.16,timber)
# ridge cap tiles follow the full ridge line
for y in [i*.42-4.2 for i in range(21)]:
 cube("ridge cap tile",(0,y,8.64),(.38,.48,.16),roof2,.06)
# interiors: hearth and chimney
cube("stone fireplace surround",(2.05,2.95,2.0),(1.25,.42,1.8),stone,.04)
cube("fireplace black opening",(2.05,2.70,1.75),(.78,.05,.95),iron,.02)
for i in range(4): sphere("embers",(1.85+i*.13,2.62,1.42),(.10,.06,.09),fire)
# Masonry chimney rises clearly above the roof and receives a proper stone crown.
cube("chimney masonry shaft",(2.05,3.15,6.65),(.78,.82,5.1),stone,.05)
for z in [5.0,5.65,6.3,6.95,7.6,8.25]:
    cube("chimney dressed stone course",(2.05,2.72,z),(.84,.10,.12),stone2,.025)
cube("chimney stone crown",(2.05,3.15,9.24),(1.12,1.14,.22),stone2,.045)
cube("chimney dark flue opening",(2.05,3.15,9.365),(.48,.50,.035),iron,.01)
for dx in [-.36,.36]:
    for dy in [-.36,.36]:
        cube("chimney crown corner block",(2.05+dx,3.15+dy,9.24),(.20,.20,.25),stone,.025)
# beds ground + upper
def bed(x,y,z):
 cube("bed frame",(x,y,z+.35),(1.65,2.15,.35),wood2,.06)
 cube("linen mattress",(x,y,z+.57),(1.55,2.02,.18),linen,.06)
 cube("red blanket",(x,y-.35,z+.68),(1.5,1.0,.12),red,.04)
 for dx in [-.58,.58]:
  cube("bed pillow",(x+dx*.4,y+.68,z+.72),(.48,.38,.16),linen,.07)
 for dx in [-.72,.72]:
  for dy in [-.95,.95]: cube("bed leg",(x+dx,y+dy,z+.16),(.12,.12,.32),timber)
bed(-1.9,1.0,1.12); bed(1.85,1.0,4.28)
# tables/chairs/chests
def table(x,y,z):
 cube("solid oak tabletop",(x,y,z+.85),(1.55,1.0,.16),wood2,.04)
 for dx in [-.62,.62]:
  for dy in [-.38,.38]: cube("table leg",(x+dx,y+dy,z+.4),(.12,.12,.8),timber)
table(-1.8,-1.0,1.12); table(1.8,-1.1,4.28)
for x,y,z in [(-2.5,-.4,1.12),(-1.0,-.4,1.12),(1.1,-.4,4.28),(2.5,-.4,4.28)]:
 cube("stool seat",(x,y,z+.5),(.55,.55,.14),wood2)
 for dx in [-.2,.2]:
  for dy in [-.2,.2]: cube("stool leg",(x+dx,y+dy,z+.25),(.07,.07,.5),timber)
cube("storage chest",(2.25,-2.5,1.55),(.95,.72,.72),wood,.06)
cube("iron chest lock",(2.25,-2.88,1.62),(.13,.06,.22),iron)
# Clean eaves: structural rafters are concealed beneath the tile courses.
# lighting/camera/render
world=bpy.context.scene.world or bpy.data.worlds.new("overcast village sky"); bpy.context.scene.world=world; world.color=(.22,.22,.22)
bpy.ops.object.light_add(type="AREA",location=(2,-8,12)); bpy.context.object.data.energy=1800; bpy.context.object.data.shape="DISK"; bpy.context.object.data.size=8
bpy.ops.object.camera_add(location=(12,-17,12)); cam=bpy.context.object; target=Vector((0,0,4)); cam.rotation_euler=(target-cam.location).to_track_quat("-Z","Y").to_euler(); cam.data.lens=48; bpy.context.scene.camera=cam
scene=bpy.context.scene; scene.render.engine="BLENDER_EEVEE"
scene.render.resolution_x=1500; scene.render.resolution_y=1200; scene.render.resolution_percentage=100
scene.render.image_settings.color_mode="RGBA"
scene.render.image_settings.file_format="PNG"; scene.render.filepath=os.path.join(OUT,"townhouse_preview.png")
bpy.ops.render.render(write_still=True)
# Diagnostic render: hide only the concealed rafters to identify the source of
# the diagonal light strip without changing the exported model.
hidden_rafters = []
for ob in bpy.data.objects:
    if ob.name.startswith("concealed roof rafter"):
        ob.hide_render = True
        hidden_rafters.append(ob)
scene.render.filepath=os.path.join(OUT,"townhouse_roof_without_rafters.png")
bpy.ops.render.render(write_still=True)
for ob in hidden_rafters:
    ob.hide_render = False
# Diagnostic render: isolate the front gable braces from the roof assembly.
hidden_gable_braces = []
for ob in bpy.data.objects:
    if ob.name.startswith(("front gable left brace", "front gable right brace")):
        ob.hide_render = True
        hidden_gable_braces.append(ob)
scene.render.filepath=os.path.join(OUT,"townhouse_roof_without_gable_braces.png")
bpy.ops.render.render(write_still=True)
for ob in hidden_gable_braces:
    ob.hide_render = False
# Diagnostic render: test whether gable infill protrudes through the roof.
hidden_gable_walls = []
for ob in bpy.data.objects:
    if ob.name.startswith(("front triangular plaster gable", "rear triangular plaster gable")):
        ob.hide_render = True
        hidden_gable_walls.append(ob)
scene.render.filepath=os.path.join(OUT,"townhouse_roof_without_gable_walls.png")
bpy.ops.render.render(write_still=True)
for ob in hidden_gable_walls:
    ob.hide_render = False
# Produce a dedicated cutaway inspection image so interior circulation can be reviewed.
cutaway_prefixes = (
    "individual overlapping terracotta roof tile", "concealed roof rafter",
    "roof underlay", "ridge beam", "ridge cap tile", "chimney",
    "front triangular plaster gable", "rear triangular plaster gable",
    "side lime plaster wall", "upper side wall", "rear ground wall", "rear upper wall",
    "front wall left", "front wall right", "front lintel above entry",
    "upper front wall", "front gable", "rear gable",
    "ground partition", "upper partition",
    "oak upright", "front horizontal oak beam", "side timber post",
    "front facade corner stone", "upper window", "window ", "window.",
    "side window", "old glass pane", "wooden shutter", "shutter slat",
    "window jamb", "window frame", "window mullion", "window crossbar",
    "upper window recessed backing", "projecting carved stone window sill", "stone window lintel",
    "heavy oak entrance door", "door cross brace", "iron door",
    "entry canopy", "entry lantern", "lantern warm glass"
)
hidden_for_cutaway = []
for ob in bpy.data.objects:
    if ob.name.startswith(cutaway_prefixes):
        ob.hide_render = True
        hidden_for_cutaway.append(ob)
old_cam_location = cam.location.copy()
old_cam_rotation = cam.rotation_euler.copy()
cam.location = (10,-13,16)
target = Vector((0,0,3.5))
cam.rotation_euler = (target-cam.location).to_track_quat("-Z","Y").to_euler()
cam.data.lens = 55
scene.render.resolution_x = 1400
scene.render.resolution_y = 1100
scene.render.filepath = os.path.join(OUT,"townhouse_interior_cutaway.png")
bpy.ops.render.render(write_still=True)
for ob in hidden_for_cutaway:
    ob.hide_render = False
# Side elevation isolates the stair flight and verifies that the final tread meets the landing.
for ob in hidden_for_cutaway:
    ob.hide_render = True
hidden_for_stair_view = list(hidden_for_cutaway)
for ob in bpy.data.objects:
    if ob.name.startswith(("upper floor deck ", "upper floorboard seam")) and ob not in hidden_for_stair_view:
        ob.hide_render = True
        hidden_for_stair_view.append(ob)
cam.location = (0,-12,6)
target = Vector((-1.45,-1.35,2.55))
cam.rotation_euler = (target-cam.location).to_track_quat("-Z","Y").to_euler()
cam.data.lens = 58
scene.render.resolution_x = 1400
scene.render.resolution_y = 900
scene.render.filepath = os.path.join(OUT,"townhouse_stairwell_side.png")
bpy.ops.render.render(write_still=True)
for ob in hidden_for_stair_view:
    ob.hide_render = False
cam.location = old_cam_location
cam.rotation_euler = old_cam_rotation
cam.data.lens = 48
scene.render.resolution_x = 1500
scene.render.resolution_y = 1200
scene.render.filepath = os.path.join(OUT,"townhouse_preview.png")
# export GLB
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,"nexora_townhouse_showcase.glb"),export_format="GLB",use_selection=True)
print("NEXORA_TOWNHOUSE_EXPORT_OK",OUT)
