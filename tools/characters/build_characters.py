#!/usr/bin/env python3
"""Rigs and animates the project's three static statues for the game.

    python3 tools/characters/build_characters.py            # writes assets/3d/characters/*.glb
    python3 tools/characters/build_characters.py preview.png

Peasant -> village_family, plate knight -> common_knight, shield knight -> elite_commander.
Needs numpy, scipy and Pillow only.
"""
import heapq
import io
import json
import os
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy.spatial import cKDTree

import prepare

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SOURCES = {"peasant": "sample.glb", "knight": "model_img.glb", "captain": "armor_silver.glb"}
TRIANGLES = {"peasant": 3000, "knight": 6000, "captain": 8000}
BONES = ["hips", "spine", "chest", "head", "arm_L", "fore_L", "hand_L", "arm_R", "fore_R", "hand_R",
         "thigh_L", "shin_L", "foot_L", "thigh_R", "shin_R", "foot_R"]
PARENT = [-1, 0, 1, 2, 2, 4, 5, 2, 7, 8, 0, 10, 11, 0, 13, 14]
# Joint positions read off orthographic views; +X is the character's left, +Z its front.
# Order: hips spine chest neck, L shoulder elbow wrist, R ..., L hip knee ankle toe, R ...
JOINTS = {
    "peasant": {"pelvis": (0, .95, -.02), "spine": (0, 1.12, -.03), "chest": (0, 1.28, -.04), "neck": (0, 1.53, -.03),
                "L": [(.24, 1.39, -.06), (.42, 1.20, -.05), (.54, 1.03, .0), (.11, .93, -.02), (.14, .53, -.04), (.17, .10, -.07), (.18, .03, .12)],
                "R": [(-.25, 1.39, -.06), (-.43, 1.20, -.05), (-.55, 1.03, .0), (-.11, .93, -.02), (-.14, .53, -.04), (-.18, .10, -.07), (-.19, .03, .12)]},
    "knight": {"pelvis": (0, .95, 0), "spine": (0, 1.12, -.01), "chest": (0, 1.28, -.02), "neck": (0, 1.53, -.01),
               "L": [(.23, 1.39, -.03), (.36, 1.19, -.04), (.47, 1.00, .02), (.11, .93, 0), (.14, .55, -.01), (.19, .11, -.06), (.20, .03, .10)],
               "R": [(-.22, 1.39, -.03), (-.36, 1.19, -.04), (-.47, 1.00, .02), (-.11, .93, 0), (-.14, .55, -.01), (-.18, .11, -.06), (-.19, .03, .10)]},
    "captain": {"pelvis": (.03, .93, -.02), "spine": (.04, 1.10, -.04), "chest": (.05, 1.27, -.05), "neck": (.05, 1.52, -.03),
                "L": [(.27, 1.38, -.15), (.46, 1.20, -.11), (.45, 1.08, .02), (.17, .89, -.09), (.34, .56, -.17), (.42, .15, -.31), (.52, .03, -.22)],
                "R": [(-.21, 1.37, .07), (-.34, 1.16, .20), (-.23, 1.03, .36), (-.10, .89, .04), (-.30, .57, .18), (-.52, .14, .18), (-.60, .03, .30)]},
}


def skeleton(name):
    """Rest position and end point of every bone."""
    j = JOINTS[name]
    head, tail = [j["pelvis"], j["spine"], j["chest"], j["neck"]], [j["spine"], j["chest"], j["neck"], (j["neck"][0], 1.8, j["neck"][2])]
    for side in "LR":
        shoulder, elbow, wrist = (np.array(p, float) for p in j[side][:3])
        reach = wrist - elbow
        head += [shoulder, elbow, wrist]
        tail += [elbow, wrist, wrist + reach / np.linalg.norm(reach) * .13]
    for side in "LR":
        hip, knee, ankle, toe = j[side][3:]
        head += [hip, knee, ankle]
        tail += [knee, ankle, toe]
    return np.array(head, float), np.array(tail, float)


def weld(positions, faces):
    unique, index = np.unique(np.round(positions, 5), axis=0, return_inverse=True)
    faces = index.ravel()[faces]
    keep = (faces[:, 0] != faces[:, 1]) & (faces[:, 1] != faces[:, 2]) & (faces[:, 0] != faces[:, 2])
    return unique, faces[keep]


