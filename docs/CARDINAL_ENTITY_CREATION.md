# CARDINAL Entity Creation

CARDINAL may request new NPC entities as world content, but it must not control their minds. CardinalEntityDesigner creates specifications only from roles already supported by NEXORA's NpcBrain. CardinalEntityFactory is a narrow adapter to the existing NpcFactory and requires both action-gate and safety-core approval, a valid in-bounds location and the world's open-spot/height helpers. It then registers the new unit in the world's unit list. The NPC's existing configure_npc path creates its own independent brain.

The actual factory call requires integration testing in a live Godot world scene with real assets, collisions and save/load. The current test suite validates the specification and rejection paths; it does not claim a successful live NPC spawn.
