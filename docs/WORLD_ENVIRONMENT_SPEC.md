# NEXORA EMPIRES — World, Landscape, Climate & Online Foundation

Status: design specification / implementation plan. This document defines the target architecture; it does not claim that the listed systems are already playable.

## Product target

NEXORA EMPIRES is one persistent fantasy world shared by empire simulation and direct RPG control. The player can leave the strategic view, control the same character in first- or third-person, and return without unloading or resetting the world. The environment must support a future authoritative online simulation without requiring a separate world implementation.

## 1. Landscape taxonomy

The initial five terrain families (Plains, Forest, Highlands, Riverlands, Marsh) are broad families, not the complete biome catalogue. The world generator should compose landforms, climate zones, surface materials and vegetation into regional biomes.

### Major landform families
1. Open plains and grasslands — flat to gently rolling terrain, meadows, steppe and prairie.
2. Hills and uplands — rolling ridges, plateaus, escarpments and sheltered valleys.
3. Mountain ranges — foothills, alpine slopes, rocky peaks, passes, cliffs and glacial cirques.
4. Forests — temperate deciduous, mixed woodland, coniferous taiga, dense ancient forest and sparse woodland.
5. River systems — headwaters, streams, river valleys, floodplains, deltas, oxbow lakes and waterfalls.
6. Wetlands — marsh, swamp, peat bog, reed beds and seasonally flooded ground.
7. Deserts — sand seas, gravel desert, rocky desert, badlands and dry canyons.
8. Coasts and islands — beaches, dunes, cliffs, tidal flats, lagoons, archipelagos and rocky shores.
9. Cold regions — tundra, taiga, permanent snowfields, glaciers and frozen lakes.
10. Volcanic and geothermal regions — calderas, lava fields, ash slopes, basalt formations and hot springs.
11. Caves and underground regions — cave mouths, caverns, underground rivers, crystal chambers and subterranean biomes.
12. Fantasy anomaly regions — rare magical ecology layered over a plausible base landform; these must remain geographically connected to the surrounding world.

### Regional composition rules
- A biome is not a single painted texture. It is a data profile combining elevation, slope, temperature, moisture, drainage, soil, vegetation density, surface material and spawn tables.
- Generate continuous transitions: meadow to woodland, foothills to alpine rock, riverbank to floodplain, wetland to dry ground, snowline to bare rock.
- Use climate and altitude to determine plausible biome placement. Avoid arbitrary checkerboard biome borders.
- Rivers flow downhill from catchments; lakes occupy depressions; wetlands form around shallow water tables and floodplains.
- Settlements, roads, building suitability and resource distribution query the same terrain data rather than maintaining separate terrain guesses.

## 2. Procedural terrain pipeline

Recommended generation stages:
1. World seed and macro-region layout.
2. Low-frequency continental elevation and drainage basins.
3. Mountain chains, plateaus, valleys and coastlines.
4. Erosion-inspired shaping and slope/height analysis.
5. River, lake and wetland placement from drainage.
6. Climate fields: latitude/region, altitude, temperature and moisture.
7. Biome classification and transition masks.
8. Local detail: rocks, cliffs, soil variation, grass, shrubs and trees.
9. Roads, settlement sites, ruins, resources and points of interest.
10. Chunk streaming, level-of-detail and collision generation.

Use deterministic seeds so a world can be regenerated consistently. Keep the authoritative terrain metadata separate from visual meshes. Generate collision at a lower detail level than rendering where safe.

## 3. Time, seasons and climate

The world clock is authoritative simulation state:
- Dawn, morning, noon, afternoon, sunset, dusk and night.
- Calendar with configurable day length and season duration.
- Spring, summer, autumn and winter; climate zones may have different seasonal intensity.
- Day/night changes sky color, sun/moon direction, ambient light and NPC schedules.
- Weather transitions are gradual and seeded, not abrupt random toggles.

Climate fields:
- Air temperature, ground temperature, humidity, wind direction/speed, cloud cover, precipitation and visibility.
- Altitude and local geography influence temperature and precipitation.
- Weather is region-based so distant regions can have different conditions at the same world time.

## 4. Weather and surface response

Weather types to support:
- Clear, partly cloudy, overcast, mist and fog.
- Drizzle, steady rain, heavy rain and thunderstorms.
- Light snow, snowfall, blizzard, sleet and hail.
- Heatwave, dry wind and dust/sand storm in suitable regions.