def decimate(positions, faces, target):
    """Quadric error edge collapse (Garland & Heckbert)."""
    if len(faces) <= target:
        return positions, faces
    points = [tuple(p) for p in positions.tolist()]
    tris = [list(f) for f in faces.tolist()]
    a, b, c = (positions[faces[:, i]] for i in range(3))
    normal = np.cross(b - a, c - a)
    area = np.linalg.norm(normal, axis=1)
    normal /= area[:, None] + 1e-20
    plane = np.c_[normal, -(normal * a).sum(1)]
    quad = plane[:, :, None] * plane[:, None, :] * area[:, None, None]
    total = np.zeros((len(points), 4, 4))
    for i in range(3):
        np.add.at(total, faces[:, i], quad)
    # ten unique terms of each symmetric matrix, as plain floats for speed
    pick = [(0, 0), (0, 1), (0, 2), (0, 3), (1, 1), (1, 2), (1, 3), (2, 2), (2, 3), (3, 3)]
    q = [[float(m[r, s]) for r, s in pick] for m in total]
    around = [set() for _ in points]
    for t, f in enumerate(tris):
        for v in f:
            around[v].add(t)
    version = [0] * len(points)

    def cost(i, j):
        xx, xy, xz, xw, yy, yz, yw, zz, zw, ww = [m + n for m, n in zip(q[i], q[j])]
        pi, pj = points[i], points[j]
        best = None
        for x, y, z in (pi, pj, ((pi[0] + pj[0]) / 2, (pi[1] + pj[1]) / 2, (pi[2] + pj[2]) / 2)):
            e = xx*x*x + 2*xy*x*y + 2*xz*x*z + 2*xw*x + yy*y*y + 2*yz*y*z + 2*yw*y + zz*z*z + 2*zw*z + ww
            if best is None or e < best[0]:
                best = (e, (x, y, z))
        # a little length weighting keeps triangles even where the surface is flat
        length = (pi[0]-pj[0])**2 + (pi[1]-pj[1])**2 + (pi[2]-pj[2])**2
        return best[0] + 2e-7 * length, best[1]

    def normal_of(p0, p1, p2):
        ux, uy, uz = p1[0]-p0[0], p1[1]-p0[1], p1[2]-p0[2]
        vx, vy, vz = p2[0]-p0[0], p2[1]-p0[1], p2[2]-p0[2]
        return uy*vz-uz*vy, uz*vx-ux*vz, ux*vy-uy*vx

    heap, seen = [], set()
    for f in tris:
        for i, j in ((f[0], f[1]), (f[1], f[2]), (f[2], f[0])):
            key = (min(i, j), max(i, j))
            if key not in seen:
                seen.add(key)
                heap.append((cost(*key)[0], key[0], key[1], 0, 0))
    heapq.heapify(heap)
    alive = len(tris)
    while alive > target and heap:
        _, i, j, vi, vj = heapq.heappop(heap)
        if version[i] != vi or version[j] != vj:
            continue
        spot = cost(i, j)[1]
        shared = around[i] & around[j]
        flips = False
        for v, other in ((i, j), (j, i)):
            for t in around[v] - shared:
                old = [points[k] for k in tris[t]]
                new = [spot if k == v else points[k] for k in tris[t]]
                n0, n1 = normal_of(*old), normal_of(*new)
                if n0[0]*n1[0] + n0[1]*n1[1] + n0[2]*n1[2] < 0:
                    flips = True
                    break
            if flips:
                break
        if flips:
            continue
        points[i] = spot
        q[i] = [m + n for m, n in zip(q[i], q[j])]
        for t in shared:
            for v in tris[t]:
                if v != j:
                    around[v].discard(t)
            tris[t] = None
            alive -= 1
        for t in around[j] - shared:
            tris[t][tris[t].index(j)] = i
            around[i].add(t)
        around[j] = set()
        version[j] = -1
        version[i] += 1
        near = {v for t in around[i] for v in tris[t]} - {i}
        for n in near:
            heapq.heappush(heap, (cost(i, n)[0], i, n, version[i], version[n]))
    faces = np.array([t for t in tris if t is not None and len(set(t)) == 3])
    used = np.unique(faces)
    remap = np.full(len(points), -1)
    remap[used] = np.arange(len(used))
    return np.array(points)[used], remap[faces]


