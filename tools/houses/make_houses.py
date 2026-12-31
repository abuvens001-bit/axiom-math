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
    "iron": (52, 52, 56), "glass": (150, 185, 205),
    "cloth_red": (132, 46, 42), "cloth_linen": (198, 186, 158), "ember": (236, 112, 34),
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
    if name == "glass":  # see-through panes; the rooms behind are real geometry
        bsdf.inputs["Alpha"].default_value = 0.3
        m.blend_method = "BLEND"
    if name == "ember":
        links.new(color.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 1.6
    return m


# ---------------------------------------------------------------- geometry
class House:
    def __init__(self, seed, far=False):
        self.far = far  # a light stand-in shown from a distance
        self.rng = random.Random(seed)
        self.parts = {}  # (group, material) -> (verts, faces, uvs); one mesh each
        # Groups: Shell, Upper and Roof (hideable for a look inside), Interior, Door_N.
        self.group = "Shell"
        self.collision, self.doors, self.windows = [], [], []
        self.passages, self.stairs, self.lights = [], [], []

    def solid(self, mat, verts, faces, center, basis, uv_scale=0.5):
        """Adds a convex solid given in local coordinates."""
        v, f, uv = self.parts.setdefault((self.group, mat), ([], [], []))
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
        if self.far:
            if max(size) < 0.2:
                return
            bevel = 0.0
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

    def block(self, center, size, tilt=0.0):
        """A collision box (Blender coordinates); tilt is the climb angle along X."""
        self.collision.append((tuple(center), tuple(size), tilt, self.group))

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
             turn=False, row_len=0.3, tile_w=0.24, thick=0.045, gables=True, gutter=False):
        """Gable roof. Ridge runs along X, or along Y when turn=True."""
        ridge, across = (Y, X) if turn else (X, Y)
        length, span = (depth, width) if turn else (width, depth)
        centre = Vector((cx, cy, eave))
        if self.far:
            row_len, tile_w, gutter = row_len * 2.4, tile_w * 5, False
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
            if gutter:  # open iron channel under the eave and a downpipe at one end
                edge = centre + foot - Z * 0.09
                self.box("iron", edge, (total, 0.03, 0.12) if not turn else (0.03, total, 0.12))
                self.box("iron", edge + across * (side * 0.09) , (total, 0.03, 0.12) if not turn else (0.03, total, 0.12))
                self.box("iron", edge + across * (side * 0.045) - Z * 0.06, (total, 0.12, 0.025) if not turn else (0.12, total, 0.025))
                top_of_pipe = edge + ridge * (length / 2 - 0.02)
                elbow = centre + ridge * (length / 2 - 0.02) + across * (side * (span / 2 + 0.15)) + Z * (low - 0.4)
                self.beam("iron", top_of_pipe, elbow, 0.07, 0.07)
                self.beam("iron", elbow, (elbow.x, elbow.y, 0.15), 0.07, 0.07)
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

    # ------------------------------------------------------------ walls with real openings
    def wall(self, mat, a, b, z0, z1, openings=(), thick=0.18, frame=True, stone_to=None,
             logs=False, core=True):
        """Axis-aligned wall from a to b (x, y), counter-clockwise so `out` points outside."""
        a, b = Vector((a[0], a[1], 0)), Vector((b[0], b[1], 0))
        along = (b - a).normalized()
        out = along.cross(Z)
        length = (b - a).length
        at = lambda t, z, off=0.0: a + along * t + out * off + Z * z
        span = lambda w, d, h: (w, d, h) if abs(along.x) > 0.5 else (d, w, h)

        holes = sorted(openings, key=lambda o: o["t"])
        cuts, last = [], 0.0
        for o in holes:
            lo, hi = o["t"] - o["w"] / 2, o["t"] + o["w"] / 2
            cuts += [(last, lo, z0, z1), (lo, hi, z0, o["z0"]), (lo, hi, o["z1"], z1)]
            last = hi
        cuts.append((last, length, z0, z1))
        for t0, t1, lo, hi in cuts:
            if t1 - t0 < 0.02 or hi - lo < 0.02:
                continue
            centre, size = at((t0 + t1) / 2, (lo + hi) / 2), span(t1 - t0, thick, hi - lo)
            if core:
                self.box(mat, centre, size)
            self.block(centre, size)

        def free(lo, hi):
            """Parts of the wall length not interrupted by an opening between heights lo..hi."""
            parts, start = [], 0.0
            for o in holes:
                if o["z0"] < hi and o["z1"] > lo:
                    parts.append((start, o["t"] - o["w"] / 2))
                    start = o["t"] + o["w"] / 2
            parts.append((start, length))
            return [(s, e) for s, e in parts if e - s > 0.06]

        if stone_to is not None:  # individual stones on the outer face
            rows = max(1, round((stone_to - z0) / (0.45 if self.far else 0.2)))
            h = (stone_to - z0) / rows
            for row in range(rows):
                for start, end in free(z0 + h * row, z0 + h * (row + 1)):
                    t = start
                    while t < end - 0.05:
                        w = min((1.3 if self.far else 0.4) * self.rng.uniform(0.65, 1.35), end - t)
                        deep = self.rng.uniform(0.07, 0.12)
                        self.box("stone", at(t + w / 2, z0 + h * (row + 0.5), thick / 2 + deep / 2 - 0.02),
                                 span(w - 0.025, deep, h - 0.025), bevel=0.028)
                        t += w
        if logs:
            z = z0 + 0.11
            while z < z1 - 0.2:
                for start, end in free(z - 0.1, z + 0.1):
                    self.beam("wood_dark", at(start - (0.14 if start == 0 else 0), z, 0.03),
                              at(end + (0.14 if end == length else 0), z, 0.03), 0.2, thick + 0.04)
                z += 0.212
        if frame:
            face = thick / 2 + 0.02
            bottom = (stone_to or z0) + 0.07
            # The top plate sits low enough to stay under the eaves.
            for z in (bottom, z1 - 0.36):
                for start, end in free(z - 0.07, z + 0.07):
                    self.beam("wood_dark", at(start, z, face), at(end, z, face), 0.15, 0.08)
            posts = [0.07, length - 0.07]
            for o in holes:
                posts += [o["t"] - o["w"] / 2 - 0.07, o["t"] + o["w"] / 2 + 0.07]
            for start, end in free(bottom, z1):
                if end - start > 1.5:
                    posts.append((start + end) / 2)
                if end - start > 0.55:  # brace
                    self.beam("wood_dark", at(start + 0.1, bottom, face), at(min(end - 0.1, start + 0.8), z1 - 0.4, face), 0.09, 0.06)
            for t in posts:
                self.beam("wood_dark", at(t, bottom - 0.07, face), at(t, z1 - 0.3, face), 0.13, 0.09)

        for o in holes:
            t, w, lo, hi = o["t"], o["w"], o["z0"], o["z1"]
            if o["kind"] == "window":
                self.window(at, span, out, o, thick)
            elif o["kind"] == "door":
                self.door(at, span, o, thick)
            else:  # open passage between rooms
                for s in (-1, 1):
                    self.box("wood_dark", at(t + s * (w / 2 + 0.04), (lo + hi) / 2), span(0.08, thick + 0.05, hi - lo), bevel=0.015)
                self.box("wood_dark", at(t, hi + 0.05), span(w + 0.18, thick + 0.05, 0.12), bevel=0.015)
                if o["kind"] == "passage":
                    mid = at(t, lo)
                    self.passages.append((tuple(mid + out * 0.6), tuple(mid - out * 0.6)))

    def window(self, at, span, out, o, thick):
        t, w, z = o["t"], o["w"], (o["z0"] + o["z1"]) / 2
        h = o["z1"] - o["z0"]
        put = lambda mat, dx, dz, sx, sz, off=0.0, sy=0.06, bevel=0.012: self.box(
            mat, at(t + dx, z + dz, off), span(sx, sy, sz), bevel=bevel)
        put("glass", 0, 0, w, h, 0.02, 0.02, 0.0)
        for s in (-1, 1):  # jambs, head and sill line the reveal
            put("wood_light", s * (w / 2 - 0.03), 0, 0.06, h, 0.0, thick + 0.06)
            put("wood_light", 0, s * (h / 2 - 0.03), w, 0.06, 0.0, thick + 0.06)
        put("wood_light", 0, 0, 0.04, h, 0.02, 0.05)
        put("wood_light", 0, 0, w, 0.04, 0.02, 0.05)
        put("stone", 0, -h / 2 - 0.05, w + 0.24, 0.09, thick / 2 + 0.06, 0.2, 0.02)
        put("wood_dark", 0, h / 2 + 0.07, w + 0.26, 0.11, thick / 2 + 0.05, 0.14, 0.02)
        shutters = o.get("shutters")
        if shutters:
            for s in (-1, 1):
                dx = s * (w / 2 + w / 4 + 0.07)
                face = thick / 2 + 0.07
                for k in range(3):
                    put(shutters, dx + (k - 1) * w / 6, 0, w / 6 - 0.012, h, face, 0.045)
                for dz in (-h * 0.3, h * 0.3):
                    put("iron", dx - s * 0.03, dz, w / 2 + 0.06, 0.045, face + 0.032, 0.015)
                    put("iron", s * (w / 2 + 0.05), dz, 0.05, 0.1, face + 0.02, 0.05)
        if o.get("flowers"):
            put("wood_dark", 0, -h / 2 - 0.19, w, 0.14, thick / 2 + 0.13, 0.16, 0.02)
            for k in range(5):
                put("cloth_red", (k - 2) * w / 5.5, -h / 2 - 0.08, 0.08, 0.1, thick / 2 + 0.13, 0.08, 0.02)
        self.block(at(t, z, 0.02), span(w, 0.06, h))
        self.windows.append((tuple(at(t, z, 0.8)), tuple(at(t, z, -0.6))))

    def door(self, at, span, o, thick):
        """A separate node whose origin is the hinge; it swings into the house."""
        t, w, z0, z1 = o["t"], o["w"], max(o["z0"], 0.11), o["z1"]
        h = z1 - z0
        for s in (-1, 1):
            self.box("wood_dark", at(t + s * (w / 2 + 0.06), z0 + h / 2), span(0.12, thick + 0.1, h), bevel=0.02)
        self.box("wood_dark", at(t, z1 + 0.08), span(w + 0.36, thick + 0.1, 0.16), bevel=0.02)
        if o.get("step"):
            self.box("stone", at(t, 0.04, thick / 2 + 0.2), span(w + 0.3, 0.36, 0.08), bevel=0.02)
        previous, self.group = self.group, "Door_%d" % len(self.doors)
        leaf, height = w - 0.05, h - 0.04
        planks = max(4, int(leaf / 0.18))
        for k in range(planks):
            self.box("wood_light", at(t - leaf / 2 + (k + 0.5) * leaf / planks, z0 + h / 2),
                     span(leaf / planks - 0.01, 0.07, height), bevel=0.012)
        for dz in (h * 0.2, h * 0.78):
            for off in (-0.04, 0.04):
                self.box("iron", at(t - w * 0.08, z0 + dz, off), span(w * 0.8, 0.02, 0.07), bevel=0.008)
            self.box("iron", at(t - leaf / 2 + 0.02, z0 + dz), span(0.06, 0.11, 0.14), bevel=0.02)
        for off in (-0.08, 0.08):  # handle on both faces
            self.box("iron", at(t + w * 0.32, z0 + h * 0.5, off), span(0.05, 0.05, 0.16), bevel=0.015)
        self.group = previous
        hinge = at(t - leaf / 2, z0)
        self.doors.append({"name": "Door_%d" % len(self.doors), "hinge": tuple(hinge),
                           "center": tuple(at(t, z0 + h / 2) - hinge), "size": span(leaf, 0.08, height),
                           "upper": previous == "Upper"})

    def room_shell(self, mat, x0, x1, y0, y1, z0, z1, front=(), back=(), left=(), right=(), **kw):
        """Four walls; opening "at" is the x (front/back) or y (left/right) of its centre."""
        h = lambda items, origin, sign: [dict(o, t=(o["at"] - origin) * sign) for o in items]
        self.wall(mat, (x0, y0), (x1, y0), z0, z1, h(front, x0, 1), **kw)
        self.wall(mat, (x1, y0), (x1, y1), z0, z1, h(right, y0, 1), **kw)
        self.wall(mat, (x1, y1), (x0, y1), z0, z1, h(back, x1, -1), **kw)
        self.wall(mat, (x0, y1), (x0, y0), z0, z1, h(left, y1, -1), **kw)

    def partition(self, mat, x, y0, y1, z0, z1, door_y, width=0.85, height=1.85):
        previous = self.group
        self.wall(mat, (x, y0), (x, y1), z0, z1,
                  [{"kind": "passage", "t": door_y - y0, "w": width, "z0": z0, "z1": z0 + height}],
                  thick=0.12, frame=False)
        self.group = previous

    # ------------------------------------------------------------ floors, stairs, furniture
    def floor(self, x0, x1, y0, y1, top=0.1, thick=0.3, solid=False):
        n = max(1, round((y1 - y0) / 0.24))
        w = (y1 - y0) / n
        for k in range(n):
            self.box("wood_light", ((x0 + x1) / 2, y0 + (k + 0.5) * w, top - thick / 2), (x1 - x0, w - 0.008, thick), bevel=0.008)
        if solid:
            self.block(((x0 + x1) / 2, (y0 + y1) / 2, top - thick / 2), (x1 - x0, y1 - y0, thick))

    def floor_with_stairwell(self, x0, x1, y0, y1, top, thick, opening_x0, opening_x1, opening_y0, opening_y1):
        """Build an upper floor as four solid sections, leaving a real stairwell opening."""
        ox0, ox1 = max(x0, opening_x0), min(x1, opening_x1)
        oy0, oy1 = max(y0, opening_y0), min(y1, opening_y1)
        if ox0 >= ox1 or oy0 >= oy1:
            self.floor(x0, x1, y0, y1, top=top, thick=thick, solid=True)
            return
        sections = (
            (x0, ox0, y0, y1),
            (ox1, x1, y0, y1),
            (ox0, ox1, y0, oy0),
            (ox0, ox1, oy1, y1),
        )
        for ax0, ax1, ay0, ay1 in sections:
            if ax1 - ax0 > 0.04 and ay1 - ay0 > 0.04:
                self.floor(ax0, ax1, ay0, ay1, top=top, thick=thick, solid=True)

    def beams(self, x0, x1, y0, y1, z):
        n = max(2, int((x1 - x0) / 0.8))
        for k in range(n + 1):
            x = x0 + 0.08 + k * (x1 - x0 - 0.16) / n
            self.beam("wood_dark", (x, y0, z), (x, y1, z), 0.14, 0.12)

    def stair(self, x_low, x_high, y, width, z0, z1):
        steps = max(8, round((z1 - z0) / 0.2))
        run, rise = (x_high - x_low) / steps, (z1 - z0) / steps
        for k in range(steps):
            self.box("wood_light", (x_low + run * (k + 0.5), y, z0 + rise * (k + 1) - 0.035), (abs(run) + 0.03, width, 0.07), bevel=0.012)
        self.beam("wood_dark", (x_low, y - width / 2, z0 + 0.02), (x_high, y - width / 2, z1 - 0.08), 0.16, 0.07)
        angle = math.atan((z1 - z0) / (x_high - x_low))
        normal = Vector((-math.sin(angle), 0, math.cos(angle)))
        length = math.hypot(x_high - x_low, z1 - z0)
        centre = Vector(((x_low + x_high) / 2, y, (z0 + z1) / 2)) - normal * 0.05
        self.block(centre, (length, width, 0.1), angle)
        self.stairs.append(((x_low, y, z0), (x_high, y, z1)))

    def light(self, x, y, z, reach=3.2):
        self.box("iron", (x, y, z + 0.14), (0.02, 0.02, 0.22))
        self.box("ember", (x, y, z), (0.09, 0.09, 0.12), bevel=0.02)
        self.box("iron", (x, y, z + 0.08), (0.14, 0.14, 0.03))
        self.lights.append(((x, y, z - 0.12), reach))

    def table(self, x, y, w=0.9, d=0.6, z=0.1):
        self.box("wood_light", (x, y, z + 0.7), (w, d, 0.07), bevel=0.02)
        for sx in (-1, 1):
            for sy in (-1, 1):
                self.box("wood_dark", (x + sx * (w / 2 - 0.08), y + sy * (d / 2 - 0.08), z + 0.34), (0.07, 0.07, 0.68), bevel=0.012)
        self.barrel(x - w / 4, y, z + 0.735, 0.05, 0.13, hoops=False)
        self.box("cloth_linen", (x + w / 5, y, z + 0.745), (0.2, 0.2, 0.015))
        self.block((x, y, z + 0.37), (w, d, 0.74))

    def stool(self, x, y, z=0.1):
        self.box("wood_light", (x, y, z + 0.43), (0.32, 0.32, 0.06), bevel=0.02)
        for sx in (-1, 1):
            for sy in (-1, 1):
                self.box("wood_dark", (x + sx * 0.11, y + sy * 0.11, z + 0.2), (0.05, 0.05, 0.4))

    def bed(self, x, y, z=0.1, length=1.6, width=0.8):
        """Long axis along Y, head at +Y."""
        self.box("wood_dark", (x, y, z + 0.22), (width, length, 0.2), bevel=0.03)
        self.box("cloth_linen", (x, y, z + 0.38), (width - 0.08, length - 0.1, 0.14), bevel=0.05)
        self.box("cloth_red", (x, y - length * 0.18, z + 0.47), (width - 0.05, length * 0.6, 0.07), bevel=0.03)
        self.box("cloth_linen", (x, y + length / 2 - 0.22, z + 0.51), (width - 0.24, 0.26, 0.11), bevel=0.05)
        for dy, h in ((length / 2, 0.8), (-length / 2, 0.55)):
            self.box("wood_dark", (x, y + dy, z + h / 2), (width + 0.06, 0.08, h), bevel=0.025)
        self.block((x, y, z + 0.28), (width, length, 0.56))

    def chest(self, x, y, z=0.1):
        self.box("wood_dark", (x, y, z + 0.2), (0.62, 0.38, 0.4), bevel=0.05)
        for dx in (-0.2, 0.2):
            self.box("iron", (x + dx, y, z + 0.2), (0.06, 0.4, 0.42), bevel=0.015)
        self.block((x, y, z + 0.2), (0.62, 0.38, 0.4))

    def crate(self, x, y, z=0.1, s=0.42):
        self.box("wood_light", (x, y, z + s / 2), (s, s, s), bevel=0.02)
        for dz in (0.05, s - 0.05):
            self.box("wood_dark", (x, y, z + dz), (s + 0.025, s + 0.025, 0.06), bevel=0.012)
        self.block((x, y, z + s / 2), (s, s, s))

    def barrel(self, x, y, z=0.1, r=0.22, height=0.55, hoops=True):
        rings = [(0, r * 0.82), (height / 2, r), (height, r * 0.82)]
        for (za, ra), (zb, rb) in zip(rings, rings[1:]):
            verts = [(math.cos(i * math.pi / 5) * rr, math.sin(i * math.pi / 5) * rr, zz)
                     for zz, rr in ((za, ra), (zb, rb)) for i in range(10)]
            faces = [[i, (i + 1) % 10, (i + 1) % 10 + 10, i + 10] for i in range(10)]
            faces += [[base, base + i, base + i + 1] for base in (0, 10) for i in range(1, 9)]
            self.solid("wood_light", verts, faces, (x, y, z), Matrix.Identity(3))
        if hoops:
            for dz in (height * 0.18, height * 0.82):
                self.box("iron", (x, y, z + dz), (r * 1.75, r * 1.75, 0.04), bevel=0.06)
            self.block((x, y, z + height / 2), (r * 1.8, r * 1.8, height))

    def shelf(self, x, y, w, z=0.1, depth=0.28, goods=True):
        """A free-standing rack with its width along X."""
        for sx in (-1, 1):
            self.box("wood_dark", (x + sx * w / 2, y, z + 0.75), (0.07, depth, 1.5), bevel=0.012)
        for level in (0.25, 0.75, 1.25):
            self.box("wood_light", (x, y, z + level), (w, depth, 0.05), bevel=0.008)
            if not goods:
                continue
            p = -w / 2 + 0.14
            while p < w / 2 - 0.1:
                kind = self.rng.choice(["cloth_red", "cloth_linen", "brick", "iron", "wood_dark"])
                h = self.rng.uniform(0.09, 0.24)
                self.box(kind, (x + p, y, z + level + 0.025 + h / 2), (0.13, 0.15, h), bevel=0.035)
                p += 0.2
        self.block((x, y, z + 0.75), (w, depth, 1.5))

    def hearth(self, x, y, z=0.1, w=0.95):
        """Fireplace opening towards -Y."""
        for sx in (-1, 1):
            self.masonry(x + sx * w / 2 - 0.1, x + sx * w / 2 + 0.1, y - 0.22, y + 0.12, z, z + 0.8, "stone", 0.2, 0.22)
        self.box("brick", (x, y + 0.14, z + 0.45), (w, 0.08, 0.9))
        self.box("stone", (x, y - 0.06, z + 0.9), (w + 0.36, 0.5, 0.16), bevel=0.04)
        self.box("stone", (x, y - 0.14, z + 0.03), (w + 0.2, 0.55, 0.06), bevel=0.02)
        for k in range(3):
            self.beam("wood_dark", (x - 0.22, y - 0.14 + k * 0.08, z + 0.1), (x + 0.22, y - 0.06 - k * 0.06, z + 0.14), 0.07, 0.07)
            self.box("ember", (x - 0.14 + k * 0.14, y - 0.1, z + 0.18 + 0.04 * (k == 1)), (0.09, 0.09, 0.16), bevel=0.04)
        self.block((x, y - 0.05, z + 0.5), (w + 0.3, 0.45, 1.0))
        self.lights.append(((x, y - 0.5, z + 0.5), 2.6))

    def rug(self, x, y, w, d, z=0.1):
        self.box("cloth_red", (x, y, z + 0.008), (w, d, 0.014))
        self.box("cloth_linen", (x, y, z + 0.018), (w - 0.18, d - 0.18, 0.008))

    def chimney(self, x, y, z0, z1, size=0.55, mat="brick"):
        if mat == "brick":
            self.box(mat, (x, y, (z0 + z1) / 2), (size, size, z1 - z0), bevel=0.02)
        else:
            self.masonry(x - size / 2, x + size / 2, y - size / 2, y + size / 2, z0, z1, mat, 0.18, 0.26)
        self.box("stone", (x, y, z1 + 0.06), (size + 0.2, size + 0.2, 0.12), bevel=0.03)
        for dx in (-size / 5, size / 5):
            self.box("brick", (x + dx, y, z1 + 0.27), (size / 4, size / 4, 0.32), bevel=0.04)

    def chimney_breast(self, x, y, size, top):
        self.box("brick", (x, y, top / 2), (size, size, top), bevel=0.02)
        self.block((x, y, top / 2), (size, size, top))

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
def win(at, w, z0, z1, shutters="wood_green", flowers=False):
    return {"kind": "window", "at": at, "w": w, "z0": z0, "z1": z1, "shutters": shutters, "flowers": flowers}


