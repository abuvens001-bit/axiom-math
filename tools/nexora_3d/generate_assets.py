#!/usr/bin/env python3
"""Procedural, deterministic low-poly game asset prototype for NEXORA EMPIRES."""
# Export pipeline dependencies: numpy, scipy, trimesh.
from pathlib import Path
import json
import numpy as np
import trimesh

OUT = Path("assets/generated/procedural-prototype")
OUT.mkdir(parents=True, exist_ok=True)

PALETTE = {
    "stone": [112, 105, 94, 255], "stone_light": [151, 143, 128, 255],
    "stone_dark": [70, 67, 61, 255], "wood": [91, 53, 29, 255],
    "wood_light": [139, 91, 49, 255], "roof": [91, 43, 35, 255],
    "roof_light": [125, 59, 44, 255], "glass": [65, 111, 137, 255],
    "metal": [75, 79, 81, 255], "ground": [83, 91, 65, 255],
    "leaf": [67, 105, 54, 255], "leaf_light": [104, 132, 66, 255],
}
def material_mesh(mesh, color):
    mesh.visual.face_colors = np.tile(np.array(color, dtype=np.uint8), (len(mesh.faces), 1))
    return mesh
def box(extents, center, color, name):
    m = trimesh.creation.box(extents=extents)
    m.apply_translation(center)
    m.metadata["name"] = name
    return material_mesh(m, PALETTE[color] if isinstance(color, str) else color)
def cylinder(radius, height, center, color, sections=16, name="cylinder"):
    m = trimesh.creation.cylinder(radius=radius, height=height, sections=sections)
    m.apply_translation(center); m.metadata["name"] = name
    return material_mesh(m, PALETTE[color] if isinstance(color, str) else color)
def roof_prism(length, depth, eave_z, ridge_z, center_x, center_y, color, name):
    # Extruded gable profile along Y; vertices are explicit so the roof silhouette stays crisp.
    x0, x1 = center_x-length/2, center_x+length/2
    y0, y1 = center_y-depth/2, center_y+depth/2
    v = [[x0,y0,eave_z],[center_x,y0,ridge_z],[x1,y0,eave_z],
         [x0,y1,eave_z],[center_x,y1,ridge_z],[x1,y1,eave_z]]
    f = [[0,1,2],[3,5,4],[0,3,4,1],[1,4,5,2],[2,5,3,0]]
    # Triangulate quads for GLB compatibility.
    faces = [[0,1,2],[3,5,4],[0,3,1],[3,4,1],[1,4,2],[4,5,2],[2,5,0],[5,3,0]]
    m = trimesh.Trimesh(vertices=np.array(v), faces=np.array(faces), process=True)
    m.metadata["name"] = name
    return material_mesh(m, PALETTE[color])
def scene_export(parts, filename, description):
    scene = trimesh.Scene()
    for i, part in enumerate(parts):
        scene.add_geometry(part, node_name=f"{i:02d}_{part.metadata.get('name','part')}",
                           geom_name=f"{i:02d}_{part.metadata.get('name','part')}")
    path = OUT / filename
    scene.export(path, file_type="glb")
    check = trimesh.load(path, force="scene")
    if len(check.geometry) < 2:
        raise RuntimeError(f"{filename}: expected at least 2 geometry parts, got {len(check.geometry)}")
    bounds = check.bounds.tolist()
    return {"name": filename[:-4], "file": path.as_posix(), "bytes": path.stat().st_size,
            "parts": len(check.geometry), "bounds": bounds, "description": description}