def bake(source, decimated, faces, size=1024):
    """Gives every triangle its own patch of a new texture, coloured from the statue."""
    positions, old_faces, uv, image = source
    samples = np.array([[1, 0, 0], [0, 1, 0], [0, 0, 1], [1/3]*3, [.6, .2, .2], [.2, .6, .2], [.2, .2, .6],
                        [.5, .5, 0], [0, .5, .5], [.5, 0, .5]])
    points = np.concatenate([(positions[old_faces] * w[None, :, None]).sum(1) for w in samples])
    coords = np.concatenate([(uv[old_faces] * w[None, :, None]).sum(1) for w in samples]) % 1
    colours = image[(coords[:, 1] * (image.shape[0] - 1)).astype(int), (coords[:, 0] * (image.shape[1] - 1)).astype(int)]
    tree = cKDTree(points)
    grid = int(np.ceil(np.sqrt(np.ceil(len(faces) / 2))))
    cell = size // grid
    corners = [np.array([(1, 1), (cell - 3, 1), (1, cell - 3)], float),
               np.array([(cell - 1, cell - 1), (3, cell - 1), (cell - 1, 3)], float)]
    py, px = np.mgrid[0:cell, 0:cell]
    pixels = np.c_[px.ravel() + .5, py.ravel() + .5]
    lower = pixels.sum(1) < cell
    weights, masks = [], [lower, ~lower]
    for tri, mask in zip(corners, masks):
        matrix = np.column_stack([tri[1] - tri[0], tri[2] - tri[0]])
        local = np.linalg.solve(matrix, (pixels[mask] - tri[0]).T).T
        w = np.clip(np.c_[1 - local.sum(1), local], 0, 1)
        weights.append(w / w.sum(1)[:, None])
    atlas = np.zeros((size, size, 3), np.uint8)
    uvs = np.zeros((len(faces), 3, 2))
    for half in (0, 1):
        ids = np.arange(half, len(faces), 2)
        origin = np.c_[(ids // 2) % grid, (ids // 2) // grid] * cell
        where = np.einsum("pc,tcx->tpx", weights[half], decimated[faces[ids]])
        colour = colours[tree.query(where.reshape(-1, 3), workers=-1)[1]].reshape(len(ids), -1, 3)
        xy = pixels[masks[half]].astype(int)
        atlas[origin[:, 1:2] + xy[:, 1], origin[:, 0:1] + xy[:, 0]] = colour
        uvs[ids] = (origin[:, None, :] + corners[half][None]) / size
    return uvs, atlas


def segment_distance(points, a, b):
    ab = b - a
    t = np.clip((points - a) @ ab / max(ab @ ab, 1e-9), 0, 1)
    return np.linalg.norm(points - a - t[:, None] * ab, axis=1)


def skin(name, points, faces):
    head, tail = skeleton(name)
    radius = np.array([.19, .18, .19, .15, .075, .065, .06, .075, .065, .06, .10, .08, .08, .10, .08, .08])
    score = np.stack([segment_distance(points, head[i], tail[i]) / radius[i] for i in range(len(BONES))], 1)
    x, y = points[:, 0], points[:, 1]
    middle = JOINTS[name]["pelvis"][0]
    for i, bone in enumerate(BONES):
        if bone.endswith("_L"):
            score[x < middle - .03, i] = 1e3
        if bone.endswith("_R"):
            score[x > middle + .03, i] = 1e3
        if bone.startswith(("thigh", "shin", "foot")):
            score[y > 1.04, i] = 1e3
        if bone.startswith(("arm", "fore", "hand")):
            score[y < .72, i] = 1e3
    weight = np.maximum(score, .05) ** -5.0
    weight /= weight.sum(1)[:, None]
    weight[y > 1.57] = np.eye(len(BONES))[3]  # helmets and heads stay rigid
    edges = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]])
    edges = np.concatenate([edges, edges[:, ::-1]])
    count = np.bincount(edges[:, 0], minlength=len(points))[:, None] + 1e-9
    for _ in range(4):
        summed = np.zeros_like(weight)
        np.add.at(summed, edges[:, 0], weight[edges[:, 1]])
        weight = .5 * weight + .5 * summed / count
    if name == "captain":
        # The shield rides on the left forearm, the sword in the right hand.
        weight[(x > .43) & (y > .46) & (y < 1.62)] = np.eye(len(BONES))[5]
        flat = points * [1, 1, 0]
        blade = segment_distance(flat, np.array([-.43, .91, 0]), np.array([.64, 1.6, 0]))
        weight[(blade < .05) & (points[:, 2] > .16)] = np.eye(len(BONES))[9]
    top = np.argsort(-weight, axis=1)[:, :4]
    best = np.take_along_axis(weight, top, 1)
    return top, best / best.sum(1)[:, None]


