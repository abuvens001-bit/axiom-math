# NEXORA NPC Master Blueprint

Status: architecture and implementation plan; this document does not claim that every system below is implemented.
Baseline: Godot 4.3, Android-first, current feature branch architecture.
Related: [NPC Architecture](NPC_ARCHITECTURE.md).

## 1. Product goal

Build one reusable NPC framework. A new NPC archetype should be assembled from shared capabilities plus data-driven profiles and optional components, not copied scripts or a separate brain. Shared foundations must remain consistent across villagers, workers, merchants, guards, knights, commanders, and future archetypes.

## 2. Non-negotiable engineering rules

- Keep the current playable game and existing NPC behavior working.
- Preserve Godot 4.3 compatibility and Android/mobile constraints.
- Prefer composition and data resources over deep inheritance.
- Keep simulation decisions separate from rendering, animation, and physics execution.
- Make important behavior deterministic in tests through seeded randomness and controllable time.
- Never claim a feature is implemented because it appears in this plan.
- Add focused tests for each capability before integrating it into the full game.
- Do not weaken, skip, or delete tests to obtain green CI.
- Do not introduce paid services or network-dependent runtime requirements.
- Keep social-memory expansion deferred until the current CI baseline is green and its scope is explicitly scheduled.
- Do not merge PRs, modify main, or deploy without explicit user approval.

## 3. Layered architecture

### A. NPC identity and configuration
Each NPC has a stable ID, archetype ID, profile version, faction/settlement affiliation, and references to data resources. Configuration must be serializable and validated before spawn.

### B. Body and embodiment
Owns the CharacterBody3D, collision shape, movement limits, grounding, gravity, locomotion state, and interaction anchors. The body executes movement commands; it does not choose long-term goals.

### C. Navigation and locomotion
Consumes destination/intent requests and returns path status, progress, and failure reasons. Handles path following, obstacle avoidance, stuck detection, safe stopping, and movement feedback. Navigation must not directly mutate personality, needs, or relationships.

### D. Perception
Produces bounded observations: nearby actors, interactable objects, threats, resources, locations, and relevant events. Perception is range- and budget-limited and should support deterministic test fixtures.

### E. Brain and decision selection
Converts current state and observations into ranked candidate goals/actions. Uses explicit utility/scoring inputs, priorities, cooldowns, preconditions, and interruption rules. The brain issues intents, not raw physics operations.

### F. Needs, personality, and condition
Shared state model for hunger, energy, social need, curiosity, stress, morale, health/condition, and personality traits. Profiles may tune rates and preferences but cannot redefine the shared state contract.

### G. Schedule and autonomy
Schedules define mandatory time windows and preferred activities. Outside mandatory windows, the NPC remains autonomous and may select goals according to needs, role, context, and opportunities. Emergencies and safety overrides can interrupt routine behavior. Avoid hard-coded waypoint loops as the only behavior.

### H. Skills, profession, and role
Skills represent learned capability; profession describes economic/social work; role describes current responsibilities (for example, squad leader). Keep these concepts distinct so one NPC can change job or temporarily receive a role without changing its identity or body.

### I. Interaction and social layer
Common interaction protocol for greeting, conversation, trade, help, work coordination, conflict, and group membership. Interactions must have preconditions, costs/effects, cooldowns, and auditable outcomes. Do not implement the deferred full social-memory expansion as part of this documentation task.

### J. Memory and learning
Use versioned interfaces. Short-term context, durable episodic/social memory, and skill/decision learning are separate concerns. Persist only defined data. Learning must have bounded updates, reproducible tests, and safeguards against reward farming. Full social memory remains a later milestone.

### K. Animation and presentation
Maps locomotion/action states to animation parameters and visual feedback. It reads authoritative body/action state; it must not become a second source of gameplay truth. Missing optional animations must fall back safely.

### L. Persistence and lifecycle
NPC save data is versioned and independent of transient scene nodes. Support spawn, despawn, save, load, migration, and missing-resource fallback. Test that saving and loading preserves identity, needs, schedule state, skills, and supported memories.

## 4. Reusable NPC composition

A standard NPC instance should be assembled from:
1. A shared NPC scene/root and stable identity.
2. A validated archetype/profile resource.
3. Required shared modules (body, navigation, perception, brain, needs, schedule).
4. Optional capability modules (trade, crafting, combat, leadership, healing, animal handling, etc.).
5. Presentation resources (model, skeleton mapping, animation set, audio cues).

Prefer capability interfaces and small components. Avoid a unique monolithic script for each archetype. Optional modules must declare dependencies and fail gracefully if unavailable.

## 5. Profile data contract

An archetype profile should define, at minimum:
- stable archetype key and schema version;
- display metadata and visual resource references;
- baseline attributes and personality ranges;
- need decay/recovery modifiers;
- schedule template and allowed activity tags;
- profession, skills, equipment/capability tags;
- decision weights and risk tolerance;
- interaction permissions and faction defaults;
- optional module list;
- validation constraints and safe defaults.

Profiles are data, not executable scripts. Validate unknown keys, invalid ranges, missing resources, and incompatible versions. Never silently accept invalid critical configuration.

