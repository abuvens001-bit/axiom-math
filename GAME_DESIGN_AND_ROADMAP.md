# NEXORA EMPIRES — Game Design & Technical Roadmap

## Product vision

A mobile-first 3D medieval fantasy real-time strategy game. The player explores a procedurally varied world, establishes settlements, gathers resources, develops specialized buildings, recruits units, protects trade routes and eventually challenges powerful biome guardians.

The game should be readable and playable on mid-range Android devices. Prefer clear silhouettes, stable frame times, compact UI and deterministic systems over expensive visual effects.

## Core player loop

1. Explore a region and identify its terrain, resources and risks.
2. Choose a settlement site with meaningful terrain advantages and disadvantages.
3. Place a town center and supporting buildings.
4. Assign workers and create production chains.
5. Gather, transport and spend resources.
6. Expand territory while defending settlements and routes.
7. Discover a boss region, prepare a counter-strategy and defeat its guardian.
8. Unlock new building patterns, technologies and world regions.

## Current prototype — verified scope must be distinguished from planned scope

The current source contains:
- A procedural rolling terrain mesh with collision.
- Five terrain families: Plains, Forest, Highlands, Riverlands and Marsh.
- A 100-entry building-name catalog (20 entries per terrain family).
- Seven rarity levels, 30 building traits and 10 roof style indices.
- Procedural building meshes, basic decorations and terrain-colored foundations.
- Four simple controllable units, selection and point-to-point movement.
- A small resource HUD and a random-build button.
- Five boss-biome concepts in a data registry.

Important: catalog entries are data variants, not 100 individually authored building models. Boss-biome entries are concepts only; there are no boss encounters yet. The economy has no production tick, workers, storage logistics or population simulation. Units do not yet have pathfinding or obstacle avoidance. There is no save/load or Android export. These are planned features, not completed features.

## World and biome design

Each region has:
- A terrain family and local terrain height profile.
- A resource profile.
- A movement/building suitability profile.
- A visual palette and ambient effects.
- A settlement bonus and a tactical drawback.
- Optional landmarks, ruins, resource nodes and encounter sites.

Initial terrain families:
- Plains: fertile ground, farms and roads are efficient; limited natural cover.
- Forest: timber and herbal resources; dense vegetation slows movement and blocks some building footprints.
- Highlands: stone and ore; steep slopes constrain large structures.
- Riverlands: fish and trade access; flood-prone low ground requires raised foundations.
- Marsh: rare herbs and bog iron; soft ground slows heavy units and requires stilted structures.

Future boss regions (concepts, not implemented encounters):
- Ashen Crown Caldera — Cinder Warden — ash storms.
- Moonroot Wildwood — Elder Thorn — living roots.
- Drowned Bellfen — The Mire Herald — deep bogs.
- Glasswater Reach — Tideglass Serpent — shifting currents.
- Sunscar Expanse — The Dune Colossus — heat mirages.

Boss regions should be distinct sub-regions with their own traversal rules, environmental hazards, preparation requirements, encounter phases and rewards. Avoid making a boss merely a larger health bar.

## Building system

### Categories
Residential, food production, resource extraction, processing, trade, storage, military, research, civic, defensive and special/biome structures.

### Placement rules
- Validate terrain compatibility before spending resources.
- Validate slope, footprint, clearance, proximity and settlement boundaries.
- Show a placement preview with valid/invalid feedback.
- Reserve the footprint only after the player confirms placement.
- Never silently place a building at a fallback random location.
- Provide rotate, cancel and move/upgrade actions where appropriate.

### Variation
Use a building definition plus deterministic variation data:
- Structural archetype and category.
- Terrain adaptation.
- Rarity and trait modifiers.
- One of the roof families.
- Material palette and decoration set.
- Seed for reproducible procedural details.

Rarity should affect meaningful but bounded gameplay attributes; it must not make basic progression depend on lucky rolls. Traits should be data-driven and have clear descriptions.

## Economy and settlement

Initial resources: wood, stone, food and gold. Later resource types should be introduced only when they support a clear production or progression loop.

Proposed production model:
- Buildings expose inputs, outputs, cycle duration and worker capacity.
- Workers are assigned explicitly or through a transparent auto-assignment policy.
- Production pauses with a clear reason when inputs, workers, storage or access are missing.
- Resource changes are centralized in an economy service.
- HUD values are projections of the authoritative economy state, not separate counters.
- Building placement validates and reserves costs atomically; failed placement spends nothing.

