"""Minimal GLB reading for the character sources (numpy + Pillow only)."""
import io
import json
import struct

import numpy as np
from PIL import Image


def read(path):
    data = open(path, "rb").read()
    length = struct.unpack_from("<I", data, 12)[0]
    return json.loads(data[20:20 + length]), data[20 + length + 8:]


def accessor(doc, blob, index):
    a = doc["accessors"][index]
    view = doc["bufferViews"][a["bufferView"]]
    kind = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[a["componentType"]]
    width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    offset = view.get("byteOffset", 0) + a.get("byteOffset", 0)
    size = np.dtype(kind).itemsize * width
    stride = view.get("byteStride", size)
    raw = np.frombuffer(blob, np.uint8, stride * (a["count"] - 1) + size, offset)
    picks = (np.arange(a["count"])[:, None] * stride + np.arange(size)).ravel()
    return raw[picks].view(kind).reshape(a["count"], width)


def mesh(path):
    """Positions, faces, per-vertex UVs and the base colour image."""
    doc, blob = read(path)
    primitive = doc["meshes"][0]["primitives"][0]
    positions = accessor(doc, blob, primitive["attributes"]["POSITION"]).astype(float)
    faces = accessor(doc, blob, primitive["indices"]).reshape(-1, 3).astype(np.int64)
    uv = accessor(doc, blob, primitive["attributes"]["TEXCOORD_0"]).astype(float)
    material = doc["materials"][primitive.get("material", 0)]
    texture = doc["textures"][material["pbrMetallicRoughness"]["baseColorTexture"]["index"]]
    source = texture.get("source")
    if source is None:
        source = next(e["source"] for e in texture["extensions"].values())
    view = doc["bufferViews"][doc["images"][source]["bufferView"]]
    start = view.get("byteOffset", 0)
    image = np.array(Image.open(io.BytesIO(blob[start:start + view["byteLength"]])).convert("RGB"))
    return positions, faces, uv, image
