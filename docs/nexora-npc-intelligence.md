# NEXORA NPC Intelligence v0.2
The first brain is an offline Godot 4 component, not a trained neural network. It selects intents; the game executes returned actions.

## Import
- Brain: scripts/npc_intelligence/nexora_npc_brain.gd
- Farmer profile: data/npc_profiles/farmer_ivan.json
- Household roster: data/npc_families/ivan_household.json
- Test: tests/test_npc_brain.gd

Instantiate one NexoraNPCBrain per NPC and load that NPC's JSON profile. The family roster groups five individual profiles under one household ID. Every member has an independent identity, biography, personality, needs, goals and reciprocal relationship map. Family links and ages are loaded and persisted by the brain.

## Ivan's household
Exactly five members: Ivan (36, farmer), Anna (33, wife and mother), Elena (12, daughter), Mikhail (8, son), and Stepan (68, Ivan's father and the children's grandfather). All share one family ID and home ID. Each profile contains links to the other four members with relationship type, bond, trust and co-residence. The children's goals focus on learning, play and safe age-appropriate help. Stepan is an experienced farmer and potential teacher.

## Decision interface
Call load_profile(profile), then decide(world_state). Execute the returned action in the controller. Save with to_json() and restore with load_json(). Current actions: idle, work, eat, rest, socialize and seek_shelter.

## Shared knowledge and worldview
Every brain starts with baseline facts about survival, time, weather, communication, trade, community rules and danger. Each NPC has individual discoveries, beliefs and worldview. Facts learned by one NPC are not automatically copied to others. World-specific canon must be supplied later by authored game data.

## Current limitations
This is a deterministic baseline, not a trained neural network. Family relationships are stored but do not yet influence decisions. Family routines, childcare, shared inventory, arguments, affection, dialogue, teaching, emergencies and dynamic relationship changes remain future systems. Godot runtime tests must pass before this feature is considered fully verified.
