# NEXORA: living world architecture and roadmap

Date: 2027-01-01

The vision is buildable as a new foundation under the current game, grown in stages that each have to pass a test. The 100 km world is the more predictable part. A CARDINAL that invents new code and 3D models is the uncertain part, because it needs an AI model that runs outside the player’s phone.

- **World:** generate it from a seed as the player moves, and save only what changed.
- **CARDINAL:** split it in two. A small *director* runs inside the game. A *workshop* outside the game creates new models, mechanics and tools, tests them and ships them.
- **First proof:** walk across a 4 × 4 km streamed world on a real Android phone before building anything else on it.
- **Not yet known:** real phone performance, and who pays for the AI model. The project is limited to free tools today.

## What stays and what changes

Most game rules can survive, but everything that assumes one 256 × 256 m village has to be rebuilt. The current code is about 7,800 lines of GDScript on Godot 4.3, and `game.gd` alone is about 2,000.

| System today | Verdict | What changes |
| --- | --- | --- |
| CARDINAL gate, journal, undo, fairness | Keep and extend | Becomes the safety layer for every change |
| NPC brain, needs, memory, conversation | Keep the ideas | Brain settings become data; distant NPCs run in simplified form |
| Buildings, economy, army, research | Keep the rules | One instance per settlement instead of one global village |
| NPC save codec (safe write, versioned) | Keep the method | Grows into region files plus a change journal |
| Terrain and vegetation | Redesign | Built per chunk, loaded and unloaded around the player |
| World layout (`HALF_SIZE = 128`) | Redesign | Continent, region and settlement generators |
| Realm map (5 × 5 regions, 3 states) | Redesign | States that own real places, armies and trade routes |
| `game.gd` | Split | Separate streaming, simulation, presentation and interface |
| Screenshot and CI tests | Keep and extend | Add streaming, save and simulation tests |

Missing entirely:

- World streaming, floating origin and distant scenery.
- A simulation that runs without 3D objects being on screen.
- Long-distance pathfinding and transport.
- Content formats, validators and version migration.
- A player character with a defined walking speed, and a plan for horses, carts and boats.
- The workshop that generates and tests new content.

## World scale and performance

A 100 × 100 km world matches a 10-hour walk from the centre at 1.4 m/s, a real human pace. That is about 150,000 times the area of today’s map. At the current NPC speed of 4 m/s, the same 10 hours would need a world about 290 km across.

**Never store the whole world.** Heights alone, at one sample per metre and 2 bytes each, would take about 20 GB. Instead:

1. A seed and a pinned generator version define continents, climate, rivers and settlement sites.
2. The world divides into regions of 8 km and chunks of 256 m, about 153,000 chunks in total.
3. Detailed chunks load only around the player, in the background. Farther land is a low-detail mesh, then a flat horizon.
4. Player and CARDINAL changes are saved as differences from the generated world.

Rivers, roads and coastlines are planned at continent level first, then refined per chunk, so neighbouring chunks always agree.

