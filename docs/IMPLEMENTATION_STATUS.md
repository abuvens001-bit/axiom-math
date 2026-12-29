# NEXORA EMPIRES — implementation status

This document distinguishes implemented prototype behavior from production-ready systems.

## Seven development tasks

1. **Building placement — prototype integrated**
   - Random placement checks world bounds, local slope, nearby buildings and units.
   - Wood is charged only after a valid location is found.
   - Remaining gap: no player-controlled placement preview, rotation controls, terrain-specific footprint rules or full collision query against every prop.

2. **Economy — prototype integrated**
   - A five-second timer adds income based on building-name categories.
   - Farms/fisheries generate food; forestry generates wood; mines/quarries generate stone; markets/trade buildings generate gold.
   - Remaining gap: no workers, storage caps, upkeep, transport, production chains or balancing.

3. **Unit navigation — grid prototype integrated**
   - Units can follow waypoints from an A*-style grid search that treats buildings as blocked cells.
   - Remaining gap: no terrain cost map, dynamic obstacle updates, group formations, attack-move or robust crowd avoidance. Failed or blocked routes are rejected rather than bypassed with direct movement.

4. **Save/load — prototype integrated**
   - The user://nexora_save.cfg file stores resources and building identity, terrain, rarity, trait, roof, seed and transform.
   - Schema version 2 stores resources, building identity/variants/transforms, RNG state, camera position/rotation and unit transforms. Loading now restores the saved unit count as well as positions.
   - Remaining gap: boss encounter state, quests and world-generation seed are not saved. A full migration framework for future schema changes is not yet implemented.

5. **Boss encounter — first interaction prototype**
   - The Boss Region button spawns one registered guardian in the world.
   - Tapping the guardian deals damage; defeating it grants a resource reward.
   - Remaining gap: boss AI, attacks, hazards, phases, dedicated arena generation, encounter balancing and actual unique boss models are not implemented. The five biome entries remain concepts/data, not five complete levels.

6. **Android export — preset and manual CI export workflow added**
   - An Android ARM64 export preset and a manually triggered GitHub Actions APK export workflow are included.
   - Remaining gap: no APK is claimed as built until the manual workflow succeeds. Export templates, SDK/Gradle availability, package signing and testing on a physical Android device still need verification.

7. **Automated validation — workflow expanded**
   - GitHub Actions checks Godot import, catalog definitions, gameplay service tests and a headless main-scene launch.
   - A green CI run proves only those automated checks; it does not replace visual/editor testing or Android device testing.

## Known engineering risks

- The current scene still builds the world procedurally in one game script; this should be split into dedicated world, UI and encounter controllers.
- The catalog contains 100 data entries, not 100 individually modelled 3D assets.
- Economy and combat are intentionally simplified prototypes.
- The Android export profile and workflow are not equivalent to a tested APK.
- Godot 4.3's headless dummy renderer is known to emit `Parameter \"m\" is null` during mesh teardown even when scene nodes have valid mesh resources. The automated scene audit checks for null `MeshInstance3D.mesh` references; CI uses a virtual display and software OpenGL to run the scene tests. See upstream [Godot issue #86806](https://github.com/godotengine/godot/issues/86806) and [issue #99284](https://github.com/godotengine/godot/issues/99284).
- The Godot validation workflow passed on commit `7a329265cc1ee48a99ccdeb22d66cae094a4bdf1`. Android export is still failing and no APK is available. Do not merge this branch or publish a build until the Android export and remaining manual checks are completed.