def quaternion(x=0.0, y=0.0, z=0.0):
    """Rotation about the model's own axes: X first, then Z, then Y."""
    def axis(i, angle):
        v = [0, 0, 0, np.cos(angle / 2)]
        v[i] = np.sin(angle / 2)
        return v

    def mul(a, b):
        ax, ay, az, aw = a
        bx, by, bz, bw = b
        return [aw*bx + ax*bw + ay*bz - az*by, aw*by - ax*bz + ay*bw + az*bx,
                aw*bz + ax*by - ay*bx + az*bw, aw*bw - ax*bx - ay*by - az*bz]
    return mul(axis(1, y), mul(axis(2, z), axis(0, x)))


def matrix(q):
    x, y, z, w = q
    return np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)],
                     [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)],
                     [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]])


def pose(name, clip, p):
    """Bone rotations (x, y, z) at phase p in [0, 2*pi) of one clip."""
    r = {bone: [0.0, 0.0, 0.0] for bone in BONES}
    s, c = np.sin(p), np.cos(p)
    armed = name == "captain"
    # Stand naturally: lower the A-pose arms, or close the captain's fighting stance.
    if armed:
        r["thigh_R"][2], r["thigh_L"][2] = .30, -.20
        r["foot_R"][2], r["foot_L"][2] = -.30, .20
    else:
        r["arm_L"][2], r["arm_R"][2] = (-.42, .42) if name == "peasant" else (-.30, .30)
        r["fore_L"][0] = r["fore_R"][0] = -.12
    free = 0.15 if armed else 1.0  # how far weapon arms may move
    if clip == "Idle":
        r["chest"][0] = .025 * s
        r["head"][1] = .12 * np.sin(p) * (0.5 if armed else 1.0)
        r["arm_L"][0] += .03 * s * free
        r["arm_R"][0] += .03 * s * free
    elif clip == "Walk":
        stride, knee = (.30, .45) if armed else (.45, .75)
        for side, sign in (("L", 1.0), ("R", -1.0)):
            swing, lift = sign * s, max(0.0, sign * c)
            r["thigh_" + side][0] = -stride * swing
            r["shin_" + side][0] = knee * lift
            r["foot_" + side][0] = stride * swing * .5 - knee * lift * .5
            r["arm_" + side][0] += .40 * swing * free
            r["fore_" + side][0] += -.20 * max(0.0, -swing) * free
        r["spine"] = [.05, .07 * s, 0]
        r["chest"][1] = -.10 * s
    elif clip == "Work":
        beat = .5 - .5 * c
        r["spine"][0] = .28 + .12 * beat
        r["head"][0] = .10
        r["arm_R"][0] += (-1.15 + .75 * beat) * free
        r["fore_R"][0] += (-.90 + .60 * beat) * free
        r["arm_L"][0] += -.55 * free
        r["fore_L"][0] += -.55 * free
    elif clip == "Talk":
        r["head"][0] = .10 * np.sin(2 * p)
        r["head"][1] = .08 * s
        r["chest"][1] = .06 * s
        r["arm_R"][0] += (-.35 - .12 * s) * free
        r["fore_R"][0] += (-.95 - .30 * np.sin(2 * p)) * free
        r["arm_L"][0] += -.10 * (1 - c) * free
    return r


