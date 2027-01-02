"""Seamless 256x256 ground and stone textures for the six biomes outside the Ashen Lands.

Colours follow the art direction sheet. All noise is periodic, so tiles join without seams.
Run from the repository root: python3 tools/make_biome_textures.py
"""
import os
import numpy as np
from PIL import Image

SIZE = 256


def noise(seed, low, high, power=1.6):
    """Periodic noise in 0..1 with features between SIZE/high and SIZE/low pixels."""
    rng = np.random.default_rng(seed)
    f = np.fft.fftfreq(SIZE) * SIZE
    k = np.hypot(*np.meshgrid(f, f))
    keep = (k >= low) & (k <= high)
    spectrum = np.fft.fft2(rng.standard_normal((SIZE, SIZE))) * keep / np.maximum(k, 1) ** power
    field = np.fft.ifft2(spectrum).real
    a, b = np.percentile(field, [1, 99])
    return np.clip((field - a) / (b - a), 0, 1)


def cells(seed, count):
    """Periodic Voronoi: distance to the nearest point, crack width and cell number."""
    rng = np.random.default_rng(seed)
    points = rng.random((count, 2)) * SIZE
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(float)
    x = x + (noise(seed + 1, 3, 20) - 0.5) * 14
    y = y + (noise(seed + 2, 3, 20) - 0.5) * 14
    d = []
    for px, py in points:
        dx = (x - px + SIZE / 2) % SIZE - SIZE / 2
        dy = (y - py + SIZE / 2) % SIZE - SIZE / 2
        d.append(np.hypot(dx, dy))
    d = np.array(d)
    order = np.argsort(d, axis=0)[:2]
    near = np.take_along_axis(d, order, axis=0)
    return near[0], near[1] - near[0], order[0]


def ramp(t, *stops):
    at = [s[0] for s in stops]
    return np.stack([np.interp(t, at, [s[1][i] for s in stops]) for i in range(3)], axis=-1)


def mix(a, b, t):
    return a + (np.array(b, float) - a) * np.clip(t, 0, 1)[..., None]


def save(biome, name, rgb):
    folder = f"assets/textures/{biome}"
    os.makedirs(folder, exist_ok=True)
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).save(f"{folder}/{name}.png", optimize=True)


def swamp():
    big, fine = noise(1, 2, 14), noise(2, 20, 110, 0.9)
    mud = ramp(big * 0.6 + fine * 0.4, (0, (24, 24, 17)), (0.5, (52, 50, 31)), (1, (92, 84, 52)))
    save("swamp", "ground", mix(mud, (66, 86, 34), (noise(3, 4, 24) - 0.55) * 4))
    blades = noise(4, 35, 120, 0.4)
    moss = ramp(noise(5, 5, 40) * 0.5 + blades * 0.5, (0, (20, 30, 12)), (0.55, (58, 80, 26)), (1, (132, 150, 58)))
    save("swamp", "moss", moss)
    water = ramp(noise(6, 2, 10) * 0.7 + noise(7, 10, 40) * 0.3, (0, (12, 22, 20)), (0.6, (26, 44, 39)), (1, (74, 98, 86)))
    save("swamp", "water", mix(water, (104, 128, 52), (noise(8, 25, 80, 0.5) - 0.74) * 6))


def crystal():
    dist, edge, cell = cells(11, 34)
    shade = np.random.default_rng(12).random(34)[cell]
    rock = ramp(shade * 0.5 + noise(13, 12, 100, 0.9) * 0.5, (0, (20, 24, 52)), (0.5, (38, 50, 100)), (1, (82, 104, 168)))
    save("crystal", "ground", mix(rock, (12, 14, 34), 1 - edge / 3.5))
    dist, edge, cell = cells(14, 70)
    tone = np.random.default_rng(15).random(70)[cell]
    facet = ramp(tone * 0.75 + np.clip(1 - dist / 26, 0, 1) * 0.25, (0, (30, 66, 170)), (0.45, (52, 134, 228)),
                 (0.75, (120, 206, 250)), (1, (196, 160, 255)))
    save("crystal", "crystal", mix(facet, (226, 246, 255), 1 - edge / 2.2))
    dist, edge, cell = cells(16, 22)
    glow = np.clip(1 - edge / 7, 0, 1) * np.clip((noise(17, 2, 9) - 0.25) * 2, 0, 1)
    base = ramp(noise(18, 8, 70), (0, (14, 18, 42)), (1, (34, 44, 88)))
    save("crystal", "veins", mix(mix(base, (36, 132, 240), glow * 1.6), (200, 245, 255), (glow - 0.65) * 3))


