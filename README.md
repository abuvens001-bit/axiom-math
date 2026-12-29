# NEXORA EMPIRES — Prototype 0.3: Terrain-Aware Building Generator

## Implemented in source
- 100 distinct building entries across 5 terrain families: Plains, Forest, Highlands, Riverlands and Marsh.
- Terrain-aware random selection.
- Procedural rolling terrain mesh with collision and vertex colors.
- 7 rarity levels, 30 traits/modifiers and 10 roof style variants.
- Randomized building dimensions, orientation, details and terrain-specific foundations.
- Rare/Epic/Legendary construction bonuses.
- Existing unit selection and movement prototype retained.

## 3D asset integration
- Original uploaded GLB files remain at the repository root.
- Mirrored copies are organized under `assets/3d/models/`.
- Open `asset_preview.tscn` in Godot 4.3 to inspect the three GLB imports side by side.
- Preview models are normalized to a common height and receive temporary box collision proxies for placement checks.
- The imported models are not yet used as NPCs or production gameplay units: none contains a skin, skeleton or animation.
- See `ASSET_AUDIT.md` for geometry counts, textures, compatibility notes and remaining visual/performance checks.

## Controls
- Tap/click a soldier to select.
- Tap/click ground to move selected soldier.
- Right-click ground to move selected soldier.
- WASD moves camera.
- Build Random spends 50 wood and creates a random building suitable for the selected terrain.

## Open
Import this folder into Godot 4.3 using `project.godot`. To inspect the uploaded GLB models, open `asset_preview.tscn`.

## Validation
GitHub Actions imports the project, validates each GLB resource, runs the building tests, launches the asset preview headlessly and launches the main scene headlessly. A passing workflow verifies engine parsing/import and basic runtime startup; it does not replace a human visual review or Android device profiling.
