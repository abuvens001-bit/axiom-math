# NEXORA EMPIRES — GLB asset audit

Audit date: 2026-12-29  
Source branch: `main`  
Integration branch: `feature/nexora-glb-asset-pipeline` plus Rust motion branch `feature/nexora-rust-glb-motion`

## Original files and measured GLB structure

| Original file | GLB bytes | Vertices | Triangles | UVs | Normals | Embedded textures | Skin / animation |
|---|---:|---:|---|---|---|---|---|
| `A-full-suit-of-ornate-silver-plate-armor-featuring-intricate-engraving.glb` | 10,103,992 | 190,105 | 188,221 | Yes | Yes | 2 WebP | None |
| `IMG_d258c6ec-70c5-4942-a62e-305132cd31b3.glb` | 10,073,320 | 199,482 | 199,872 | Yes | Yes | 2 WebP | None |
| `sample.glb` | 1,580,248 | 7,430 | 9,155 | Yes | No | 1 PNG | None |

All three files have a GLB 2.0 header, a JSON chunk and a binary chunk whose declared chunk boundary matches the GLB header. The first two use the `EXT_texture_webp` extension. Their material definitions include base-color and metallic/roughness textures; no normal maps were declared.

## What is and is not verified

- Verified by binary inspection: GLB container, scene/node/mesh counts, accessor counts, vertex attributes, material and embedded-image declarations.
- The GLB import, asset preview launch and existing building tests passed in the completed Godot 4.3 CI run on the first feature branch. Import emitted a warning about a face with a non-finite normal during LOD generation; this still needs visual/mesh cleanup review.
- A follow-up Rust motion pipeline is being added on `feature/nexora-rust-glb-motion`. Its Rust-generated GLBs and animation import/runtime checks are pending a fresh CI run.
- Pending visual review: silhouette, texture appearance, orientation, scale in the rendered viewport and whether the IMG/sample assets depict the intended game objects.
- Not present in any of the three original files: skin, joints or animation clips. They are not rigged characters.
- The Rust tool generates separate copies under `assets/3d/animated/` with `Idle` (small pivot bob/turn) and `ShowcaseTurn` (full rigid turn) glTF clips. Original uploads remain unchanged.
- These are whole-object pivot animations only. They do not bend limbs, simulate walking, or provide skeletal animation / skin weights. Proper character locomotion requires a humanoid base mesh and a rig.
- No source GLB contains a physics collider. The preview scene adds simple box collision proxies for scale and placement checks only; these are not final gameplay colliders.

## Performance notes

The first two assets are approximately 10 MB each and contain about 190k–200k vertices. They are acceptable for a small number of showcase props, but should not be duplicated across many NPCs without optimization, LODs, texture review and profiling on target Android hardware. The sample is much lighter, but its missing normals need attention before production use.

## Preview

Open `asset_preview.tscn` in Godot 4.3 to inspect all three imported models side by side. Each model is normalized to a 3-unit height for comparison. This normalization is preview-only and does not overwrite the original assets.

## Rust-generated motion variants

`tools/glb_motion/` is a Rust command-line processor that appends standard glTF animation accessors/channels and a centered pivot to copies of the three models. CI runs Rust unit tests, generates the animated GLBs, imports both original and animated assets into Godot 4.3, checks for the `Idle` and `ShowcaseTurn` clips, and launches the preview. The preview loops `ShowcaseTurn` so rigid movement is visible. The result is a technical showcase animation, not an articulated NPC.
