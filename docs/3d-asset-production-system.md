# NEXORA EMPIRES — 3D Asset Production System

## Goal
Build a scalable asset factory, not a sequence of isolated demo models. Every family uses reusable generators, shared scale/origin/material rules, automated validation, and visual approval.

## Production order
1. **Shared foundation:** naming, meter scale, Z-up, pivots, PBR materials, collision conventions, LOD policy, GLB import checks.
2. **Environment kit:** modular buildings, walls/gates, roads, props, vegetation, rocks and terrain pieces.
3. **Character foundation:** one humanoid base mesh, reusable skeleton, skin weights, bind pose, retarget profile, locomotion/combat animation slots.
4. **Unit roster:** derive worker, melee, ranged, cavalry and commander variants from shared rigs and modular equipment.
5. **Boss/creature system:** reusable creature rigs and animation profiles; unique silhouettes and attack sets.
6. **Biome assembler:** combine terrain, vegetation, building kits, lighting, navigation and spawn zones into coherent locations.
7. **Optimization:** LOD0/1/2, collision proxies, texture budgets, draw-call budgets, mobile performance checks.

## Non-negotiable quality gates
- Structural: file opens; valid geometry; no NaN/Inf; correct scale, axes and pivot.
- Visual: render turntable and three-quarter preview; check silhouette, proportions, materials, seams and clipping.
- Character: skeleton hierarchy, bind pose, skin-weight sanity, animation playback and retarget test.
- World: asset fits biome palette, ground contact is correct, collision/navigation work.
- Engine: import into the actual game engine and verify on a mobile-oriented quality preset.

## Current prototype status
The existing house, tower and boulder are **technical blockout prototypes only**. They are not final art and must not be described as production-quality. The registry in `tools/nexora_3d/asset_catalog.json` is the source of truth for asset families and required deliverables.

## Execution policy
Work on `feat/nexora-3d-engine-prototype` only. Keep `main` untouched. Build and validate one pipeline layer at a time, but design shared contracts first so later families do not need to be rebuilt around incompatible conventions.

## Biome assembly presets

The first data-driven location presets live in `tools/nexora_3d/biomes.json`:
- `temperate_forest`
- `open_plains`
- `snowlands`
- `arid_frontier`

Each preset describes terrain slope and water profile, vegetation family/density, compatible building sets, lighting/fog, spawn zones, navigation blockers and landmarks. `validate_biomes.py` checks required fields, unique IDs and valid density/range constraints in CI. These are validated configuration presets, not yet assembled playable maps; runtime terrain streaming, navmesh baking and scene composition remain future integration tasks.
