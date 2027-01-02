extends SceneTree

const Memory = preload("res://scripts/cardinal/cardinal_memory.gd")

func _initialize() -> void:
    var memory = Memory.new()
    var first := memory.remember_fact("Игрок спас северную деревню.", "player_action", 5, "player", "северная деревня")
    assert(not first.is_empty(), "A new fact must receive an ID")
    var same := memory.remember_fact("Игрок спас северную деревню.", "player_action", 3, "player", "северная деревня")
    assert(first == same, "Duplicate facts must reinforce the existing memory")
    assert(memory.facts.size() == 1, "Duplicate facts must not create duplicate entries")
    assert(int(memory.facts[0]["importance"]) == 5, "Reinforcement must preserve the highest importance")
    assert(int(memory.facts[0]["seen_count"]) == 2, "Reinforcement count must increase")
    assert(memory.recall("северную").size() == 1, "Text search must find a stored fact")
    assert(memory.recall("", "player_action").size() == 1, "Category search must work")

    memory.observe_world({"food_days": 1.0, "soldiers": 4, "boss_alive": false, "under_attack": false, "tier": "frail"}, 12)
    memory.observe_world({"food_days": 10.0, "soldiers": 4, "boss_alive": true, "under_attack": true, "tier": "ready"}, 24)
    assert(memory.recall("", "world_observation").size() >= 6, "Important world-state changes must be remembered")

    var snapshot: Dictionary = memory.export_state()
    var restored = Memory.new()
    restored.import_state(snapshot)
    assert(restored.recall("северную").size() == 1, "Facts must survive export/import")
    assert(restored.recall("", "world_observation").size() >= 6, "World observations must survive export/import")
    assert(restored.forget_fact(first), "A memory can be explicitly forgotten")
    assert(restored.recall("северную").is_empty(), "Forgotten facts must not be recalled")

    for i in range(Memory.MAX_FACTS + 20):
        memory.remember_fact("Факт номер %d" % i, "test", 1, "test")
    assert(memory.facts.size() <= Memory.MAX_FACTS, "Memory must remain bounded")
    print("CARDINAL LONG-TERM MEMORY: PASS")
    quit(0)
