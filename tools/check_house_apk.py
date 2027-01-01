"""Fail if the APK lacks any house model, its textures or the collision data."""
import sys
import zipfile

apk = zipfile.ZipFile(sys.argv[1])
names = apk.namelist()
missing = []
if not any(n.endswith("assets/3d/houses/houses.json") for n in names):
    missing.append("houses.json")
for house in ("cottage", "townhouse", "smithy", "merchant", "lodge"):
    scenes = [n for n in names if f"/imported/{house}.glb-" in n]
    textures = [n for n in names if f"/imported/{house}_" in n and n.endswith(".ctex")]
    size = sum(apk.getinfo(n).file_size for n in scenes + textures)
    print(f"APK {house}: scenes={len(scenes)} textures={len(textures)} bytes={size}")
    if not scenes or not textures:
        missing.append(house)
if missing:
    sys.exit("missing from APK: " + ", ".join(missing))
