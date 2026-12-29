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

All three files have a GLB 2.0 header, a JSON chunk and a binary chunk whose declared chunk boundary matches the GLB header. The first two use the `EXT_texture_webp` extension.

## Verified structure

- All three original user models import into Godot 4.3 as renderable scenes.
- The first two original models each contain one mesh primitive; the silver armor is therefore not yet separated into independently riggable plates.
- None of the three original models contains a skin, joint hierarchy or animation clip.
- The silver armor mesh bounds are approximately 0.610 × 1.001 × 0.726 m in its source coordinates. The source orientation and fit against a humanoid body still need visual inspection before any bone attachment.
- The sample model has no vertex normals in its original GLB and still needs a mesh-quality pass.
- The initial Godot import produced a warning about a non-finite face normal during LOD generation; visual cleanup remains pending.

## Base character

The workflow downloads a separate clothed CC0 humanoid base character from Grab3D. Its published rigged GLB includes a humanoid skeleton and Walk/Run animation clips. CI checks that Godot imports its skeleton, skinned mesh and both locomotion clips. This is a rig reference and preview character, not an assertion that the armor has already been fitted.

## Motion status

- The Rust tool creates separate copies of the three original GLBs with rigid-object `Idle` and `ShowcaseTurn` clips.
- The base human character has its own skeletal locomotion clips.
- The preview plays the rigid-object showcase turns and the base character's Walk clip.
- The silver armor has not yet been bound to the human skeleton. Its single combined mesh must be segmented and visually aligned before a credible character outfit can be built.
- No production gameplay colliders have been authored. Preview box colliders are only for placement/scale checks.

## Performance notes

The first two assets are approximately 10 MB each and contain about 190k–200k vertices. They need optimization, LODs, texture review and profiling before use on Android NPC crowds.
