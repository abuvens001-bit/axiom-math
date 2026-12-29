# NEXORA EMPIRES — GLB asset audit

Audit date: 2026-12-29  
Source branch: `main`  
Integration branch: `feature/nexora-glb-asset-pipeline`

## Original files and measured GLB structure

| Original file | GLB bytes | Vertices | Triangles | UVs | Normals | Embedded textures | Skin / animation |
|---|---:|---:|---|---|---|---|---|
| `A-full-suit-of-ornate-silver-plate-armor-featuring-intricate-engraving.glb` | 10,103,992 | 190,105 | 188,221 | Yes | Yes | 2 WebP | None |
| `IMG_d258c6ec-70c5-4942-a62e-305132cd31b3.glb` | 10,073,320 | 199,482 | 199,872 | Yes | Yes | 2 WebP | None |
| `sample.glb` | 1,580,248 | 7,430 | 9,155 | Yes | No | 1 PNG | None |

All three files have a GLB 2.0 header, a JSON chunk and a binary chunk whose declared chunk boundary matches the GLB header. The first two use the `EXT_texture_webp` extension. Their material definitions include base-color and metallic/roughness textures; no normal maps were declared.

## What is and is not verified

- Verified by binary inspection: GLB container, scene/node/mesh counts, accessor counts, vertex attributes, material and embedded-image declarations.
- Godot 4.3 CI import succeeded, but emitted a warning about a face with a non-finite normal during LOD generation; this needs visual/mesh cleanup review.
- First CI pass exposed a pre-existing GDScript parser error in `game.gd` (local variable named `trait`) and two type-inference errors in the new import test. These are being corrected on the feature branch; the project is not considered validated until a fresh CI run passes.
- Pending Godot CI: actual engine import, resource instantiation, scene parse and runtime preview.
- Pending visual review: silhouette, texture appearance, orientation, scale in the rendered viewport and whether the IMG/sample assets depict the intended game objects.
- Not present in any of the three files: skin, joints, animation clips. They must not be treated as rigged/animated characters.
- No source GLB contains a physics collider. The preview scene adds simple box collision proxies for scale and placement checks only; these are not final gameplay colliders.

## Performance notes

The first two assets are approximately 10 MB each and contain about 190k–200k vertices. They are acceptable for a small number of showcase props, but should not be duplicated across many NPCs without optimization, LODs, texture review and profiling on target Android hardware. The sample is much lighter, but its missing normals need attention before production use.

## Preview

Open `asset_preview.tscn` in Godot 4.3 to inspect all three imported models side by side. Each model is normalized to a 3-unit height for comparison. This normalization is preview-only and does not overwrite the original assets.
