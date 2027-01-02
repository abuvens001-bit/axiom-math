"""Seamless 256x256 ground and stone textures for the swamp, crystal and dark biomes.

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


swamp()
crystal()
dark()
