# NEXORA NPC Intelligence — Family Simulation v0.3

## Family narrative
See `data/npc_families/ivan_family_history.json` for the family's timeline, shared memories, home, values, tensions and reconciliation patterns. This is local character fiction only; it does not establish world geography, religion, currency, law or political history.

## Dialogue
See `data/npc_families/ivan_dialogues.json`. Dialogue lines are authored and selected by speaker role, listener role, trigger, context tags and relationship thresholds. Every selected line carries an emotion, tags and a small relationship effect. This is a deterministic dialogue bank, not unrestricted generated conversation.

## Family runtime
`scripts/npc_intelligence/nexora_family_system.gd` loads the five profiles, validates household membership, reads relationships, selects contextual dialogue, applies relationship changes and stores conversation/family-event memories. The game controller must still call this system when a conversation or event occurs and route returned text to UI/voice/animation.

## Current relationship model
Bond and trust are directional: Ivan's trust in Stepan can differ from Stepan's trust in Ivan. Dialogue effects change the speaker's view of the listener; they do not magically alter both sides. This permits disagreement, repair and gradual relationship development.

## Family story
- Ivan is diligent and protective, but can hide worries to avoid burdening others.
- Anna is practical, caring and good at organising supplies; she expects clear communication and boundaries.
- Stepan is experienced and patient, but can struggle to stop giving advice after Ivan becomes head of the household.
- Elena is curious and wants to be treated as increasingly capable; she sometimes gets frustrated with her younger brother.
- Mikhail is energetic, affectionate and easily distracted; he learns best through short, safe, playful tasks.

## Character body production
See `art/characters/ivan_household_character_specs.json`. It specifies five unique high-quality stylized-realistic game characters, shared skeleton standards, topology, PBR maps, LODs and import acceptance tests. It is a production specification, not a generated mesh. Actual mesh generation requires an available 3D-generation service or a Blender-capable build environment. The connected fal account currently reports that credits are needed before a generation can run.

## Verification status
JSON/schema and source-level checks can be performed here. Godot 4.3 runtime tests are not yet executed in this environment. Do not label family simulation runtime-ready until the family test suite passes inside Godot.
