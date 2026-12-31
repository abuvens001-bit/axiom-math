"""Turns a static source statue into an upright, forward-facing 1.8 m figure."""
import numpy as np

import glb

HEIGHT = 1.8


def load(name, path):
    positions, faces, uv, image = glb.mesh(path)
    if name == "peasant":
        # The source holds three turnaround figures side by side; keep the middle one.
        faces = faces[np.abs(positions[faces].mean(1)[:, 0]) < 0.21]
        used = np.unique(faces)
        remap = np.full(len(positions), -1)
        remap[used] = np.arange(len(used))
        positions, uv, faces = positions[used], uv[used], remap[faces]
    positions = positions - [0, positions[:, 1].min(), 0]
    positions *= HEIGHT / positions[:, 1].max()
    if name == "captain":  # this statue faces -X
        positions = turn(positions, np.radians(90))
    if name == "peasant":  # level the line between the two hands
        x = positions[:, 0]
        left = positions[x > np.quantile(x, 0.985)].mean(0)
        right = positions[x < np.quantile(x, 0.015)].mean(0)
        across = left - right
        positions = turn(positions, np.arctan2(across[2], across[0]))
    head = positions[positions[:, 1] > HEIGHT * 0.9]
    hips = positions[np.abs(positions[:, 1] - 1.0) < 0.12]
    if name == "captain":
        centre = [0.0, 0.0, np.median(hips[:, 2])]
    else:
        centre = [(head[:, 0].min() + head[:, 0].max()) / 2, 0.0, (hips[:, 2].min() + hips[:, 2].max()) / 2]
    return positions - centre, faces, uv, image


def turn(positions, angle):
    """Rotation about Y that carries +X towards -Z."""
    c, s = np.cos(angle), np.sin(angle)
    return positions @ np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]).T