## 6. Initial archetype catalogue

| Archetype | Shared foundation | Optional capabilities |
|---|---|---|
| Villager | needs, schedule, autonomy, navigation | household, basic work |
| Farmer | villager foundation | planting, harvesting, livestock |
| Builder | villager foundation | construction jobs, hauling |
| Merchant | villager foundation | inventory, pricing, trade |
| Blacksmith | villager foundation | crafting, repair, production |
| Guard | needs, navigation, perception, autonomy | patrol, alert, defensive response |
| Knight | guard foundation | advanced equipment, combat tactics |
| Commander | shared foundation | squad orders, formation, coordination |
| Healer | villager foundation | diagnosis abstraction, treatment jobs |
| Scout | guard foundation | exploration, reporting, tracking |

This catalogue is a design target, not a claim that all listed roles exist in the current build.

## 7. Decision and behavior contract

A decision cycle should follow a predictable pipeline:

1. Gather bounded observations and current state.
2. Apply safety, emergency, and mandatory-schedule constraints.
3. Generate candidate actions from available capabilities.
4. Reject candidates with unmet preconditions.
5. Score candidates using need urgency, role relevance, opportunity, risk, personality, and current commitments.
6. Select an action with deterministic tie-breaking in tests.
7. Execute through the relevant capability/controller.
8. Collect outcome feedback and update state through explicit systems.
9. Record diagnostics sufficient to explain why an action was selected or rejected.

Actions need clear lifecycle states: proposed, accepted, running, completed, interrupted, failed. Every failure should have a reason code.

## 8. Test strategy and acceptance gates

### Unit tests
- profile schema and validation;
- need updates and bounds;
- schedule windows and overrides;
- candidate scoring and preconditions;
- navigation intent/state transitions;
- capability dependency resolution;
- save schema and migration.

### Integration tests
- NPC spawn from each profile;
- body follows navigation intent and reports actual movement;
- perception feeds decisions without unbounded scans;
- schedule obligations coexist with autonomous free time;
- interruptions and emergencies work;
- interactions apply exactly-once effects and cooldowns;
- save/load round trips preserve supported state.

### Scale and soak tests
Test staged populations (10, 50, 100, 500, 1,000) with explicit frame-time, memory, decision-budget, and navigation-budget measurements. Report actual measured results and hardware/runtime settings. A million training episodes is not equivalent to a million simultaneously simulated NPCs.

### Android acceptance
- touch controls remain usable;
- low-end/mobile renderer compatibility is preserved;
- asset memory and texture sizes are bounded;
- NPC update budgets degrade gracefully under load;
- no desktop-only dependency is required for runtime gameplay.

### CI gate
A capability is accepted only when its focused tests and the full relevant Godot/Rust/Android CI checks pass. Keep failure logs and test reports as artifacts.

## 9. Performance model

Use budgeted updates rather than running every subsystem at full frequency for every NPC:
- high-frequency: body physics and immediate safety;
- medium-frequency: navigation and nearby perception;
- lower-frequency: goal reconsideration, schedules, distant settlement simulation;
- event-driven: interactions, inventory changes, important world events.

Use distance/visibility/activity tiers and deterministic scheduling where possible. Do not reduce correctness of safety or collision behavior to save CPU. Instrument update cost before optimizing.

## 10. Implementation roadmap

### Phase 0 — Baseline protection
- Keep existing CI green.
- Record current NPC capabilities and known limitations.
- Ensure all tests are reproducible and reports are retained.

### Phase 1 — Framework contracts
- Define identity, profile resource schema, capability interface, action lifecycle, and versioned save contract.
- Add schema/validation tests before migrating current NPCs.

### Phase 2 — Shared foundation extraction
- Move duplicated logic into shared modules in small steps.
- Keep current NPCs behavior-compatible during each migration.
- Add adapter tests for old scenes/resources if required.

### Phase 3 — First data-driven archetypes
- Convert existing villager/guard/knight/commander variations to profiles.
- Add one new low-risk archetype at a time (farmer, builder, merchant).
- Test each profile independently.

### Phase 4 — Capability expansion
- Add crafting, trade, patrol, leadership, and group coordination as optional modules.
- Validate module dependencies and save compatibility.

### Phase 5 — Memory and advanced learning
- Schedule durable social/episodic memory only after baseline and framework acceptance.
- Add bounded learning with anti-farming tests and migration support.

### Phase 6 — Scale and Android optimization
- Measure population tiers on target Android hardware.
- Introduce update budgets and simulation tiers based on profiling.
- Retest gameplay behavior after each optimization.

## 11. Definition of done for a new NPC archetype

A new archetype is ready when:
- it is defined by a validated profile and reusable capabilities;
- no unnecessary duplicate core brain/body/navigation code is introduced;
- it can spawn, act, interact, save, and load in the game;
- its focused tests pass;
- relevant full CI passes;
- Android compatibility is preserved;
- observed limitations and performance measurements are documented.

## 12. Current status

This document is a blueprint only. It does not add runtime systems, alter current gameplay, or mark roadmap items complete. Implement after the active CI runs are green, in isolated, reviewable changes on a feature branch.