def make_house():
    p=[]
    # stone foundation and four walls
    p += [box((5.2,4.2,.35),(0,0,.175),"stone_dark","foundation")]
    p += [box((5, .28,3.15),(0,-1.96,1.925),"stone","front_wall"),
          box((5, .28,3.15),(0,1.96,1.925),"stone","rear_wall"),
          box((.28,3.65,3.15),(-2.36,0,1.925),"stone","left_wall"),
          box((.28,3.65,3.15),(2.36,0,1.925),"stone","right_wall")]
    # roof planes represented as thick sloped beams; ridge runs along Y
    for side in [-1,1]:
        m=box((3.05,4.65,.22),(side*.78,0,4.05),"roof","roof_slope")
        angle=side*np.arctan2(1.35,1.55)
        m.apply_transform(trimesh.transformations.rotation_matrix(angle,[0,1,0],point=[0,0,3.15]))
        p.append(m)
    p.append(box((.16,4.8,.18),(0,0,4.58),"wood_light","roof_ridge"))
    # timber framing
    for x in [-2.25,0,2.25]:
        p.append(box((.16,.12,3.05),(x,-2.13,1.9),"wood_light","front_timber"))
    p.append(box((5,.13,.16),(0,-2.13,3.25),"wood_light","front_crossbeam"))
    # front door and lintel
    p += [box((1.05,.12,2.15),(0,-2.145,1.25),"wood","door"),
          box((1.25,.18,.18),(0,-2.17,2.42),"wood_light","door_lintel")]
    # two blue windows with frames and crossbars
    for x in [-1.55,1.55]:
        p.append(box((.78,.1,.95),(x,-2.15,2.25),"glass","window_glass"))
        for dx in [-.46,.46]:
            p.append(box((.10,.14,1.12),(x+dx,-2.19,2.25),"wood_light","window_frame"))
        for z in [1.72,2.78]:
            p.append(box((1.02,.14,.10),(x,-2.19,z),"wood_light","window_frame"))
        p.append(box((.09,.16,.95),(x,-2.22,2.25),"wood","window_crossbar"))
    # chimney, stone corner quoins, roof tiles as raised strips
    p += [box((.65,.65,1.45),(1.45,.95,4.35),"stone_dark","chimney"),
          box((.78,.78,.16),(1.45,.95,5.12),"stone_light","chimney_cap")]
    for x in [-2.48,2.48]:
        for y in [-1.95,1.95]:
            for z in [.55,1.35,2.15,2.95]:
                p.append(box((.18,.18,.48),(x,y,z),"stone_light","corner_stone"))
    for side in [-1,1]:
        for y in [-1.55,-.55,.45,1.45]:
            m=box((2.05,.07,.07),(side*.78,y,4.05),"roof_light","roof_tile_seam")
            m.apply_transform(trimesh.transformations.rotation_matrix(side*np.arctan2(1.35,1.55),[0,1,0],point=[0,0,3.15]))
            p.append(m)
    return p

def make_tower():
    p=[]
    p.append(cylinder(1.65,.35,(0,0,.175),"stone_dark",24,"tower_foundation"))
    p.append(cylinder(1.48,5.2,(0,0,2.95),"stone",20,"tower_shaft"))
    # alternating stone bands
    for z in [.75,2.0,3.25,4.5]:
        p.append(cylinder(1.51,.13,(0,0,z),"stone_light",20,"masonry_band"))
    # arched-look narrow windows, frame + inset glass on front
    for z in [2.0,3.8]:
        p.append(box((.55,.10,1.0),(0,-1.47,z),"glass","arrow_slit"))
        p.append(box((.72,.12,.12),(0,-1.55,z+.55),"stone_light","slit_lintel"))
    # battlements around circular parapet
    p.append(cylinder(1.65,.35,(0,0,5.7),"stone_dark",24,"parapet"))
    for i in range(12):
        a=2*np.pi*i/12
        b=box((.48,.48,.65),(1.42*np.cos(a),1.42*np.sin(a),6.15),"stone_light","merlon")
        b.apply_transform(trimesh.transformations.rotation_matrix(a,[0,0,1],point=[1.42*np.cos(a),1.42*np.sin(a),6.15]))
        p.append(b)
    # pointed tiled roof
    p.append(trimesh.creation.cone(radius=1.55,height=2.25,sections=12, transform=trimesh.transformations.translation_matrix([0,0,7.35])))
    p[-1].metadata["name"]="conical_roof"; material_mesh(p[-1],PALETTE["roof"])
    p.append(cylinder(.12,.55,(0,0,8.72),"metal",10,"roof_finial"))
    # entry door
    p += [box((.95,.14,1.85),(0,-1.5,1.05),"wood","tower_door"),
          box((1.15,.16,.16),(0,-1.57,2.02),"wood_light","door_arch_lintel")]
    return p

def make_rock():
    # Organic but controlled faceted boulder, not an AI reconstruction.
    m=trimesh.creation.icosphere(subdivisions=2, radius=1.0)
    v=m.vertices.copy()
    rng=np.random.default_rng(21)
    radial=1.0 + rng.normal(0,.13,len(v))
    v *= radial[:,None]
    v[:,2] *= .72
    v[:,0] *= 1.15
    v[:,1] *= .92
    v[:,2] += .82
    m=trimesh.Trimesh(vertices=v,faces=m.faces,process=True)
    m.metadata["name"]="faceted_boulder"
    colors=[]
    for face in m.faces:
        z=float(m.triangles_center[len(colors),2])
        shade=int(np.clip(112 + (z-.8)*17 + rng.normal(0,8),75,155))
        colors.append([shade,shade-5,shade-12,255])
    m.visual.face_colors=np.array(colors,dtype=np.uint8)
    return [m, cylinder(.95,.12,(0,0,.08),"ground",12,"base_ring")]

records=[
    scene_export(make_house(),"stone_house.glb","Modular medieval stone house with timber frame, door, windows, chimney and gable roof."),
    scene_export(make_tower(),"watch_tower.glb","Round stone watchtower with masonry bands, arrow slits, battlements and conical roof."),
    scene_export(make_rock(),"faceted_rock.glb","Procedural faceted boulder for terrain decoration.")
]
(OUT/"manifest.json").write_text(json.dumps({"generator":"NEXORA Procedural Prototype","version":1,"assets":records},indent=2)+"\n")
print(json.dumps(records,indent=2))
