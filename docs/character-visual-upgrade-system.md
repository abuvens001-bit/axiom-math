# NEXORA character identity and visual-upgrade system

## Goal
Ship usable placeholder characters early, then improve their appearance in later passes without rebuilding gameplay systems or changing the identity of units already placed in the world.

## Separation of concerns
- **Stable gameplay identity:** IDs such as `unit.worker`, `unit.guard`, and `unit.archer`. Game code, saves, inventories, orders, factions, AI, stats, and progression refer to these IDs—not filenames or mesh node names.
- **Replaceable visual asset:** GLB mesh, materials, textures, LODs, and visual details. The manifest maps each stable ID to its current asset.
- **Rig contract:** the current humanoid profile is `nexora_humanoid_v1`. Compatible upgrades preserve its bone names, hierarchy, bind-pose convention, scale, and forward-axis convention.
- **Gameplay collision:** capsule dimensions and navigation footprint belong to the gameplay/unit definition, not to the rendered mesh. Visual changes must not silently change gameplay collision.

## Upgrade tiers
1. **Blockout:** current simple prototypes; suitable for early import and gameplay integration tests, not final visual quality.
2. **Standard:** improved silhouette, cleaner proportions, coherent equipment, UVs and PBR materials.
3. **High:** detailed sculpt/retopology, textures, polished rig weights, LODs and refined animations.
4. **Hero:** bespoke detail and animation for commanders, named characters and bosses.

## Safe replacement procedure
1. Keep the same `character_id` in `character_manifest.json`.
2. Generate the improved GLB into a versioned staging location first; never overwrite the current working asset before validation.
3. Check GLB integrity, required bones, skin weights, animation names, scale, materials and bounds.
4. Compare the new asset against the rig compatibility contract.
5. Run an engine import/scene test and visually inspect the result.
6. Only after every gate passes, update the manifest's asset path/version and promote the asset. Keep the previous version available for rollback.

## Breaking changes
If a future model needs a different skeleton, do not silently swap it under the old profile. Add a new rig profile and an explicit retarget/migration step. Keep gameplay IDs stable where possible.

## Current status
The three existing GLBs are **blockout prototypes**. The manifest makes their identities and upgrade rules explicit. This does not yet mean the models have passed visual review or a Godot import test. The current animation export also needs a cleanup pass because earlier validation logs showed duplicate suffixed clip names on guard and archer.

## Validation
Run:
```bash
python tools/nexora_3d/validate_character_manifest.py
```
This checks that stable IDs are unique and every manifest entry points to an existing asset. It does not claim visual quality or engine compatibility.