Suggested early chains:
- Woodcutter → timber storage → carpenter.
- Quarry → stone storage → mason.
- Farm → granary → mill/bakery.
- Mine → ore storage → smelter → smith.

## Units and controls

Mobile controls are the primary design target:
- Tap a unit to select; tap ground to move.
- Drag a selection rectangle for multiple units.
- A contextual action panel for build, gather, defend and interact.
- Camera pan by drag, zoom by pinch and wheel on desktop.
- Large touch targets and no critical hover-only interactions.

Movement roadmap:
1. Keep current direct movement as a temporary prototype.
2. Add terrain-aware movement speed and collision-safe steering.
3. Add NavigationRegion3D / NavigationAgent3D or a tested grid pathfinder.
4. Add group movement, formations and obstacle avoidance.
5. Add worker task assignment and combat orders.

## Boss and encounter structure

Each guardian should have:
- A discoverable lair and a preparation checklist.
- Environmental hazards tied to the biome.
- Telegraphs and readable attack patterns.
- Multiple behavior phases with state transitions.
- Counterplay based on scouting, unit composition, terrain and settlement upgrades.
- Rewards that unlock new structures, technologies or regions.

Encounter logic should be separated from unit movement and world generation. Use state machines and data-driven definitions; keep all encounter parameters testable.

## Technical architecture

Recommended separation:
- WorldGenerator: seeded terrain, regions and biome data.
- TerrainService: height, terrain family, slope and movement modifiers.
- BuildingCatalog: immutable definitions and variation metadata.
- PlacementService: footprint, terrain, slope, overlap and cost validation.
- EconomyService: resource transactions and production ticks.
- UnitController: selection, orders and group commands.
- NavigationService: path queries and movement constraints.
- EncounterDirector: boss region and encounter state.
- SaveService: versioned save schema and migration.
- UI layer: display and input only; gameplay state remains in services.

Keep data definitions separate from scene construction. Prefer small scripts with explicit inputs and outputs. Avoid putting all gameplay logic into game.gd.

## Save/load and reliability

Save data should include:
- Schema version and world seed.
- Player progression and unlocked regions.
- Resource balances and population.
- Building definitions, positions, rotations and variation seeds.
- Unit definitions, positions and orders where safe to restore.
- Encounter progress and discovered landmarks.

Use atomic writes (temporary file then replace), validate loaded data and provide migration for older schema versions. Never save transient node references.

## Performance and Android constraints

- Use deterministic seeds so world generation and bug reports can be reproduced.
- Limit active physics bodies and use simplified collision shapes.
- Use MultiMeshInstance3D for repeated vegetation and props.
- Add distance-based visibility/LOD before expanding world size.
- Avoid generating large meshes every frame.
- Profile on a real Android device before increasing terrain density or decoration counts.
- Keep a low-effects graphics option and scalable render resolution.

## Milestones and acceptance gates

### M0 — Prototype integrity
- Godot 4.3 project imports without parser/runtime errors.
- Building generation and all roof variants pass automated tests.
- Main scene launches headlessly.
- No false-green CI checks.

### M1 — Reliable building placement
- Terrain-aware preview, rotation, footprint and slope validation.
- Failed placement never spends resources.
- Buildings cannot overlap units, buildings or blocked terrain.
- Tests cover every terrain family and invalid placement case.

### M2 — Functional economy
- Central resource transactions.
- Production inputs/outputs and cycle ticks.
- Worker capacity and storage constraints.
- HUD always matches authoritative economy state.

### M3 — Unit navigation
- Multi-selection and group orders.
- Navigation around buildings and terrain obstacles.
- Terrain movement modifiers and stuck-unit recovery.
- Tests for reachability and blocked destinations.

### M4 — World progression
- Seeded region generation and resource nodes.
- Discoverable landmarks and unlock conditions.
- Versioned save/load with migration tests.

### M5 — First boss vertical slice
- One complete boss biome with environmental hazard.
- One multi-phase guardian encounter.
- Preparation, counterplay, victory rewards and replay-safe state.
- Encounter tests plus a visual playtest.

### M6 — Android vertical slice
- Export preset and installable build.
- Touch controls, UI scaling and pause/resume.
- Performance and memory profiling on a real device.
- Crash-free playtest and backup/restore test.

## Development rules

- Implement one system at a time.
- Add automated tests with each gameplay system.
- Run Godot import, targeted tests and main-scene launch after each change.
- Do not mark a feature complete until its acceptance criteria pass.
- Keep unverified features clearly labeled.
- Do not merge to main or publish a build until the owner explicitly approves.