def dark():
    big, fine = noise(21, 2, 16), noise(22, 18, 110, 0.9)
    ground = ramp(big * 0.55 + fine * 0.45, (0, (13, 10, 20)), (0.5, (34, 27, 47)), (1, (74, 60, 96)))
    save("dark", "ground", ground)
    dist, edge, cell = cells(23, 40)
    shade = np.random.default_rng(24).random(40)[cell]
    stone = ramp(shade * 0.45 + noise(25, 14, 100, 0.9) * 0.55, (0, (20, 17, 29)), (0.6, (50, 42, 66)), (1, (100, 86, 124)))
    save("dark", "stone", mix(stone, (8, 5, 14), 1 - edge / 4))
    dist, edge, cell = cells(26, 16)
    rift = np.clip(1 - edge / 6, 0, 1) * np.clip((noise(27, 2, 8) - 0.2) * 1.8, 0, 1)
    base = ramp(noise(28, 6, 80), (0, (8, 4, 16)), (1, (36, 22, 54)))
    save("dark", "rift", mix(mix(base, (142, 40, 226), rift * 1.7), (236, 170, 255), (rift - 0.65) * 3))


def frost():
    big, fine = noise(31, 2, 12), noise(32, 25, 110, 0.9)
    snow = ramp(big * 0.7 + fine * 0.3, (0, (150, 172, 206)), (0.5, (192, 208, 232)), (1, (232, 240, 250)))
    save("frost", "snow", snow)
    dist, edge, cell = cells(33, 18)
    shade = np.random.default_rng(34).random(18)[cell]
    ice = ramp(shade * 0.35 + noise(35, 4, 30) * 0.65, (0, (36, 92, 148)), (0.5, (78, 150, 200)), (1, (168, 220, 240)))
    save("frost", "ice", mix(ice, (226, 246, 255), 1 - edge / 2.5))
    dist, edge, cell = cells(36, 30)
    shade = np.random.default_rng(37).random(30)[cell]
    rock = ramp(shade * 0.5 + noise(38, 14, 100, 0.9) * 0.5, (0, (42, 54, 80)), (0.6, (80, 100, 134)), (1, (140, 164, 198)))
    rock = mix(rock, (24, 32, 56), 1 - edge / 3.5)
    save("frost", "rock", mix(rock, (220, 234, 250), (noise(39, 5, 30) - 0.62) * 4))


def forest():
    big, fine = noise(41, 2, 14), noise(42, 25, 120, 0.7)
    soil = ramp(big * 0.5 + fine * 0.5, (0, (10, 20, 14)), (0.5, (30, 48, 28)), (1, (70, 96, 48)))
    save("forest", "ground", mix(soil, (58, 44, 28), (noise(43, 3, 18) - 0.6) * 3))
    dist, edge, cell = cells(44, 260)
    shade = np.random.default_rng(45).random(260)[cell]
    leaves = ramp(shade * 0.8 + fine * 0.2, (0, (14, 36, 20)), (0.5, (36, 76, 34)), (0.85, (72, 116, 46)), (1, (128, 112, 48)))
    save("forest", "leaves", mix(leaves, (8, 18, 10), 1 - edge / 2.5))
    flow = noise(46, 3, 12)
    water = ramp(noise(47, 2, 14), (0, (8, 30, 24)), (1, (24, 70, 48)))
    save("forest", "glow", mix(water, (96, 232, 128), 1 - np.abs(flow - 0.5) * 11))


def sky():
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    row = y // 64
    col = (x + (row % 2) * 32) // 64 % 4
    shade = np.random.default_rng(51).random((4, 4))[row, col]
    joint = np.minimum(y % 64, (x + (row % 2) * 32) % 64)
    marble = ramp(shade * 0.35 + noise(52, 5, 60) * 0.65, (0, (132, 138, 156)), (0.55, (178, 182, 194)), (1, (214, 214, 218)))
    save("sky", "marble", mix(marble, (96, 100, 122), 1 - joint / 3.0))
    blades = noise(53, 40, 120, 0.4)
    grass = ramp(noise(54, 4, 30) * 0.55 + blades * 0.45, (0, (42, 82, 44)), (0.5, (84, 134, 62)), (1, (158, 192, 96)))
    save("sky", "grass", mix(grass, (238, 232, 244), (noise(55, 40, 90, 0.3) - 0.8) * 9))
    cloud = ramp(noise(56, 2, 9) * 0.75 + noise(57, 9, 40) * 0.25, (0, (140, 166, 214)), (0.5, (196, 212, 240)), (1, (246, 248, 255)))
    save("sky", "cloud", cloud)


swamp()
crystal()
dark()
frost()
forest()
sky()
