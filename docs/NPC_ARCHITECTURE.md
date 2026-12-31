# Reusable NPC Foundation

## Purpose
Build and validate one reusable NPC framework before adding more NPC types. New NPCs must be assembled from shared systems plus data-driven role/personality profiles, not copied scripts or duplicated scenes.

## Core architecture
Keep these responsibilities separate and composable:

1. **Identity and profile** — stable NPC ID, name, species/visual variant, role, faction, personality traits, skills, starting resources and permitted actions. Store role/personality values as data resources/configuration rather than branching throughout shared code.
2. **Embodied actor** — one shared character scene/controller for transform, animation hooks, collision, health/state and interaction points. Visual meshes and animations are replaceable assets; gameplay logic must not depend on a particular model.
3. **Locomotion** — shared navigation, path following, obstacle avoidance, gravity/floor handling and movement feedback. All role types use the same movement contract.
4. **Perception** — shared sensing interface for nearby actors, objects, events and environment; perception results are inputs to decisions, not hard-coded role behavior.
5. **Brain and decision-making** — shared goal selection/action interface. Role profiles provide goals, priorities and capabilities; the decision system evaluates options consistently.
6. **Needs and state** — reusable needs such as hunger, energy, social connection, curiosity and stress, with configurable weights/rates per profile.
7. **Schedule and autonomy** — shared time/schedule service. Mandatory schedule windows (sleep, meals, work or duty) constrain behavior; outside those windows NPCs retain free choice, subject to urgent needs, safety and squad/emergency overrides.
8. **Memory and relationships** — reusable event/experience memory and relationship interface. Keep short-term context, durable memories and relationship values separable so memory implementations can evolve without rewriting NPC roles.
9. **Interaction and activity outcomes** — common interaction/action contracts; activities update relevant needs, morale, skills/XP, trust, inventory/resources and world state through shared outcome handlers.
10. **Social conversation** — one shared conversation service chooses short exchanges from the participants' current POI, work context, village events, personality, stress and relationship. Dialogue is varied but context-bounded; exchanges contain two to four alternating turns, classify the opening speech act (question, proposal, self-disclosure or observation), choose a listener response strategy from the listener's curiosity, sociability, discipline and pair relationship, and allow personality-gated humor for calm, highly sociable residents. Emotional tone and continuation chance depend on sociability, curiosity and relationship; trusted pairs use reciprocal, familiar language, guarded pairs keep respectful distance, and hostile pairs can acknowledge unresolved conflict without forcing every exchange into an argument. Pair-specific event recollection is limited to the most recent eight shared conversations so old emergencies do not dominate dialogue forever. Recent lines are read from both participants' persistent memories and pair-level history to reduce immediate repetition; an NPC can explicitly refer back to a real previously shared topic. Personality, life goals, hunger, fatigue, stress, curiosity and relationship affect word choice and the chance of continuing. The shared physical area is resolved from the midpoint between the two NPCs and nearby named POIs, so conversations are not tied blindly to one participant's schedule assignment. Active village events outrank routine small talk and receive event-specific replies; event context is persisted in both participants' pair-specific memories so a later conversation can naturally revisit a past emergency, while a new live event takes priority over that recollection. Tense relationships and high stress can sour an exchange and create disagreement memories. Participants turn toward each other and pause their horizontal movement while waiting for their queued turns; pause duration accounts for earlier conversations in the global queue and is released immediately after the final turn. Residents already travelling to a scheduled destination are not selected for optional small talk. The global dialogue queue serializes turns so a long frame cannot reorder speakers, and conversation pauses do not override urgent duties. Speech is displayed briefly above each participant, while all turns, topic and tone are recorded in persistent memory and relationship changes remain small. The current offline engine uses authored contextual language building blocks and weighted procedural composition; it is not an LLM and does not claim unrestricted natural-language generation.
11. **Learning and diagnostics** — shared feedback interface, deterministic test hooks, metrics and save/load support. The gameplay policy is integrated into the real family, commander and knight decision path, with rule-based safety fallbacks retained until learned values show a meaningful advantage. Successful goal completion and squad-order execution feed rewards back into the selected role action; mandatory schedules clear superseded optional learning goals. Optional deterministic epsilon-greedy exploration keeps tests reproducible while sampling alternatives, and validation measures post-training action accuracy and reward improvement rather than merely counting random feedback episodes. Learning must not bypass safety, navigation or gameplay invariants.

## Adding a new NPC type
Create a new profile/configuration and supply only the differences:
- role and allowed capabilities;
- goal/action priorities and schedule;
- personality and need weights;
- skills, equipment and starting state;
- visual model, animation set and optional interaction extensions.

Examples of future profiles: peasant, farmer, craftsman, merchant, guard, knight, commander and child/resident. These are profile examples, not separate copies of the NPC brain or movement code.

## Required contracts
- Every NPC can be spawned, saved, loaded, inspected and removed through the same lifecycle.
- Shared systems communicate through explicit typed interfaces/signals; avoid hidden dependencies on scene-tree names or a specific mesh.
- Role-specific behavior is expressed through profile data or small plug-in components. Do not add role-specific conditionals to the universal movement/body code.
- Missing optional visuals or empty meshes must fail safely without breaking the actor.
- Navigation and interaction must remain valid on the Android target and Godot 4.3 Mobile GL Compatibility renderer.
- Preserve existing schedule rules: required routine points occur in their configured windows; free-time autonomy remains available between them; urgent safety/emergency overrides take priority.

## Validation gate before expanding the roster
First validate one baseline resident end-to-end: spawn, perceive, choose a goal, move physically, avoid obstacles, perform an activity, update needs/state, exchange contextual dialogue with a nearby resident, save/load and resume. Then run regression tests for all shared contracts and the village simulation. Only after this gate passes should additional profiles be added one at a time, each with profile-specific tests plus the full shared regression suite.

## Current project constraints
- Work on the current NPC integration feature branch / PR #9; do not merge or deploy without explicit authorization.
- Keep Android/mobile performance in scope.
- Do not weaken tests to obtain a green CI.
- Do not merge PR #8, change `main`, or deploy without explicit user authorization.
- Social dialogue is implemented as a local, data-driven system; it does not require an online language model and must remain usable offline.

## Maintenance rule
When a reusable NPC capability is improved, update the shared system and its tests once. Do not fork the implementation for each role. Record new shared contracts and regression cases here as the foundation evolves.
