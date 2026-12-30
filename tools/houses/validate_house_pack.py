#!/usr/bin/env python3
"""Validate the five procedural house GLBs and their houses.json metadata.

Usage:
  python tools/houses/validate_house_pack.py PATH_TO_GENERATED_HOUSE_FOLDER

This uses only the Python standard library and reads the exported GLB bytes
rather than trusting the Blender generator's in-memory scene.
"""
from __future__ import annotations

import json
import struct
import sys
from pathlib import Path

EXPECTED = ("cottage", "townhouse", "smithy", "merchant", "lodge")
GLB_MAGIC = 0x46546C67
JSON_CHUNK = 0x4E4F534A
BIN_CHUNK = 0x004E4942


class ValidationError(Exception):
    pass


def read_glb(path: Path) -> tuple[dict, bytes]:
    raw = path.read_bytes()
    if len(raw) < 20:
        raise ValidationError("file is too small to be a GLB")
    magic, version, declared_length = struct.unpack_from("<III", raw, 0)
    if magic != GLB_MAGIC:
        raise ValidationError("invalid GLB magic")
    if version != 2:
        raise ValidationError(f"GLB version is {version}, expected 2")
    if declared_length != len(raw):
        raise ValidationError(
            f"header length {declared_length} does not match file size {len(raw)}"
        )

    offset = 12
    document = None
    binary = b""
    chunk_index = 0
    while offset < len(raw):
        if offset + 8 > len(raw):
            raise ValidationError("truncated chunk header")
        chunk_length, chunk_type = struct.unpack_from("<II", raw, offset)
        offset += 8
        end = offset + chunk_length
        if end > len(raw):
            raise ValidationError("chunk extends beyond file")
        chunk = raw[offset:end]
        offset = end
        if chunk_index == 0 and chunk_type != JSON_CHUNK:
            raise ValidationError("first GLB chunk is not JSON")
        if chunk_type == JSON_CHUNK:
            if document is not None:
                raise ValidationError("multiple JSON chunks")
            document = json.loads(chunk.decode("utf-8").rstrip(" \t\r\n\0"))
        elif chunk_type == BIN_CHUNK:
            binary = chunk
        chunk_index += 1

    if document is None:
        raise ValidationError("missing JSON chunk")
    return document, binary


def validate_one(root: Path, name: str, metadata: dict) -> dict:
    path = root / f"{name}.glb"
    if not path.is_file():
        raise ValidationError(f"missing {path.name}")
    doc, binary = read_glb(path)

    if doc.get("asset", {}).get("version") != "2.0":
        raise ValidationError("asset.version is not glTF 2.0")

    buffers = doc.get("buffers", [])
    if len(buffers) != 1:
        raise ValidationError(f"expected one embedded buffer, found {len(buffers)}")
    if buffers[0].get("uri"):
        raise ValidationError("GLB buffer unexpectedly uses an external URI")
    if buffers[0].get("byteLength", 0) > len(binary):
        raise ValidationError("buffer byteLength exceeds embedded BIN chunk")

    meshes = doc.get("meshes", [])
    if not meshes:
        raise ValidationError("no meshes exported")
    primitive_count = 0
    triangle_count = 0
    uv_primitive_count = 0
    position_vertices = 0
    for mesh in meshes:
        for primitive in mesh.get("primitives", []):
            primitive_count += 1
            attrs = primitive.get("attributes", {})
            if "POSITION" not in attrs:
                raise ValidationError("mesh primitive has no POSITION attribute")
            pos = doc.get("accessors", [])[attrs["POSITION"]]
            position_vertices += pos.get("count", 0)
            if "TEXCOORD_0" in attrs:
                uv_primitive_count += 1
            else:
                raise ValidationError("mesh primitive has no TEXCOORD_0 UV layer")
            if "indices" in primitive:
                index_accessor = doc["accessors"][primitive["indices"]]
                count = index_accessor.get("count", 0)
            else:
                count = pos.get("count", 0)
            mode = primitive.get("mode", 4)
            if mode == 4:
                triangle_count += count // 3
            elif mode == 5:
                triangle_count += max(0, count - 2)
            elif mode == 6:
                triangle_count += max(0, count - 2)

    if primitive_count == 0 or triangle_count == 0:
        raise ValidationError("no renderable triangle primitives")
    materials = doc.get("materials", [])
    if not materials:
        raise ValidationError("no exported materials")
    images = doc.get("images", [])
    external_images = [img.get("uri") for img in images if img.get("uri")]
    if external_images:
        raise ValidationError(f"external image URIs found: {external_images[:3]}")
    if images and any("bufferView" not in img for img in images):
        raise ValidationError("an image is not embedded in a GLB bufferView")

    collision = metadata.get("collision", [])
    if not collision:
        raise ValidationError("houses.json has no collision entries")
    bad_collision = [
        item for item in collision
        if len(item.get("size", [])) != 3
        or any(float(v) <= 0 for v in item.get("size", []))
    ]
    if bad_collision:
        raise ValidationError(f"{len(bad_collision)} collision entries have invalid sizes")

    return {
        "file": path.name,
        "bytes": path.stat().st_size,
        "mesh_count": len(meshes),
        "primitive_count": primitive_count,
        "vertices": position_vertices,
        "triangles": triangle_count,
        "materials": len(materials),
        "images": len(images),
        "uv_primitives": uv_primitive_count,
        "collision_shapes": len(collision),
        "doors": len(metadata.get("doors", [])),
        "windows": len(metadata.get("windows", [])),
        "passages": len(metadata.get("passages", [])),
    }


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    root = Path(sys.argv[1]).resolve()
    manifest = root / "houses.json"
    if not root.is_dir():
        print(f"FAIL: folder does not exist: {root}", file=sys.stderr)
        return 2
    if not manifest.is_file():
        print("FAIL: houses.json is missing", file=sys.stderr)
        return 1

    try:
        data = json.loads(manifest.read_text(encoding="utf-8"))
        missing = [name for name in EXPECTED if name not in data]
        if missing:
            raise ValidationError(f"houses.json missing entries: {missing}")
        report = {}
        for name in EXPECTED:
            report[name] = validate_one(root, name, data[name])
        print(json.dumps({"status": "PASS", "houses": report}, indent=2))
        return 0
    except (OSError, json.JSONDecodeError, KeyError, TypeError, ValueError,
            ValidationError) as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
