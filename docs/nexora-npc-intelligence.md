# NEXORA NPC Intelligence v0.1

The first brain is an offline Godot 4 component, not a trained neural network. It selects intents; the game remains responsible for navigation, animation, inventory, economy, combat and world state.

## Import
- Script: scripts/npc_intelligence/nexora_npc_brain.gd
- Profile: data/npc_profiles/farmer_ivan.json
- Test: tests/test_npc_brain.gd

Attach or instantiate NexoraNPCBrain in an NPC controller. Read the JSON profile, call load_profile(profile), then call decide(world_state). Execute the returned action in the controller. Save with to_json() and restore with load_json().

Example:

```gdscript
var brain := NexoraNPCBrain.new()
add_child(brain)
var profile = JSON.parse_string(FileAccess.get_file_as_string("res://data/npc_profiles/farmer_ivan.json"))
assert(brain.load_profile(profile))
var intent = brain.decide({
    "danger": 0.0,
    "food_available": true,
    "work_available": true,
    "home_available": true,
    "social_opportunity": false,
    "elapsed_hours": 1.0
})
print(intent.action)
```

World input: danger (0..1), food_available, work_available, home_available, social_opportunity, elapsed_hours. Returned actions: idle, work, eat, rest, socialize, seek_shelter.

Profiles and saves use the versioned JSON schema nexora.npc.v1. NPC identity and memories are separate from visual assets, so replacing a 3D model does not reset the character. The brain is independent of a specific model or rig.

## Current limits
This is a deterministic baseline. It has basic needs, traits, skills, goals, relationship storage and capped event memories. Memories and relationships are persisted but do not yet deeply influence decisions. No ONNX model is included; a learned policy will be considered only after scenario tests show where learning is useful.