**Precision.** Standard Godot coordinates lose accuracy far from the origin. Godot’s [large world coordinates](https://docs.godotengine.org/en/4.6/tutorials/physics/large_world_coordinates.html) need a custom engine build and may perform poorly on low-end phones. Use origin shifting instead: store each position as a chunk number plus a local offset, and re-centre the scene as the player travels.

**Density.** 1,000 settlements would sit about 3 km apart, roughly 38 minutes of walking. Ruins, camps, wildlife and travellers are needed every few hundred metres, or the world will feel empty.

**Starting budgets, to be checked on a real phone:**

| Item | Target |
| --- | --- |
| Frame rate, mid-range Android | 30 FPS |
| Detailed area around the player | 5 × 5 chunks (1.28 km square) |
| Fully animated NPCs nearby | 40 |
| Draw calls per frame | under 500 |

## A persistent world that lives on its own

The simulation has to work on data alone, with 3D characters created only where the player can see them.

| Tier | Where | How it runs |
| --- | --- | --- |
| Full | Near the player | Body, physics, full brain, conversation |
| Light | Same region | Schedules and needs, updated every few seconds |
| Summary | Everywhere else | Each settlement is numbers: people, food, goods, army, mood |

Named people keep their own record in every tier, so a friend met far away still remembers the player. Crowds are turned into individuals when the player arrives, using the settlement’s numbers.

- **Economy and diplomacy:** settlements produce and consume, caravans move goods along a road graph, states decide trade and war once per game day.
- **Time away:** when the game opens, it catches up in coarse steps, capped at a set number of game days. This needs no server. A world that changes for several players while nobody is connected does need one.
- **Saving:** the seed, a journal of every change, periodic snapshots per region, and migrations when the format changes. A failed write must leave the last good save intact.

## CARDINAL: new content, new abilities, safeguards

CARDINAL can be highly autonomous if it changes the game through checked data and tested releases, never by rewriting the running game.

```
Director (inside the game) --capability request--> Workshop (PC, server or CI)
        ^                                                   |
        |                                              new candidate
        +--approved pack-- Release gate (validators, tests, version, rollback) <--+
```

Data packs can reach a running game. New code arrives in an app update.

**Why the split.** Apple’s [guideline 2.5.2](https://developer.apple.com/app-store/review/guidelines/) bars apps from downloading or running code that changes their features. Large AI models are also too heavy to run alongside a 3D game on a typical phone.

**How new content is made**

| Content | Made from | Checks before release |
| --- | --- | --- |
| Buildings, furniture, vehicles | Rules that assemble parts | Size, collision, doors reachable, triangle budget |
| Creatures and characters | Skeleton, body parts, materials, procedural animation | Stands, walks, fits navigation, frame cost |
| NPC brains | Needs, traits, goals, memory and relationship settings | Long simulation with no stuck or dead loops |
| Quests and events | Goals, conditions and effects from a fixed vocabulary | Can be finished, rewards within limits |
| New mechanics or systems | Code written in the workshop | Full test suite, save compatibility, human review |

AI 3D generators can supply some static shapes. Rigged, animated, phone-ready creatures from them are unproven for this project.

**How it grows its own tools**

1. The director records a goal it cannot meet with existing content.
2. The workshop writes a specification with pass and fail tests.
3. It builds the tool in an isolated copy of the project.
4. Automated tests and a simulation run it.
5. A passing tool is versioned and added to CARDINAL’s tool list.

The tool list is open-ended. The safeguards are fixed: CARDINAL cannot edit its own validators, limits or tests, and cannot delete saves. Data packs that pass every check can ship automatically. Code needs the owner’s approval.

## Roadmap

Start by separating the simulation from the graphics, then prove streaming on a phone before adding world content.

| Phase | Gate |
| --- | --- |
| 0. Measure and separate (start here) | Simulation runs without 3D; phone baseline recorded |
| 1. Streaming world, 4 x 4 km | Walk across it on a phone at 30 FPS, no seams |
| 2. Persistence and many settlements | 20 settlements survive save, quit and reload unchanged |
| 3. Living simulation | 100 game days run with no collapse or runaway growth |
| 4. CARDINAL director over the whole world | Every action is limited, logged and can be undone |
| 5. Content packs and generators | A new building, creature and NPC type added as data only |
| 6. Workshop with an AI model | One missing tool built, tested and adopted end to end |
| 7. Full 100 km world | Far-travel, long-run and low-end phone tests pass |

If phase 1 misses its gate, reduce detail, view distance or world size before going further.

**First tasks (phase 0)**

- [ ] Record FPS, memory and load time on a real Android phone
- [ ] Move village rules out of `game.gd` into a simulation that runs without a scene
- [ ] Decide player walking speed and travel options
- [ ] Define chunk coordinates and the save format

**Main risks**

| Risk | Response |
| --- | --- |
| Phones cannot hold the frame rate | Gate at phase 1; lower budgets early |
| A huge world that feels repetitive | Handmade regions and landmarks mixed with generation |
| AI output breaks the game or saves | Validators, tests, versions, rollback, code review |
| AI model costs money | Begin with manual AI-assisted work in the repository; budget later |
| iPhone release | Needs Apple’s developer programme and a Mac build; neither is free |
| Scope outgrows the team | Finish and ship one gate at a time |

**Decisions for the owner**

1. Which AI model will power the workshop, and what monthly budget is acceptable?
2. Single-player first, or shared multiplayer? This plan assumes single-player first.
3. Is walking the main travel method, or are mounts and fast travel wanted?
