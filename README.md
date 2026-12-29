# NEXORA EMPIRES — Prototype 0.3: Terrain-Aware Building Generator

## Implemented in source
- 100 distinct building entries across 5 terrain families:
  - Plains, Forest, Highlands, Riverlands, Marsh
- Terrain-aware random selection: each generated building is selected from the catalog matching the placement terrain.
- Procedural rolling terrain mesh with collision and vertex colors.
- 7 rarity levels: Worn, Common, Uncommon, Fine, Rare, Epic, Legendary.
- 30 traits/modifiers.
- 10 roof style variants.
- Randomized dimensions, orientation, decorative details and roof colors.
- Terrain-specific foundations and building palettes.
- Rare/Epic/Legendary construction bonuses.
- Existing unit selection and movement prototype retained.

## Controls
- Tap/click a soldier to select.
- Tap/click ground to move selected soldier.
- Right-click ground to move selected soldier.
- WASD moves camera.
- Build Random spends 50 wood and creates a random building suitable for the selected terrain.

## Open
Import this folder into Godot 4.x using `project.godot`.

## Validation status
This package contains source code. It has not yet been run in the Godot editor or exported to Android. Verify parser/runtime behavior in Godot 4.x before treating it as a tested build.