CLIPS = {"Idle": 3.2, "Walk": 1.0, "Work": 1.3, "Talk": 2.4}
KEYS = 24


def solve(name, rotations, head, points, joints, weights):
    """Linear blend skinning; returns vertices and the hip shift that grounds the feet."""
    turns, places = [None] * len(BONES), [None] * len(BONES)
    for i, bone in enumerate(BONES):
        local = matrix(quaternion(*rotations[bone]))
        parent = PARENT[i]
        if parent < 0:
            turns[i], places[i] = local, head[i]
        else:
            turns[i] = turns[parent] @ local
            places[i] = places[parent] + turns[parent] @ (head[i] - head[parent])
    moved = np.zeros_like(points)
    for k in range(4):
        for i in range(len(BONES)):
            mask = joints[:, k] == i
            if mask.any():
                moved[mask] += weights[mask, k:k + 1] * ((points[mask] - head[i]) @ turns[i].T + places[i])
    shift = -moved[:, 1].min()
    return moved + [0, shift, 0], shift


def write_glb(path, name, points, faces, uvs, atlas, joints, weights):
    head, _ = skeleton(name)
    corner = faces.ravel()
    normals = np.zeros_like(points)
    face_normal = np.cross(points[faces[:, 1]] - points[faces[:, 0]], points[faces[:, 2]] - points[faces[:, 0]])
    for i in range(3):
        np.add.at(normals, faces[:, i], face_normal)
    normals /= np.linalg.norm(normals, axis=1)[:, None] + 1e-20
    blob, views, accessors = bytearray(), [], []

    def view(data, target=None):
        while len(blob) % 4:
            blob.append(0)
        entry = {"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)}
        if target:
            entry["target"] = target
        views.append(entry)
        blob.extend(data)
        return len(views) - 1

    def add(array, component, kind, target=None, bounds=False):
        array = np.ascontiguousarray(array)
        entry = {"bufferView": view(array.tobytes(), target), "componentType": component,
                 "count": len(array), "type": kind}
        if bounds:
            entry["min"] = np.atleast_1d(array.min(0)).tolist()
            entry["max"] = np.atleast_1d(array.max(0)).tolist()
        accessors.append(entry)
        return len(accessors) - 1

    attributes = {
        "POSITION": add(points[corner].astype(np.float32), 5126, "VEC3", 34962, True),
        "NORMAL": add(normals[corner].astype(np.float32), 5126, "VEC3", 34962),
        "TEXCOORD_0": add(uvs.reshape(-1, 2).astype(np.float32), 5126, "VEC2", 34962),
        "JOINTS_0": add(joints[corner].astype(np.uint8), 5121, "VEC4", 34962),
        "WEIGHTS_0": add(weights[corner].astype(np.float32), 5126, "VEC4", 34962),
    }
    indices = add(np.arange(len(corner), dtype=np.uint32), 5125, "SCALAR", 34963)
    inverse = np.tile(np.eye(4, dtype=np.float32), (len(BONES), 1, 1))
    inverse[:, 3, :3] = -head  # column-major translation
    inverse_accessor = add(inverse.reshape(len(BONES), 16), 5126, "MAT4")
    picture = io.BytesIO()
    Image.fromarray(atlas).save(picture, "JPEG", quality=90)
    image_view = view(picture.getvalue())

    nodes = []
    for i, bone in enumerate(BONES):
        parent = PARENT[i]
        node = {"name": bone, "translation": (head[i] - (head[parent] if parent >= 0 else 0)).tolist()}
        children = [k for k, p in enumerate(PARENT) if p == i]
        if children:
            node["children"] = children
        nodes.append(node)
    mesh_node, rig = len(BONES), len(BONES) + 1
    nodes.append({"name": "Body", "mesh": 0, "skin": 0})
    nodes.append({"name": "Rig", "children": [0, mesh_node]})

    animations = []
    rest_points = points
    for clip, length in CLIPS.items():
        times = add((np.arange(KEYS + 1) / KEYS * length).astype(np.float32), 5126, "SCALAR", None, True)
        frames = [pose(name, clip, 2 * np.pi * (k % KEYS) / KEYS) for k in range(KEYS + 1)]
        channels, samplers = [], []

        def channel(node, path_name, values, kind):
            samplers.append({"input": times, "output": add(values.astype(np.float32), 5126, kind)})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": node, "path": path_name}})

        for i, bone in enumerate(BONES):
            channel(i, "rotation", np.array([quaternion(*f[bone]) for f in frames]), "VEC4")
        lifts = [solve(name, f, head, rest_points, joints, weights)[1] for f in frames]
        channel(0, "translation", np.array([head[0] + [0, lift, 0] for lift in lifts]), "VEC3")
        animations.append({"name": clip, "channels": channels, "samplers": samplers})

    document = {
        "asset": {"version": "2.0", "generator": "NEXORA character builder"},
        "scene": 0, "scenes": [{"nodes": [rig]}], "nodes": nodes,
        "meshes": [{"name": name, "primitives": [{"attributes": attributes, "indices": indices, "material": 0}]}],
        "skins": [{"inverseBindMatrices": inverse_accessor, "joints": list(range(len(BONES))), "skeleton": 0}],
        "materials": [{"name": name, "doubleSided": True, "pbrMetallicRoughness": {
            "baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.85}}],
        "textures": [{"source": 0}], "images": [{"bufferView": image_view, "mimeType": "image/jpeg", "name": name}],
        "animations": animations, "accessors": accessors, "bufferViews": views,
    }
    while len(blob) % 4:
        blob.append(0)
    document["buffers"] = [{"byteLength": len(blob)}]
    text = json.dumps(document, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as out:
        out.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)))
        out.write(struct.pack("<I4s", len(text), b"JSON") + text)
        out.write(struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob))


def draw(points, faces, colours, yaw):
    """A tiny painter's-algorithm view for checking poses."""
    c, s = np.cos(yaw), np.sin(yaw)
    p = points @ np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]).T
    image = Image.new("RGB", (300, 420), (60, 72, 84))
    pen = ImageDraw.Draw(image)
    xy = np.c_[150 + p[:, 0] * 190, 400 - p[:, 1] * 200]
    tri = p[faces]
    n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    n /= np.linalg.norm(n, axis=1)[:, None] + 1e-12
    light = .55 + .5 * np.abs(n @ [.3, .4, .86])
    for i in np.argsort(tri[:, :, 2].mean(1)):
        pen.polygon([tuple(v) for v in xy[faces[i]]], fill=tuple(np.clip(colours[i] * light[i], 0, 255).astype(int)))
    pen.line([(0, 401), (300, 401)], fill=(200, 200, 90))
    return image