def door(at, w, z1, z0=0.0, step=True):
    return {"kind": "door", "at": at, "w": w, "z0": z0, "z1": z1, "step": step}


def cottage(h):
    h.room_shell("plaster_cream", -1.9, 1.9, -1.5, 1.5, 0, 2.45, stone_to=0.75,
                 front=[door(-0.55, 0.95, 1.98), win(1.0, 0.62, 1.24, 1.96, flowers=True)],
                 right=[win(0.2, 0.62, 1.24, 1.96)], left=[win(-0.2, 0.62, 1.24, 1.96)],
                 back=[win(1.2, 0.55, 1.3, 1.95)])
    for i in range(14):  # stacked firewood
        h.beam("wood_light", (-2.4, -0.9 + (i % 5) * 0.17, 0.09 + (i // 5) * 0.16),
               (-2.1, -0.9 + (i % 5) * 0.17, 0.09 + (i // 5) * 0.16), 0.14, 0.14)
    h.group = "Interior"
    h.floor(-1.85, 1.85, -1.45, 1.45)
    h.partition("plaster_cream", 0.55, -1.42, 1.42, 0, 2.4, -0.25)
    h.hearth(-0.9, 1.18)
    h.box("brick", (-0.9, 1.25, 1.7), (0.55, 0.3, 1.45), bevel=0.02)
    h.table(-1.4, 0.2, 0.7, 0.55)
    h.stool(-1.4, -0.3)
    h.stool(-0.8, 0.25)
    h.rug(-0.65, -0.45, 0.9, 0.7)
    h.bed(1.4, 0.72, length=1.35)
    h.chest(1.45, -1.15)
    h.light(-0.45, 0.0, 2.1)
    h.light(1.2, -0.1, 2.1, 2.4)
    h.group = "Roof"
    h.beams(-1.85, 1.85, -1.45, 1.45, 2.38)
    h.roof("thatch", 0, 0, 3.8, 3.0, 2.45, 2.15, 0.45, "plaster_cream", row_len=0.26, tile_w=0.13, thick=0.1)
    h.chimney(-0.9, 1.0, 2.4, 4.75, 0.5, "stone")
    h.block((0, 0, 3.4), (3.8, 1.8, 1.8))


def townhouse(h):
    h.room_shell("plaster_white", -1.7, 1.7, -1.5, 1.5, 0, 2.64, stone_to=0.55,
                 front=[door(-0.8, 0.95, 2.06), win(0.7, 0.8, 1.2, 1.92, flowers=True)],
                 left=[win(0.2, 0.62, 1.2, 1.92)], right=[win(0.2, 0.62, 1.2, 1.92)])
    h.group = "Interior"
    h.floor(-1.65, 1.65, -1.45, 1.45)
    h.stair(1.3, -1.55, 1.05, 0.68, 0.1, 2.8)
    h.table(0.75, -0.1)
    h.stool(0.75, -0.65)
    h.stool(1.4, -0.1)
    h.chest(-1.35, 0.1)
    h.barrel(1.35, -1.12)
    h.crate(-1.3, 1.12)
    h.rug(-0.6, -0.6, 1.0, 0.8)
    h.light(-0.3, -0.2, 2.3, 3.0)
    h.group = "Upper"
    for x in (-1.7, -0.85, 0, 0.85, 1.7):  # joists carrying the jetty
        h.beam("wood_dark", (x, -1.2, 2.6), (x, -1.98, 2.6), 0.16, 0.12)
        h.beam("wood_dark", (x, -1.55, 2.2), (x, -1.86, 2.55), 0.12, 0.1)
    # Leave a clear stairwell slot instead of placing a solid floor over the stairs.
    h.floor_with_stairwell(-1.85, 1.85, -1.93, 0.69, 2.8, 0.16,
                           -1.65, 1.42, 0.68, 1.42)
    # Keep the stair landing open at the left end so residents can leave the
    # stairwell, while guarding the exposed edge across the rest of the floor.
    h.railing(-1.0, 1.42, 0.25, 2.8)
    h.block((0.21, 0.25, 3.2), (2.42, 0.10, 0.8))
    h.floor(-1.85, -1.55, 0.69, 1.57, top=2.8, thick=0.16, solid=True)
    h.room_shell("plaster_white", -1.85, 1.85, -1.93, 1.57, 2.66, 4.75,
                 front=[win(-1.0, 0.52, 3.4, 4.12), win(1.0, 0.52, 3.4, 4.12),
                        door(0.0, 0.62, 4.3, z0=2.8, step=False)],
                 left=[win(-0.2, 0.62, 3.4, 4.12)], right=[win(-0.2, 0.62, 3.4, 4.12)])
    h.partition("plaster_white", 0.45, -1.84, 0.69, 2.8, 4.7, -1.35)
    h.bed(1.38, -0.05, z=2.8, length=1.4)
    h.table(-0.6, -0.75, 0.8, 0.55, z=2.8)
    h.stool(-0.6, -1.3, z=2.8)
    h.shelf(-0.45, 0.45, 0.8, z=2.8)
    h.railing(-1.1, 1.78, 0.66, 2.8)  # guard along the open stairwell
    h.block((0.34, 0.66, 3.2), (2.88, 0.08, 0.85))
    h.rug(1.15, -1.3, 0.8, 0.6, z=2.8)
    h.rug(-0.6, -0.9, 1.0, 0.8, z=2.8)
    h.light(-0.6, -0.5, 4.45, 3.0)
    h.light(1.15, -0.6, 4.45, 2.6)
    h.box("wood_light", (0, -2.25, 2.74), (1.7, 0.62, 0.1), bevel=0.02)
    h.railing(-0.82, 0.82, -2.53, 2.8)
    h.block((0, -2.25, 2.74), (1.7, 0.62, 0.1))
    h.block((0, -2.53, 3.2), (1.7, 0.08, 0.85))
    h.group = "Roof"
    h.beams(-1.8, 1.8, -1.88, 1.52, 4.68)
    h.roof("tile_red", 0, -0.18, 3.7, 3.5, 4.75, 2.0, 0.3, turn=True, gutter=True)
    h.box("glass", (0, -2.02, 5.45), (0.45, 0.04, 0.5))
    for dx in (-0.25, 0, 0.25):
        h.box("wood_light", (dx, -2.04, 5.45), (0.05, 0.05, 0.56), bevel=0.012)
    for dz in (-0.27, 0, 0.27):
        h.box("wood_light", (0, -2.04, 5.45 + dz), (0.55, 0.05, 0.05), bevel=0.012)
    h.chimney(1.1, 0.9, 4.6, 6.7, 0.48)
    h.block((0, -0.18, 5.55), (3.0, 3.5, 1.5))


def smithy(h):
    h.room_shell("brick", -2.3, 0.7, -1.45, 1.45, 0, 2.7, frame=False, stone_to=1.15,
                 front=[door(-1.55, 0.95, 2.05), win(0.0, 0.62, 1.5, 2.2, "wood_light")],
                 left=[win(0.0, 0.62, 1.5, 2.2, "wood_light")])
    for x in (-2.3, -0.8, 0.7):
        h.beam("wood_dark", (x, -1.6, 1.15), (x, -1.6, 2.38), 0.16, 0.1)
    h.beam("wood_dark", (-2.35, -1.58, 2.32), (0.75, -1.58, 2.32), 0.18, 0.12)
    h.group = "Interior"
    h.floor(-2.25, 0.65, -1.4, 1.4)
    h.partition("plaster_cream", -0.75, -1.37, 1.37, 0, 2.65, -0.55)
    h.bed(-1.75, 0.66, length=1.35)
    h.chest(-1.0, 1.1)
    h.box("stone", (-0.1, 0.27, 0.62), (0.62, 0.1, 0.7), bevel=0.03)
    for k in range(3):  # indoor hearth in the chimney breast
        h.box("ember", (-0.26 + k * 0.16, 0.22, 0.5), (0.11, 0.05, 0.14 + 0.05 * (k == 1)), bevel=0.02)
    h.lights.append(((-0.1, -0.1, 0.7), 2.4))
    h.table(0.15, -1.08, 0.75, 0.45)
    h.barrel(0.4, -0.3)
    for k in range(5):  # tool rack
        y = -0.55 + k * 0.17
        h.box("wood_dark", (0.56, y, 1.35), (0.03, 0.035, 0.5))
        h.box("iron", (0.55, y, 1.62), (0.06, 0.12, 0.08), bevel=0.02)
    h.box("wood_dark", (0.58, -0.21, 1.5), (0.04, 0.95, 0.07))
    h.light(-1.45, -0.4, 2.3, 2.6)
    h.light(-0.1, -0.75, 2.3, 2.6)
    h.group = "Shell"
    # open workshop with forge and anvil
    h.post_row([1.15, 2.6], -1.45, 0, 2.0)
    h.post_row([1.15, 2.6], 1.25, 0, 2.45)
    h.masonry(1.7, 2.6, 0.45, 1.15, 0, 0.8, "brick", 0.14, 0.28)
    h.box("iron", (2.15, 0.8, 0.84), (0.6, 0.45, 0.08), bevel=0.02)
    for k in range(5):
        h.box("ember", (1.97 + k * 0.09, 0.8 + 0.07 * (k % 2), 0.9), (0.08, 0.1, 0.05), bevel=0.02)
    h.beam("wood_dark", (1.55, -0.75, 0), (1.55, -0.75, 0.45), 0.38, 0.38)
    h.box("iron", (1.55, -0.75, 0.55), (0.34, 0.2, 0.16), bevel=0.03)
    h.box("iron", (1.55, -0.75, 0.69), (0.62, 0.22, 0.12), bevel=0.04)
    h.block((2.15, 0.8, 0.5), (0.9, 0.7, 1.0))
    h.block((1.55, -0.75, 0.38), (0.6, 0.3, 0.76))
    h.group = "Roof"
    for y in (-1.45, 1.25):
        h.beam("wood_dark", (0.75, y, 2.35), (2.6, y, 2.05 if y < 0 else 2.45), 0.12, 0.12)
    h.roof("shingle", 1.75, -0.05, 1.7, 2.8, 2.15, 0.7, 0.2, turn=True, gables=False)
    h.beams(-2.25, 0.65, -1.4, 1.4, 2.62)
    h.roof("tile_slate", -0.8, 0, 3.0, 2.9, 2.7, 1.55, 0.3, "brick", gutter=True)
    h.block((-0.8, 0, 3.45), (3.0, 1.6, 1.2))
    h.chimney(-0.1, 0.75, 2.6, 5.4, 0.9, "stone")
    h.group = "Interior"
    h.chimney_breast(-0.1, 0.75, 0.9, 2.65)


def merchant(h):
    h.room_shell("plaster_ochre", -2.45, 2.45, -1.55, 1.55, 0, 2.8, stone_to=0.7,
                 front=[door(0.0, 1.2, 2.25), win(-1.65, 0.85, 1.18, 2.12), win(1.65, 0.85, 1.18, 2.12)],
                 left=[win(0.0, 0.62, 1.36, 2.04)], right=[win(0.0, 0.62, 1.36, 2.04)])
    h.group = "Interior"
    h.floor(-2.4, 2.4, -1.5, 1.5)
    h.partition("plaster_ochre", 0.95, -1.46, 0.7, 0, 2.75, -0.6)
    h.stair(1.5, -1.6, 1.1, 0.68, 0.1, 2.95)
    h.box("wood_dark", (-1.45, -0.25, 0.55), (1.2, 0.42, 0.9), bevel=0.04)  # shop counter
    h.box("wood_light", (-1.45, -0.25, 1.03), (1.34, 0.54, 0.07), bevel=0.02)
    h.block((-1.45, -0.25, 0.57), (1.34, 0.54, 0.95))
    for x in (-1.8, -1.45, -1.1):
        h.box("cloth_red" if x == -1.45 else "cloth_linen", (x, -0.25, 1.15), (0.22, 0.3, 0.16), bevel=0.06)
    h.shelf(-1.7, 0.45, 1.1)
    h.rug(0.0, -0.6, 1.0, 1.0)
    h.crate(2.05, -1.1)
    h.crate(2.05, -1.1, z=0.52, s=0.34)
    h.crate(2.05, 0.15)
    h.barrel(1.4, 0.3)
    h.light(-0.5, -0.5, 2.45, 3.4)
    h.light(1.7, -0.5, 2.45, 2.4)
    h.group = "Upper"
    h.box("wood_dark", (0, -1.68, 2.8), (5.15, 0.2, 0.14), bevel=0.04)
    # The stair rises through an actual opening in the upper-storey floor.
    h.floor_with_stairwell(-2.5, 2.5, -1.73, 0.74, 2.95, 0.16,
                           -1.72, 1.62, 0.72, 1.48)
    # Guard the landing edge beside the stair run at y=+1.10. Add a
    # matching physics volume: decorative railing meshes alone do not stop NPCs.
    # The left end stays open: the stair arrives there.
    h.railing(-1.1, 1.62, 0.25, 2.95)
    h.block((0.26, 0.25, 3.35), (2.72, 0.10, 0.8))
    h.floor(-2.5, -1.6, 0.74, 1.57, top=2.95, thick=0.16, solid=True)
    opening = {"kind": "open", "at": 0.0, "w": 1.32, "z0": 2.95, "z1": 4.4}
    h.room_shell("plaster_white", -2.5, 2.5, -1.73, 1.57, 2.81, 4.85,
                 front=[win(-1.75, 0.7, 3.4, 4.3), win(1.75, 0.7, 3.4, 4.3), opening],
                 left=[win(-0.7, 0.55, 3.45, 4.25), win(0.7, 0.55, 3.45, 4.25)],
                 right=[win(-0.7, 0.55, 3.45, 4.25), win(0.7, 0.55, 3.45, 4.25)])
    # oriel bay above the entrance
    h.floor(-0.75, 0.75, -2.2, -1.73, top=2.95, thick=0.16, solid=True)
    for x in (-0.7, 0.7):
        h.beam("wood_dark", (x, -1.6, 2.3), (x, -2.15, 2.85), 0.14, 0.14)
    h.wall("plaster_white", (-0.75, -2.15), (0.75, -2.15), 2.95, 4.55,
           [{"kind": "window", "t": 0.38, "w": 0.45, "z0": 3.4, "z1": 4.25},
            {"kind": "window", "t": 1.12, "w": 0.45, "z0": 3.4, "z1": 4.25}], thick=0.1)
    h.wall("plaster_white", (0.75, -2.15), (0.75, -1.73), 2.95, 4.55, thick=0.1, frame=False)
    h.wall("plaster_white", (-0.75, -1.73), (-0.75, -2.15), 2.95, 4.55, thick=0.1, frame=False)
    h.partition("plaster_white", 1.0, -1.64, 0.74, 2.95, 4.8, -0.9)
    h.bed(2.0, 0.1, z=2.95, length=1.35)
    h.chest(1.5, 0.5, z=2.95)
    h.table(-1.0, -0.4, 1.1, 0.65, z=2.95)
    h.stool(-1.0, -1.05, z=2.95)
    h.stool(-1.0, 0.25, z=2.95)
    h.rug(-0.1, -0.9, 1.2, 0.9, z=2.95)
    h.railing(-1.15, 2.42, 0.71, 2.95)  # guard along the open stairwell
    h.block((0.635, 0.71, 3.35), (3.57, 0.08, 0.85))
    h.light(-0.7, -0.5, 4.5, 3.4)
    h.light(1.75, -0.4, 4.5, 2.6)
    h.group = "Roof"
    h.beams(-2.45, 2.45, -1.68, 1.52, 4.78)
    h.roof("tile_slate", 0, -0.08, 5.0, 3.3, 4.85, 1.9, 0.35, "plaster_white", gutter=True)
    h.roof("tile_slate", 0, -1.92, 1.6, 0.65, 4.55, 0.55, 0.14, turn=True, row_len=0.18, tile_w=0.16)
    for s in (-1, 1):
        h.chimney(s * 1.7, 0.55, 5.3, 7.0, 0.42)
    h.block((0, -0.08, 5.8), (5.0, 1.8, 1.8))


def lodge(h):
    h.room_shell("wood_light", -2.1, 1.3, -0.9, 1.5, 0, 2.6, frame=False, logs=True,
                 front=[door(-0.9, 0.95, 2.12, step=False), win(0.55, 0.62, 1.3, 2.0, "wood_light")],
                 left=[win(0.3, 0.62, 1.3, 2.0, "wood_light")])
    for i in range(18):  # porch deck
        h.box("wood_light", (-2.17 + i * 0.208, -1.5, 0.08), (0.19, 1.1, 0.1), bevel=0.012)
    h.post_row([-2.1, -1.55, -0.25, 1.35], -1.95, 0, 2.25, "wood_light")
    for x0, x1 in ((-2.1, -1.55), (-0.25, 1.35)):
        h.railing(x0, x1, -1.95, 0.12)
        h.block(((x0 + x1) / 2, -1.95, 0.55), (x1 - x0, 0.1, 0.85))
    h.box("stone", (-0.9, -2.2, 0.05), (1.1, 0.4, 0.1), bevel=0.03)
    h.group = "Interior"
    h.floor(-2.05, 1.25, -0.85, 1.45)
    h.partition("wood_light", 0.2, -0.82, 1.42, 0, 2.55, -0.35)
    h.hearth(-1.5, 1.15, w=0.75)
    h.box("stone", (-1.5, 1.24, 1.75), (0.5, 0.28, 1.6), bevel=0.03)
    h.table(-0.55, 0.85, 0.75, 0.55)
    h.stool(-0.55, 0.35)
    h.stool(0.0, 0.95)
    h.rug(-1.2, 0.1, 1.0, 0.8)
    for z in (0.1, 1.05):  # bunk bed
        h.bed(0.9, 0.66, z=z, length=1.35, width=0.62)
    h.box("wood_light", (-0.55, 1.37, 1.75), (0.2, 0.08, 0.24), bevel=0.04)  # antlers
    for s in (-1, 1):
        h.beam("cloth_linen", (-0.55 + s * 0.08, 1.36, 1.85), (-0.55 + s * 0.42, 1.36, 2.12), 0.05, 0.05)
        h.beam("cloth_linen", (-0.55 + s * 0.26, 1.36, 1.99), (-0.55 + s * 0.25, 1.36, 2.22), 0.04, 0.04)
    h.light(-0.9, 0.1, 2.3, 3.0)
    h.light(0.75, -0.3, 2.3, 2.2)
    h.group = "Shell"  # storage shed
    h.room_shell("wood_light", 1.45, 2.75, -0.35, 1.35, 0, 1.85, thick=0.1,
                 front=[door(2.1, 0.62, 1.55, step=False)])
    h.group = "Interior"
    h.floor(1.5, 2.7, -0.3, 1.3)
    h.crate(2.4, 1.0)
    h.barrel(1.8, 1.05)
    h.group = "Roof"
    h.beams(-2.05, 1.25, -0.85, 1.45, 2.52)
    h.roof("shingle", -0.4, 0.3, 3.4, 2.4, 2.6, 1.85, 0.65, "wood_light", gutter=True)
    h.roof("shingle", -0.4, -1.5, 3.6, 1.1, 2.3, 0.35, 0.12, gables=False, row_len=0.2)
    h.roof("shingle", 2.1, 0.5, 1.3, 1.7, 1.85, 0.8, 0.22, "wood_light", turn=True)
    h.chimney(-1.5, 1.15, 2.5, 4.6, 0.5, "stone")
    h.block((-0.4, 0.3, 3.55), (3.4, 1.5, 1.5))
    h.block((2.1, 0.5, 2.25), (1.3, 1.7, 0.7))


HOUSES = {"cottage": cottage, "townhouse": townhouse, "smithy": smithy, "merchant": merchant, "lodge": lodge}


# ---------------------------------------------------------------- export and preview
def godot(p):
    """Blender (x, y, z) becomes Godot (x, z, -y)."""
    return [round(p[0], 4), round(p[2], 4), round(-p[1], 4)]


def extent(s):
    return [round(abs(s[0]), 4), round(abs(s[2]), 4), round(abs(s[1]), 4)]


def inspect_glb(path):
    """Counts read back from the exported file itself."""
    with open(path, "rb") as handle:
        handle.seek(12)
        length = int.from_bytes(handle.read(4), "little")
        handle.read(4)
        data = json.loads(handle.read(length))
    images = data.get("images", [])
    return {"bytes": os.path.getsize(path),
            "triangles": sum(data["accessors"][p["indices"]]["count"] // 3
                             for m in data["meshes"] for p in m["primitives"]),
            "mesh_primitives": sum(len(m["primitives"]) for m in data["meshes"]),
            "materials": len(data.get("materials", [])), "embedded_images": len(images),
            "embedded_image_bytes": sum(data["bufferViews"][i["bufferView"]]["byteLength"] for i in images)}


def link(name, data=None):
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    return obj


def far_mesh(name):
    """One vertex-coloured mesh of the outside, for viewing from a distance."""
    house = House(sum(map(ord, name)), far=True)
    HOUSES[name](house)
    shade = random.Random(7)
    verts, faces, colors = [], [], []
    for (group, mat), (v, f, _) in house.parts.items():
        if group == "Interior":
            continue
        rgb = (58, 74, 92) if mat == "glass" else PALETTE[mat]
        offset = len(verts)
        verts.extend(v)
        for face in f:
            faces.append([offset + i for i in face])
            k = shade.uniform(0.86, 1.08)
            colors += [[min((c / 255 * k) ** 2.2, 1.0) for c in rgb] + [1.0]] * len(face)
    mesh = bpy.data.meshes.new("Far_mesh")
    mesh.from_pydata(verts, [], faces)
    layer = mesh.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="CORNER")
    for item, value in zip(layer.data, colors):
        item.color = value
    far = bpy.data.materials.new("far_vertex_color")
    far.use_nodes = True
    attribute = far.node_tree.nodes.new("ShaderNodeVertexColor")
    attribute.layer_name = "Col"
    bsdf = far.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.95
    far.node_tree.links.new(attribute.outputs["Color"], bsdf.inputs["Base Color"])
    mesh.materials.append(far)
    mesh.update()
    obj = link("Far", mesh)
    return obj, sum(len(face) - 2 for face in faces)


def build(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    house = House(sum(map(ord, name)))
    HOUSES[name](house)
    hinges = {d["name"]: Vector(d["hinge"]) for d in house.doors}
    groups, hidden = {}, []
    upper = {d["name"] for d in house.doors if d["upper"]} | {"Roof", "Upper"}
    for (group, mat), (verts, faces, uvs) in house.parts.items():
        if group not in groups:
            groups[group] = link(group)
            groups[group].location = hinges.get(group, Vector())
        origin = hinges.get(group, Vector())
        mesh = bpy.data.meshes.new(group + "_" + mat)
        mesh.from_pydata([v - origin for v in verts], [], faces)
        layer = mesh.uv_layers.new(name="UVMap")
        for loop, value in zip(layer.data, uvs):
            loop.uv = value
        mesh.materials.append(material(mat))
        mesh.update()
        obj = link(group + "_" + mat, mesh)
        obj.parent = groups[group]
        if group in upper:
            hidden.append(obj)
    far, far_triangles = far_mesh(name)
    far.hide_render = True
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_tangents=True)
    render(name, "", (8.2, -13.0, 7.6), 2.6, [])
    render(name, "_inside", (2.5, -8.0, 10.5), 0.8, hidden)
    info = inspect_glb(path)
    info["far_triangles"] = far_triangles
    info["collision"] = [{"position": godot(c), "size": extent(s), "tilt": round(t, 4), "group": g}
                         for c, s, t, g in house.collision]
    info["doors"] = [{"name": d["name"], "hinge": godot(d["hinge"]), "offset": godot(d["center"]),
                      "size": extent(d["size"]), "angle": 90.0, "upper": d["upper"]} for d in house.doors]
    info["windows"] = [{"outside": godot(a), "inside": godot(b)} for a, b in house.windows]
    info["passages"] = [{"from": godot(a), "to": godot(b)} for a, b in house.passages]
    info["stairs"] = [{"from": godot(a), "to": godot(b)} for a, b in house.stairs]
    info["lights"] = [{"position": godot(p), "range": r} for p, r in house.lights]
    return info


def render(name, suffix, eye_at, look_height, hidden):
    for obj in hidden:
        obj.hide_render = True
    scene = bpy.context.scene
    if scene.camera is None:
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
        link("sun", sun).rotation_euler = (math.radians(48), 0, math.radians(-32))
        ground = bpy.data.meshes.new("ground")
        ground.from_pydata([(-20, -20, -0.32), (20, -20, -0.32), (20, 20, -0.32), (-20, 20, -0.32)], [], [[0, 1, 2, 3]])
        green = bpy.data.materials.new("grass")
        green.use_nodes = True
        green.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.09, 0.16, 0.05, 1)
        ground.materials.append(green)
        link("ground", ground)
        cam = bpy.data.cameras.new("cam")
        cam.lens = 52
        scene.camera = link("cam", cam)
    scene.camera.location = eye_at
    scene.camera.rotation_euler = (Vector((0, 0, look_height)) - Vector(eye_at)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(PREVIEW, name + suffix + ".png")
    bpy.ops.render.render(write_still=True)


os.makedirs(PREVIEW, exist_ok=True)
report = {name: build(name) for name in HOUSES}
with open(os.path.join(OUT, "houses.json"), "w") as handle:
    json.dump(report, handle, indent=2)
for suffix, sheet_name in (("", "sheet.jpg"), ("_inside", "inside.jpg")):
    sheet = Image.new("RGB", (1320, 800), "white")
    for i, name in enumerate(HOUSES):
        picture = Image.open(os.path.join(PREVIEW, name + suffix + ".png")).convert("RGB")
        sheet.paste(picture, ((i % 3) * 440, (i // 3) * 400))
    sheet.save(os.path.join(PREVIEW, sheet_name), quality=75)
for name, info in report.items():
    print("HOUSE", name, {k: v for k, v in info.items() if isinstance(v, int)},
          "collision=%d doors=%d windows=%d" % (len(info["collision"]), len(info["doors"]), len(info["windows"])))
