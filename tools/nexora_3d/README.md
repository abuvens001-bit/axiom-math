# NEXORA 3D Engine — prototype

This branch is an isolated asset-generation prototype. It does not change the game's main branch and is not merged.

## Implemented in this prototype

Run `python tools/nexora_3d/generate_assets.py` to create three deterministic GLB assets:

- `stone_house.glb` — separate walls, foundation, roof slopes, timber frame, windows, door, chimney and masonry accents.
- `watch_tower.glb` — cylindrical stone shaft, masonry bands, arrow slits, battlements, conical roof and entrance.
- `faceted_rock.glb` — procedural low-poly boulder.

Each object is exported as a GLB scene with separate named mesh components and a manifest containing dimensions, part count and file size.

## Generation modes and status

| Mode | Status | Intended use |
|---|---|---|
| Procedural architecture | Implemented prototype | Houses, towers, walls and modular buildings |
| Procedural organic props | Implemented prototype | Rocks and simple terrain props |
| TripoSR single-image reconstruction | Existing experimental workflow on parent feature branch | Rough concept meshes, not production architecture |
| True multi-view reconstruction (COLMAP / equivalent) | Not implemented yet | Reconstructing from separate calibrated/overlapping photos |
| AI mesh generation + retopology/material pipeline | Not implemented yet | More complex unique props and organic assets |

The procedural mode is intentionally the dependable architecture path: it creates known, editable components instead of guessing hidden geometry from one picture.

## Validation

The GitHub Actions workflow checks that all three GLBs load, contain multiple geometry components, have non-zero dimensions and are large enough to be plausible prototype files. This is a structural check, not a visual-art-quality certification. Open the GLBs in a glTF viewer and inspect them in Godot before production use.

## Reproduce locally

```bash
python -m pip install numpy trimesh
python tools/nexora_3d/generate_assets.py
```

Generated files are written to `assets/generated/procedural-prototype/`.