def main():
    out = os.path.join(ROOT, "assets", "3d", "characters")
    os.makedirs(out, exist_ok=True)
    shots = []
    for name, source_name in SOURCES.items():
        source = prepare.load(name, os.path.join(ROOT, "assets", "3d", "models", source_name))
        points, faces = decimate(*weld(source[0], source[1]), TRIANGLES[name])
        uvs, atlas = bake(source, points, faces)
        joints, weights = skin(name, points, faces)
        path = os.path.join(out, name + ".glb")
        write_glb(path, name, points, faces, uvs, atlas, joints, weights)
        print("%s: %d triangles, %d KB" % (name, len(faces), os.path.getsize(path) // 1024))
        size = atlas.shape[0]
        centre = np.clip((uvs.mean(1) * size).astype(int), 0, size - 1)
        colours = atlas[centre[:, 1], centre[:, 0]].astype(float)
        head, _ = skeleton(name)
        for clip, phase, yaw in [("Idle", 0, 0), ("Walk", .25, -1.57), ("Walk", .75, -1.57), ("Walk", .25, -.6),
                                 ("Work", .5, -1.0), ("Talk", .3, -.5)]:
            moved, _ = solve(name, pose(name, clip, 2 * np.pi * phase), head, points, joints, weights)
            shots.append(draw(moved, faces, colours, yaw))
    if len(sys.argv) > 1:
        sheet = Image.new("RGB", (1800, 1260))
        for i, shot in enumerate(shots):
            sheet.paste(shot, ((i % 6) * 300, (i // 6) * 420))
        sheet.save(sys.argv[1])


if __name__ == "__main__":
    main()
