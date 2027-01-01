# CARDINAL — Autonomous World Administrator (Model C)

## Product definition
CARDINAL is the high-level autonomous administrator of the NEXORA simulation. It observes the world, develops plans, proposes validated world-level actions, and learns from outcomes. It is not a state governor and does not replace the independent minds of NPCs.

## Scope
CARDINAL may plan world events and story arcs; boss and creature concepts; bounded spawns and encounter parameters; new locations, dungeons, ruins, settlements and environmental changes; discoveries; and controlled changes to world presentation.

CARDINAL must not directly write NPC thoughts, memories, decisions or dialogue; take over state leadership, diplomacy, laws, budgets or military command; delete or irreversibly rewrite the world; create encounters objectively beyond player/world capacity; or execute unvalidated model-generated code.

## Model C architecture
1. CARDINAL CORE — coordinates observation, planning, validation and learning.
2. WORLD OBSERVER — read-only snapshots from game systems.
3. WORLD ADMIN — narrow allow-listed adapter for approved operations.
4. EVENT INTELLIGENCE — events, story arcs and discoveries.
5. THREAT DIRECTOR — player readiness and escalation limits.
6. BOSS / ENTITY DESIGNER — structured specifications; game-side factory creates entities.
7. WORLD ARCHITECT — constrained location and terrain requests.
8. BALANCE CONTROL — active threat, spawn, footprint and escalation limits.
9. WORLD MEMORY — bounded event history and outcomes.
10. LEARNING LOOP — small policy updates from outcomes; no source-code rewriting.
11. SAFETY CORE — validates every proposal and supports rollback.

## Runtime cycle
Observe, assess, generate candidates, score, validate, execute through adapter, observe outcome, learn.

The current director returns proposals only. Integration must add a game-owned adapter that applies approved actions through existing NEXORA systems. The adapter must validate again at execution time because the world can change after planning.

## Difficulty and fairness
Readiness combines active player count and population, military and defensive strength, supplies and stability, recent losses, and active major threats. Major threats are blocked when supplies, stability or loss conditions show vulnerability. Only one major threat may be active. Learned difficulty adjustments are small and bounded. Every major threat must have a discoverable weakness, preparation path and counterplay route.

## Learning and training
The initial implementation uses bounded online outcome adaptation, not a neural network and not model training. It records player success, engagement and world disruption, then adjusts a small difficulty bias within fixed bounds. This is inspectable and reproducible. A future language model may propose story content, but outputs must be structured, schema-checked and pass the same safety gate. No model may modify the safety policy.

## Persistence
Persist a versioned state containing sequence, bounded event history, bounded outcome records and learned policy bias. Reject unknown versions and clamp loaded values.

## Validation plan
Test weak-world threat blocking; duplicate event prevention; NPC/state-control rejection; spawn, terrain and footprint bounds; learning bounds; save/load; stale proposal rejection by the runtime adapter; real boss/event/location/terrain creation; and long-running simulation stability.

## Implemented modules in this branch

- `cardinal_director.gd`: observe, plan, validate and learn proposal loop.
- `cardinal_world_observer.gd`: read-only NEXORA economy, buildings, military, research and rival-state snapshot.
- `cardinal_event_intelligence.gd` and `cardinal_event_registry.gd`: contextual event specifications and staged lifecycle.
- `cardinal_threat_director.gd` and `cardinal_boss_designer.gd`: fair darkness arcs and bounded boss specifications.
- `cardinal_world_architect.gd`: deterministic, layout-aware location blueprints.
- `cardinal_entity_designer.gd` and `cardinal_entity_factory.gd`: NPC creation requests and a guarded adapter to the existing independent-brain NPC factory, including a removal rollback path.
- `cardinal_settlement_factory.gd`: guarded city/village/outpost construction through the existing building placement and persistence systems.
- `cardinal_world_admin.gd`: typed dispatcher that rechecks fresh approvals and exposes rollback for supported entity/settlement actions.
- `cardinal_terrain_planner.gd`: reversible, bounded terrain-change blueprints that preserve roads and rivers.
- `cardinal_goal_planner.gd`: long-term world-level goals.
- `cardinal_safety_core.gd`: preflight and rollback journal.
- `cardinal_diagnostics.gd`: explanation of policy and proposals.
- `cardinal_runtime.gd`: persistent proposal runtime.

Major threats are disabled unless telemetry is explicitly marked complete. The current live NEXORA observer reports partial telemetry, so it intentionally cannot escalate to a major boss arc yet.

## Current implementation boundary
The current branch implements the deterministic planning stack, proposal runtime, event lifecycle, boss and threat specifications, location and terrain blueprints, guarded NPC and settlement adapters, and safety/rollback helpers. The NPC and settlement adapters have not yet been validated by launching the full live game scene. Live event effects, real boss scenes/combat, live terrain mutation, full city navigation/interiors, external LLM integration and neural-network training remain incomplete. Major threats are blocked by the current observer because loss and event telemetry is still marked partial.
