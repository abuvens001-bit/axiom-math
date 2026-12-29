#!/usr/bin/env python3
"""Inspect GLB JSON chunks for skinning, skeleton nodes and animation clips."""
import json, struct
from pathlib import Path

root=Path("assets/generated/characters")
files=sorted(root.glob("*.glb"))
assert len(files)==3, f"Expected 3 character variants, got {len(files)}"
for path in files:
    data=path.read_bytes()
    magic,version,total=struct.unpack_from("<4sII",data,0)
    assert magic==b"glTF" and version==2 and total==len(data), f"{path}: invalid GLB header"
    length,kind=struct.unpack_from("<I4s",data,12)
    assert kind==b"JSON", f"{path}: missing JSON chunk"
    gltf=json.loads(data[20:20+length].decode("utf-8").rstrip(" \0"))
    assert gltf.get("skins"), f"{path}: no skin/skeleton exported"
    assert gltf.get("animations"), f"{path}: no animation clips exported"
    assert len(gltf.get("meshes",[]))>=8, f"{path}: too few mesh parts"
    joints=gltf["skins"][0]["joints"]
    assert len(joints)>=10, f"{path}: skeleton too small ({len(joints)} joints)"
    names=[n.get("name","") for n in gltf.get("nodes",[])]
    clips=[a.get("name","") for a in gltf["animations"]]
    assert any("Idle" in c for c in clips), f"{path}: Idle clip missing: {clips}"
    assert any("Walk" in c for c in clips), f"{path}: Walk clip missing: {clips}"
    assert any("root" in n.lower() for n in names), f"{path}: root bone missing"
    print(f"PASS {path.name}: {len(joints)} joints, {len(gltf['meshes'])} meshes, clips={clips}, {len(data)} bytes")
