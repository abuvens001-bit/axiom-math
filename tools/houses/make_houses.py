"""Five medieval houses. Run: blender -b --python tools/houses/make_houses.py -- OUT_DIR
All geometry and textures are generated here (no third-party assets).
Blender is Z-up; the front of every house faces -Y, which becomes +Z in Godot."""
import json
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from PIL import Image

OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
TEX = os.path.join(OUT, "textures")
PREVIEW = os.path.join(OUT, "preview")
SIZE = 512
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


# ---------------------------------------------------------------- textures
def noise(seed, fx, fy):
    """Tileable noise in 0..1; larger fx/fy give finer detail on that axis."""
    r = np.random.default_rng(seed).standard_normal((SIZE, SIZE))
    ky = np.fft.fftfreq(SIZE) * SIZE
    kx = ky[None, :]
    ky = ky[:, None]
    f = np.fft.fft2(r) * np.exp(-((kx / fx) ** 2 + (ky / fy) ** 2))
    n = np.fft.ifft2(f).real
    return (n - n.min()) / (n.max() - n.min())


def texture(name, color):
    seed = sum(map(ord, name))
    broad, fine = noise(seed, 6, 6), noise(seed + 1, 90, 90)
    height = 0.6 * broad + 0.4 * fine
    shade = 0.82 + 0.28 * broad + 0.16 * (fine - 0.5)
    if name.startswith("wood"):
        grain = noise(seed + 2, 3, 70)
        height = grain
        shade = 0.65 + 0.7 * grain + 0.12 * (fine - 0.5)
    elif name == "thatch":
        straw = noise(seed + 2, 120, 5)
        height = straw
        shade = 0.55 + 0.9 * straw
    elif name == "brick":
        row = np.arange(SIZE)[:, None] // 32
        col = (np.arange(SIZE)[None, :] + (row % 2) * 32) // 64
        mortar = ((np.arange(SIZE)[:, None] % 32) < 4) | (((np.arange(SIZE)[None, :] + (row % 2) * 32) % 64) < 4)
        tone = np.random.default_rng(seed).uniform(0.75, 1.2, (16, 9))[row % 16, col % 8]
        shade = np.where(mortar, 1.45, tone * (0.85 + 0.3 * fine))
        height = np.where(mortar, 0.1, 0.7 + 0.3 * fine)
    rgb = np.clip(np.array(color)[None, None, :] * shade[..., None], 0, 255).astype(np.uint8)
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 3.0
    dy = (np.roll(height, 1, 0) - np.roll(height, -1, 0)) * 3.0
    n = np.dstack((-dx, -dy, np.ones_like(dx)))
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    os.makedirs(TEX, exist_ok=True)
    albedo, normal = os.path.join(TEX, name + "_albedo.png"), os.path.join(TEX, name + "_normal.png")
    Image.fromarray(rgb).save(albedo)
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).resize((SIZE // 2, SIZE // 2)).save(normal)
    return albedo, normal


PALETTE = {
    "plaster_cream": (214, 196, 158), "plaster_white": (222, 216, 200), "plaster_ochre": (196, 150, 92),
    "stone": (132, 126, 114), "brick": (150, 78, 56), "wood_dark": (78, 51, 33),
    "wood_light": (140, 96, 56), "wood_green": (66, 92, 68), "tile_red": (150, 66, 45),
    "tile_slate": (78, 86, 100), "shingle": (102, 74, 50), "thatch": (184, 148, 82),
    "iron": (52, 52, 56), "glass": (64, 92, 112),
}
ROUGH = {"iron": 0.45, "glass": 0.12, "tile_slate": 0.7}


def material(name):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    albedo, normal = texture(name, PALETTE[name])
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nodes, links = m.node_tree.nodes, m.node_tree.links
    bsdf = nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = ROUGH.get(name, 0.9)
    bsdf.inputs["Metallic"].default_value = 0.6 if name == "iron" else 0.0
    color = nodes.new("ShaderNodeTexImage")
    color.image = bpy.data.images.load(albedo)
    links.new(color.outputs["Color"], bsdf.inputs["Base Color"])
    bumps = nodes.new("ShaderNodeTexImage")
    bumps.image = bpy.data.images.load(normal)
    bumps.image.colorspace_settings.name = "Non-Color"
    nmap = nodes.new("ShaderNodeNormalMap")
    links.new(bumps.outputs["Color"], nmap.inputs["Color"])
    links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return m


# ---------------------------------------------------------------- geometry
class House:
    def __init__(self, seed):
        self.rng = random.Random(seed)
        self.parts = {}  # material -> (verts, faces, uvs); one mesh per material

    def solid(self, mat, verts, faces, center, basis, uv_scale=0.5):
        """Adds a convex solid given in local coordinates."""
        v, f, uv = self.parts.setdefault(mat, ([], [], []))
        offset = len(v)
        inner = sum((Vector(p) for p in verts), Vector()) / len(verts)
        extent = [max(p[i] for p in verts) - min(p[i] for p in verts) for i in range(3)]
        shift = (self.rng.random(), self.rng.random())
        v.extend(Vector(center) + basis @ Vector(p) for p in verts)
        for face in faces:
            p = [Vector(verts[i]) for i in face]
            normal = (p[1] - p[0]).cross(p[2] - p[0])
            if normal.dot(sum(p, Vector()) / len(p) - inner) < 0:
                face, p, normal = face[::-1], p[::-1], -normal
            axis = max(range(3), key=lambda i: abs(normal[i]))
            a, b = sorted((i for i in range(3) if i != axis), key=lambda i: -extent[i])
            f.append([offset + i for i in face])
            uv.extend((q[a] * uv_scale + shift[0], q[b] * uv_scale + shift[1]) for q in p)

    def box(self, mat, center, size, basis=None, bevel=0.0):
        basis = basis or Matrix.Identity(3)
        h = [s / 2 for s in size]
        b = min(bevel, min(h) * 0.6)
        signs = [(sx, sy, sz) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        if b <= 0:
            verts = [(s[0] * h[0], s[1] * h[1], s[2] * h[2]) for s in signs]
            faces = [[i for i, s in enumerate(signs) if s[a] == d] for a in range(3) for d in (-1, 1)]
            faces = [[q[0], q[1], q[3], q[2]] for q in faces]
            return self.solid(mat, verts, faces, center, basis)
        verts, index = [], {}
        for s in signs:
            for a in range(3):
                index[s, a] = len(verts)
                verts.append(tuple(s[i] * (h[i] if i == a else h[i] - b) for i in range(3)))
        faces = []
        for a in range(3):
            o, p = [i for i in range(3) if i != a]
            for d in (-1, 1):
                ring = []
                for so, sp in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    s = [0, 0, 0]
                    s[a], s[o], s[p] = d, so, sp
                    ring.append(index[tuple(s), a])
                faces.append(ring)
        for axis in range(3):  # edges parallel to `axis`
            o, p = [i for i in range(3) if i != axis]
            for so in (-1, 1):
                for sp in (-1, 1):
                    lo, hi = [0, 0, 0], [0, 0, 0]
                    lo[axis], hi[axis] = -1, 1
                    lo[o] = hi[o] = so
                    lo[p] = hi[p] = sp
                    lo, hi = tuple(lo), tuple(hi)
                    faces.append([index[lo, o], index[hi, o], index[hi, p], index[lo, p]])
        faces += [[index[s, 0], index[s, 1], index[s, 2]] for s in signs]
        self.solid(mat, verts, faces, center, basis)

    def beam(self, mat, start, end, width=0.14, depth=0.1):
        start, end = Vector(start), Vector(end)
        along = end - start
        ex = along.normalized()
        side = Y if abs(ex.dot(Y)) < 0.9 else X
        ez = ex.cross(side).normalized()
        ey = ez.cross(ex)
        self.box(mat, (start + end) / 2, (along.length, depth, width), Matrix((ex, ey, ez)).transposed(), 0.02)

    def masonry(self, x0, x1, y0, y1, z0, z1, mat="stone", course=0.22, stone=0.42):
        """Individual blocks around the four sides over a mortar core."""
        self.box(mat, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0 - 0.1, y1 - y0 - 0.1, z1 - z0))
        rows = max(1, round((z1 - z0) / course))
        h = (z1 - z0) / rows
        for row in range(rows):
            z = z0 + h * (row + 0.5)
            for along_x, a0, a1, fixed in ((True, x0, x1, y0), (True, x0, x1, y1), (False, y0, y1, x0), (False, y0, y1, x1)):
                a = a0 - (self.rng.random() * stone * 0.6)
                while a < a1:
                    w = stone * self.rng.uniform(0.65, 1.35)
                    lo, hi = max(a, a0), min(a + w, a1)
                    if hi - lo > 0.08:
                        pos = ((lo + hi) / 2, fixed, z) if along_x else (fixed, (lo + hi) / 2, z)
                        t = self.rng.uniform(0.11, 0.17)
                        size = (hi - lo - 0.03, t, h - 0.035) if along_x else (t, hi - lo - 0.03, h - 0.035)
                        self.box(mat, pos, size, bevel=0.03)
                    a += w

    def roof(self, mat, cx, cy, width, depth, eave, rise, over=0.35, wall="plaster_white",
             turn=False, row_len=0.3, tile_w=0.24, thick=0.045, gables=True):
        """Gable roof. Ridge runs along X, or along Y when turn=True."""
        ridge, across = (Y, X) if turn else (X, Y)
        length, span = (depth, width) if turn else (width, depth)
        centre = Vector((cx, cy, eave))
        half = span / 2 + over
        slope = math.hypot(half, rise * half / (span / 2))
        top = rise
        low = top - rise * half / (span / 2)
        for side in (-1, 1):
            foot = across * (side * half) + Z * low
            up = (Z * top - foot).normalized()
            normal = ridge.cross(up).normalized()
            if normal.z < 0:
                normal = -normal
            basis = Matrix((ridge, up, normal)).transposed()
            total = length + 2 * over
            self.box("wood_dark", centre + foot + up * slope / 2 - normal * 0.05, (total - 0.06, slope, 0.07), basis)
            rows = max(2, int(slope / row_len))
            step = slope / rows
            for r in range(rows):
                n = max(1, int(total / tile_w))
                w = total / n
                for c in range(-1, n + 1):
                    a = -total / 2 + (c + 0.5 + 0.5 * (r % 2)) * w
                    lo, hi = max(a - w / 2, -total / 2), min(a + w / 2, total / 2)
                    if hi - lo < 0.05:
                        continue
                    pos = centre + ridge * ((lo + hi) / 2) + foot + up * (step * (r + 0.55)) + normal * (0.012 + self.rng.random() * 0.012)
                    tilt = basis @ Matrix.Rotation(-0.07, 3, "X")
                    self.box(mat, pos, (hi - lo - 0.014, step * 1.18, thick), tilt)
            for end in (-1, 1):  # barge boards
                edge = centre + ridge * (end * total / 2)
                self.beam("wood_dark", edge + foot, edge + Z * top, 0.16, 0.08)
        for i in range(int((length + 2 * over) / 0.34) + 1):
            a = -length / 2 - over + 0.17 + i * 0.34
            if a < length / 2 + over:
                self.box(mat, centre + ridge * a + Z * (top + 0.07), (0.3, 0.3, 0.13),
                         Matrix((ridge, across, Z)).transposed(), 0.05)
        if not gables:
            return
        for end in (-1, 1):
            base = centre + ridge * (end * length / 2)
            tri = [across * -span / 2, across * span / 2, Z * rise]
            verts = [tuple(p + ridge * t) for t in (-0.06, 0.06) for p in tri]
            faces = [[0, 1, 2], [3, 4, 5], [0, 1, 4, 3], [1, 2, 5, 4], [2, 0, 3, 5]]
            self.solid(wall, verts, faces, base, Matrix.Identity(3))
            face = base + ridge * (end * 0.08)
            self.beam("wood_dark", face - across * span / 2, face + across * span / 2, 0.14)
            self.beam("wood_dark", face, face + Z * (rise - 0.1), 0.12)
            for s in (-1, 1):
                self.beam("wood_dark", face, face + across * (s * span / 4) + Z * (rise / 2 - 0.08), 0.1)

    def walls(self, mat, cx, cy, width, depth, z0, z1, frame=True):
        self.box(mat, (cx, cy, (z0 + z1) / 2), (width, depth, z1 - z0))
        if not frame:
            return
        x0, x1, y0, y1 = cx - width / 2, cx + width / 2, cy - depth / 2, cy + depth / 2
        corners = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        for i, (ax, ay) in enumerate(corners):
            bx, by = corners[(i + 1) % 4]
            out = Vector((by - ay, ax - bx, 0)).normalized() * 0.04
            a, b = Vector((ax, ay, 0)) + out, Vector((bx, by, 0)) + out
            bays = max(2, round((b - a).length / 1.05))
            for z in (z0 + 0.08, z1 - 0.08):
                self.beam("wood_dark", a + Z * z, b + Z * z, 0.16, 0.11)
            for k in range(bays + 1):
                p = a.lerp(b, k / bays)
                self.beam("wood_dark", p + Z * z0, p + Z * z1, 0.14, 0.12)
            for k in (0, bays - 1):  # corner braces
                p, q = a.lerp(b, k / bays), a.lerp(b, (k + 1) / bays)
                if k:
                    p, q = q, p
                self.beam("wood_dark", p + Z * (z0 + 0.1), q + Z * (z1 - 0.15), 0.09, 0.08)

    def facing(self, normal):
        right = Z.cross(normal).normalized() * -1
        return right, Matrix((right, -normal, Z)).transposed()

    def window(self, pos, normal=-Y, w=0.62, h=0.72, shutters="wood_green", box=True):
        normal = Vector(normal)
        pos = Vector(pos) + normal * 0.07
        right, basis = self.facing(normal)
        put = lambda mat, dx, dz, sx, sz, out=0.0, sy=0.06, bevel=0.012: self.box(
            mat, pos + right * dx + Z * dz + normal * out, (sx, sy, sz), basis, bevel)
        put("glass", 0, 0, w, h, 0.0, 0.05)
        for dx in (-w / 2, 0, w / 2):
            put("wood_light", dx, 0, 0.07 if dx else 0.035, h + 0.06, 0.035)
        for dz in (-h / 2, 0, h / 2):
            put("wood_light", 0, dz, w + 0.06, 0.06 if dz else 0.03, 0.04)
        put("stone", 0, -h / 2 - 0.08, w + 0.24, 0.09, 0.07, 0.2, 0.02)
        put("wood_dark", 0, h / 2 + 0.09, w + 0.26, 0.11, 0.06, 0.14, 0.02)
        if shutters:
            for s in (-1, 1):
                dx = s * (w / 2 + w / 4 + 0.07)
                for k in range(3):
                    put(shutters, dx + (k - 1) * w / 6, 0, w / 6 - 0.012, h, 0.03, 0.05)
                for dz in (-h * 0.3, h * 0.3):
                    put("iron", dx, dz, w / 2, 0.045, 0.065, 0.015)
        if box:
            put("wood_dark", 0, -h / 2 - 0.2, w, 0.14, 0.14, 0.16, 0.02)

    def door(self, pos, normal=-Y, w=0.95, h=1.75):
        normal = Vector(normal)
        pos = Vector(pos) + normal * 0.09
        right, basis = self.facing(normal)
        put = lambda mat, dx, dz, sx, sz, out=0.0, sy=0.07, bevel=0.015: self.box(
            mat, pos + right * dx + Z * dz + normal * out, (sx, sy, sz), basis, bevel)
        for k in range(5):
            put("wood_light", (k - 2) * w / 5, h / 2, w / 5 - 0.012, h)
        for dz in (h * 0.22, h * 0.76):
            put("iron", -w * 0.08, dz, w * 0.8, 0.07, 0.045, 0.02)
        put("iron", w * 0.3, h * 0.48, 0.07, 0.14, 0.07, 0.05)
        for dx in (-w / 2 - 0.09, w / 2 + 0.09):
            put("wood_dark", dx, h / 2 + 0.05, 0.15, h + 0.1, 0.04, 0.16)
        put("wood_dark", 0, h + 0.13, w + 0.45, 0.18, 0.05, 0.18)
        for k, depth in enumerate((0.5, 0.28)):
            put("stone", 0, -0.07 - 0.13 * (1 - k), w + 0.5 - 0.2 * k, 0.13, depth / 2, depth, 0.03)

    def chimney(self, x, y, z0, z1, size=0.55, mat="brick"):
        if mat == "brick":
            self.box(mat, (x, y, (z0 + z1) / 2), (size, size, z1 - z0), bevel=0.02)
        else:
            self.masonry(x - size / 2, x + size / 2, y - size / 2, y + size / 2, z0, z1, mat, 0.18, 0.26)
        self.box("stone", (x, y, z1 + 0.06), (size + 0.2, size + 0.2, 0.12), bevel=0.03)
        for dx in (-size / 5, size / 5):
            self.box("brick", (x + dx, y, z1 + 0.27), (size / 4, size / 4, 0.32), bevel=0.04)

    def post_row(self, xs, y, z0, z1, mat="wood_dark"):
        for x in xs:
            self.box("stone", (x, y, z0 + 0.06), (0.26, 0.26, 0.12), bevel=0.03)
            self.beam(mat, (x, y, z0), (x, y, z1), 0.14, 0.14)
        self.beam(mat, (xs[0], y, z1), (xs[-1], y, z1), 0.14, 0.14)

    def railing(self, x0, x1, y, z):
        self.beam("wood_dark", (x0, y, z + 0.8), (x1, y, z + 0.8), 0.09, 0.1)
        for i in range(int((x1 - x0) / 0.19) + 1):
            x = x0 + i * 0.19
            self.beam("wood_light", (x, y, z), (x, y, z + 0.8), 0.055, 0.055)


# ---------------------------------------------------------------- the five houses
def cottage(h):
    h.masonry(-2.0, 2.0, -1.6, 1.6, 0, 0.75)
    h.walls("plaster_cream", 0, 0, 3.8, 3.0, 0.75, 2.45)
    h.roof("thatch", 0, 0, 3.8, 3.0, 2.45, 2.15, 0.45, "plaster_cream", row_len=0.26, tile_w=0.13, thick=0.1)
    h.door((-0.55, -1.5, 0.3), h=1.7)
    h.window((0.85, -1.5, 1.6))
    h.window((1.9, 0.2, 1.6), X)
    h.window((-1.9, -0.2, 1.6), -X)
    h.chimney(1.25, 0.55, 2.4, 4.75, 0.5, "stone")
    for i in range(14):  # stacked firewood
        h.beam("wood_light", (-2.35, -0.9 + (i % 5) * 0.17, 0.09 + (i // 5) * 0.16),
               (-2.05, -0.9 + (i % 5) * 0.17, 0.09 + (i // 5) * 0.16), 0.14, 0.14)
    return [((0, 0, 1.25), (4.1, 3.3, 2.5)), ((0, 0, 3.4), (3.8, 1.8, 1.8))]


def townhouse(h):
    h.masonry(-1.75, 1.75, -1.55, 1.55, 0, 0.55)
    h.walls("plaster_white", 0, 0, 3.4, 3.0, 0.55, 2.55)
    for x in (-1.7, -0.85, 0, 0.85, 1.7):  # joists carrying the jetty
        h.beam("wood_dark", (x, -1.2, 2.62), (x, -1.98, 2.62), 0.16, 0.14)
        h.beam("wood_dark", (x, -1.52, 2.15), (x, -1.86, 2.55), 0.12, 0.1)
    h.walls("plaster_white", 0, -0.18, 3.7, 3.5, 2.7, 4.75)
    h.roof("tile_red", 0, -0.18, 3.7, 3.5, 4.75, 2.0, 0.3, turn=True)
    h.door((-0.8, -1.5, 0.3))
    h.window((0.7, -1.5, 1.55), w=0.8)
    for x in (-1.0, 1.0):
        h.window((x, -1.93, 3.75), w=0.52)
    h.door((0, -1.93, 2.82), w=0.6, h=1.45)
    h.box("wood_light", (0, -2.25, 2.78), (1.7, 0.62, 0.1), bevel=0.02)
    h.railing(-0.82, 0.82, -2.53, 2.82)
    for s in (-1, 1):
        h.window((s * 1.85, -0.2, 3.75), s * X)
        h.window((s * 1.7, 0.2, 1.55), s * X, box=False)
    h.window((0, -1.93, 5.45), w=0.45, h=0.5, shutters=None, box=False)
    h.chimney(1.1, 0.9, 4.6, 6.7, 0.48)
    return [((0, 0, 1.35), (3.7, 3.3, 2.7)), ((0, -0.18, 3.8), (3.9, 3.7, 2.2))]


def smithy(h):
    h.masonry(-2.4, 0.8, -1.55, 1.55, 0, 1.15, "stone")
    h.walls("brick", -0.8, 0, 3.0, 2.9, 1.15, 2.7, frame=False)
    for x in (-2.3, -0.8, 0.7):
        h.beam("wood_dark", (x, -1.52, 1.15), (x, -1.52, 2.7), 0.16, 0.12)
    h.beam("wood_dark", (-2.35, -1.52, 2.65), (0.75, -1.52, 2.65), 0.18, 0.13)
    h.roof("tile_slate", -0.8, 0, 3.0, 2.9, 2.7, 1.55, 0.3, "brick")
    h.door((-1.55, -1.55, 0.25), h=1.8)
    h.window((0.0, -1.5, 1.85), shutters="wood_light", box=False)
    h.window((-2.3, 0, 1.85), -X, shutters="wood_light", box=False)
    h.chimney(-0.1, 0.75, 0.0, 5.4, 0.9, "stone")
    # open workshop with forge and anvil
    h.post_row([1.15, 2.6], -1.45, 0, 2.0)
    h.post_row([1.15, 2.6], 1.25, 0, 2.45)
    for y in (-1.45, 1.25):
        h.beam("wood_dark", (0.75, y, 2.35), (2.6, y, 2.05 if y < 0 else 2.45), 0.12, 0.12)
    h.roof("shingle", 1.75, -0.05, 1.7, 2.8, 2.15, 0.7, 0.2, turn=True, gables=False)
    h.masonry(1.7, 2.6, 0.45, 1.15, 0, 0.8, "brick", 0.14, 0.28)
    h.box("iron", (2.15, 0.8, 0.84), (0.6, 0.45, 0.08), bevel=0.02)
    h.beam("wood_dark", (1.55, -0.75, 0), (1.55, -0.75, 0.45), 0.38, 0.38)
    h.box("iron", (1.55, -0.75, 0.55), (0.34, 0.2, 0.16), bevel=0.03)
    h.box("iron", (1.55, -0.75, 0.69), (0.62, 0.22, 0.12), bevel=0.04)
    return [((-0.8, 0, 1.4), (3.3, 3.2, 2.8)), ((-0.8, 0, 3.4), (3.0, 1.6, 1.2)),
            ((2.15, 0.8, 0.5), (0.9, 0.7, 1.0))]


def merchant(h):
    h.masonry(-2.55, 2.55, -1.65, 1.65, 0, 0.7)
    h.walls("plaster_ochre", 0, 0, 4.9, 3.1, 0.7, 2.75)
    h.walls("plaster_white", 0, -0.08, 5.0, 3.3, 2.85, 4.85)
    h.box("wood_dark", (0, -0.08, 2.8), (5.15, 3.45, 0.14), bevel=0.04)
    h.roof("tile_slate", 0, -0.08, 5.0, 3.3, 4.85, 1.9, 0.35, "plaster_white")
    h.door((0, -1.55, 0.3), w=1.2, h=1.95)
    for x in (-1.65, 1.65):
        h.window((x, -1.55, 1.65), w=0.85, h=0.95, box=False)
    for x in (-1.75, 1.75):
        h.window((x, -1.73, 3.85), w=0.7, h=0.9)
    # oriel bay above the entrance
    h.box("wood_light", (0, -1.98, 3.02), (1.7, 0.55, 0.16), bevel=0.04)
    for x in (-0.7, 0.7):
        h.beam("wood_dark", (x, -1.6, 2.35), (x, -2.15, 2.95), 0.14, 0.14)
    h.walls("plaster_white", 0, -1.95, 1.5, 0.45, 3.1, 4.55, frame=False)
    for x in (-0.75, 0, 0.75):
        h.beam("wood_dark", (x, -2.2, 3.05), (x, -2.2, 4.6), 0.11, 0.09)
    for x in (-0.37, 0.37):
        h.window((x, -2.16, 3.85), w=0.5, h=0.85, shutters=None, box=False)
    h.roof("tile_slate", 0, -1.92, 1.6, 0.65, 4.55, 0.55, 0.14, turn=True, row_len=0.18, tile_w=0.16)
    for s in (-1, 1):
        for y in (-0.7, 0.7):
            h.window((s * 2.5, y, 3.85), s * X, w=0.55, box=False)
        h.window((s * 2.45, 0, 1.7), s * X, box=False)
        h.chimney(s * 1.7, 0.55, 5.3, 7.0, 0.42)
    return [((0, 0, 1.4), (5.2, 3.5, 2.8)), ((0, -0.08, 3.85), (5.3, 3.6, 2.1))]


def lodge(h):
    h.masonry(-2.2, 1.4, -1.0, 1.6, 0, 0.6)
    h.walls("wood_dark", -0.4, 0.3, 3.4, 2.4, 0.6, 2.6, frame=False)
    for k in range(9):  # horizontal log courses
        z = 0.72 + k * 0.215
        for y in (-0.92, 1.52):
            h.beam("wood_dark", (-2.28, y, z), (1.48, y, z), 0.19, 0.19)
        for x in (-2.12, 1.32):
            h.beam("wood_dark", (x, -1.08, z + 0.1), (x, 1.68, z + 0.1), 0.19, 0.19)
    h.roof("shingle", -0.4, 0.3, 3.4, 2.4, 2.6, 1.85, 0.65, "wood_light")
    h.door((-0.9, -0.98, 0.45), h=1.7)
    h.window((0.55, -0.98, 1.65), shutters="wood_light")
    h.window((-2.2, 0.3, 1.65), -X, shutters="wood_light")
    for i in range(18):  # porch deck
        h.box("wood_light", (-2.17 + i * 0.208, -1.5, 0.38), (0.19, 1.1, 0.08), bevel=0.012)
    h.post_row([-2.1, -1.55, -0.25, 1.35], -1.95, 0, 2.25, "wood_light")
    h.railing(-2.1, -1.55, -1.95, 0.42)
    h.railing(-0.25, 1.35, -1.95, 0.42)
    h.roof("shingle", -0.4, -1.5, 3.6, 1.1, 2.3, 0.35, 0.12, gables=False, row_len=0.2)
    h.box("stone", (-0.9, -2.2, 0.12), (1.1, 0.4, 0.24), bevel=0.04)
    h.masonry(1.45, 2.8, -0.4, 1.4, 0, 0.4)
    h.walls("wood_light", 2.1, 0.5, 1.3, 1.7, 0.4, 1.85)
    h.roof("shingle", 2.1, 0.5, 1.3, 1.7, 1.85, 0.8, 0.22, "wood_light", turn=True)
    h.door((2.1, -0.35, 0.15), w=0.6, h=1.35)
    h.chimney(-1.5, 1.0, 2.4, 4.6, 0.5, "stone")
    return [((-0.4, 0.3, 1.3), (3.7, 2.7, 2.6)), ((-0.4, 0.3, 3.35), (3.4, 1.5, 1.5)),
            ((2.1, 0.5, 1.1), (1.4, 1.8, 2.2))]


HOUSES = {"cottage": cottage, "townhouse": townhouse, "smithy": smithy, "merchant": merchant, "lodge": lodge}


# ---------------------------------------------------------------- export and preview
def build(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    house = House(sum(map(ord, name)))
    boxes = HOUSES[name](house)
    triangles = 0
    for mat, (verts, faces, uvs) in house.parts.items():
        mesh = bpy.data.meshes.new(mat)
        mesh.from_pydata(verts, [], faces)
        layer = mesh.uv_layers.new(name="UVMap")
        for loop, value in zip(layer.data, uvs):
            loop.uv = value
        mesh.materials.append(material(mat))
        mesh.update()
        bpy.context.collection.objects.link(bpy.data.objects.new(mat, mesh))
        triangles += sum(len(f) - 2 for f in faces)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_tangents=True)
    render(name)
    # Blender (x, y, z) becomes Godot (x, z, -y).
    collision = [{"position": [c[0], c[2], -c[1]], "size": [s[0], s[2], s[1]]} for c, s in boxes]
    return {"bytes": os.path.getsize(path), "triangles": triangles, "materials": len(house.parts),
            "draw_calls_estimate": len(house.parts), "textures": 2 * len(house.parts),
            "texture_size": SIZE, "normal_map_size": SIZE // 2, "collision": collision}


def render(name):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = False
    scene.render.resolution_x, scene.render.resolution_y = 440, 400
    scene.world = bpy.data.worlds.new("sky")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.55, 0.68, 0.9, 1)
    bg.inputs["Strength"].default_value = 0.8
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 3.0
    lamp = bpy.data.objects.new("sun", sun)
    lamp.rotation_euler = (math.radians(48), 0, math.radians(-32))
    scene.collection.objects.link(lamp)
    ground = bpy.data.meshes.new("ground")
    ground.from_pydata([(-20, -20, -0.02), (20, -20, -0.02), (20, 20, -0.02), (-20, 20, -0.02)], [], [[0, 1, 2, 3]])
    green = bpy.data.materials.new("grass")
    green.use_nodes = True
    green.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.09, 0.16, 0.05, 1)
    ground.materials.append(green)
    scene.collection.objects.link(bpy.data.objects.new("ground", ground))
    cam = bpy.data.cameras.new("cam")
    cam.lens = 52
    eye = bpy.data.objects.new("cam", cam)
    eye.location = (8.2, -13.0, 7.6)
    eye.rotation_euler = (Vector((0, 0, 2.6)) - eye.location).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(eye)
    scene.camera = eye
    scene.render.filepath = os.path.join(PREVIEW, name + ".png")
    bpy.ops.render.render(write_still=True)


os.makedirs(PREVIEW, exist_ok=True)
report = {name: build(name) for name in HOUSES}
with open(os.path.join(OUT, "houses.json"), "w") as handle:
    json.dump(report, handle, indent=2)
sheet = Image.new("RGB", (1320, 800), "white")
for i, name in enumerate(HOUSES):
    sheet.paste(Image.open(os.path.join(PREVIEW, name + ".png")).convert("RGB"), ((i % 3) * 440, (i // 3) * 400))
sheet.save(os.path.join(PREVIEW, "sheet.jpg"), quality=78)
for name, info in report.items():
    print("HOUSE", name, {k: v for k, v in info.items() if k != "collision"})