World-surface effects:
- Wetness increases during rain and fades after rain ends.
- Puddles form in low areas and on suitable surfaces; their size/depth is based on drainage and surface properties.
- Soil becomes muddy in high-moisture areas; foot traffic can leave temporary tracks.
- Snow accumulates on terrain and suitable roofs/props, then melts according to temperature, sun exposure and precipitation.
- Water bodies can freeze when local conditions remain below a configured threshold; ice thickness and safe traversal require separate gameplay validation.
- Wind affects foliage, grass, particles, banners and surface snow.
- Thunder and lightning are visual/audio events; they should not create arbitrary damage to player characters.

## 5. Seasonal ecology and simulation

- Vegetation has seasonal states: growth, flowering, mature, dormant and leaf-fall.
- Crops use season, soil moisture, temperature and farm type to determine growth.
- Animals use habitat, food, weather shelter and seasonal migration rules.
- NPC schedules can respond to daylight, storms, temperature and local work.
- Snow, drought, flood and harsh weather can affect travel, trade timing and production, but must be balanced and clearly communicated.
- Simulation uses distance-based update tiers: full detail near active players, simplified regional simulation at medium distance, statistical updates far away.

## 6. Shared-world RPG/RTS contract

- There is one world state and one persistent player-character entity.
- Empire/Knight control switching changes input and camera ownership only.
- First-/third-person perspective is independent from Empire/Knight control mode.
- Terrain, weather, time, economy, units, buildings and NPC state continue according to the simulation policy while the player changes control mode.
- Character interactions, buildings, resources and navigation query the same world geometry and state.
- No separate RPG map or duplicated strategy map.

## 7. Online-ready architecture

Online is a target architecture, not a claim of current multiplayer support.

Recommended authority boundaries:
- Server-authoritative world clock, weather seed/state, world generation seed, persistence, economy, ownership and shared events.
- Clients render the same replicated world state and send validated player inputs/commands.
- Replicate compact state changes, not every visual particle or foliage animation.
- Use deterministic world generation so clients can construct static terrain locally from a shared seed and version.
- Dynamic objects, ownership, inventories, settlements and relevant weather state are synchronized by the server.
- Region/chunk streaming must support players in different parts of the world.
- Add reconnect handling, version compatibility, save migration and anti-cheat validation before public multiplayer.
- Start with local single-player development, then a private two-client test, then expand player counts only after profiling.

## 8. Realism and rendering priorities

The target visual result depends on a combined pipeline:
- Procedural geometry for macro terrain and local landforms.
- PBR materials and layered terrain textures for soil, rock, grass, sand, snow and wet surfaces.
- Normal/roughness maps and decals for surface detail.
- Sky, volumetric-style fog where supported, directional lighting and time-of-day color grading.
- Instanced foliage, wind animation, LOD and occlusion for performance.
- Rain/snow particles and localized wetness/snow accumulation effects.
- Reflection and puddle effects scaled to the target device's rendering budget.

A procedural generator can create variety and believable composition, but code alone does not automatically provide photorealistic assets. Final quality also depends on source textures, models, shaders, lighting, art direction and profiling.

## 9. Performance and mobile constraints

- Stream terrain and foliage by chunks around active players.
- Use multiple LOD levels for terrain, trees, rocks and buildings.
- Reduce distant simulation to regional summaries.
- Limit dynamic shadow casters and particle counts on mobile.
- Use scalable presets for low, medium and high visual quality.
- Avoid generating full-resolution collision for every distant visual object.
- Profile real Android hardware before setting final world size, view distance or player-count targets.

## 10. Implementation sequence and acceptance gates

Build and test one vertical slice at a time:
1. Terrain data model and deterministic biome classification.
2. A small playable region with multiple connected landforms and correct slopes.
3. Day/night clock and sun/sky transition.
4. Weather state machine and regional weather.
5. Rain wetness and puddle response.
6. Snow accumulation/melting and seasonal ground changes.
7. River/lake/wetland hydrology and freezing.
8. Vegetation seasonal states and NPC schedule hooks.
9. Save/load of world clock, weather seed/state and world seed.
10. Server-authoritative clock/weather prototype with two test clients.
11. Expand biome catalogue, streaming and content only after each gate passes.

Each step requires automated tests, a headless scene launch, and a documented manual visual check. Do not mark a feature complete based on a successful parser/CI run alone. Do not merge, publish or deploy without explicit approval.
