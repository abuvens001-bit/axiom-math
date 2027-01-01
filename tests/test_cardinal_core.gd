extends SceneTree
# Deterministic safety, planning, memory and persistence tests for CARDINAL foundation.
const Director = preload("res://scripts/cardinal/cardinal_director.gd")
const Policy = preload("res://scripts/cardinal/cardinal_policy.gd")
const Gate = preload("res://scripts/cardinal/cardinal_action_gate.gd")
var failures := 0

func _check(condition: bool, message: String) -> void:
    print(("PASS: " if condition else "FAIL: ") + message)
    if not condition:
        failures += 1
        push_error(message)

func _initialize() -> void:
    var weak_world := {"world_tick": 120, "active_players": 1, "population": 8,
        "military_power": 1.0, "defence_power": 0.0, "food_days": 1.0,
        "stability": 0.15, "recent_losses_ratio": 0.7, "active_major_threats": 0}
    var weak_policy: Dictionary = Policy.assess(weak_world)
    _check(int(weak_policy["target_level"]) == 1, "weak world is restricted to local threat level")
    _check(not bool(weak_policy["allow_major_threat"]), "weak world cannot receive a major threat")
    var boss := {"type": "spawn_boss", "event_id": "test_boss", "count": 1}
    _check(not bool(Gate.validate(boss, weak_world, weak_policy)["approved"]), "action gate rejects an unfair boss")
    var forbidden := {"type": "start_event", "controls_npc_mind": true}
    _check(not bool(Gate.validate(forbidden, weak_world, weak_policy)["approved"]), "CARDINAL cannot control NPC minds")
    var state_edit := {"type": "start_event", "changes_state_governance": true}
    _check(not bool(Gate.validate(state_edit, weak_world, weak_policy)["approved"]), "CARDINAL cannot govern states")
    var excessive := {"type": "spawn_npc", "count": 999}
    _check(not bool(Gate.validate(excessive, weak_world, weak_policy)["approved"]), "spawn limits are enforced")
    var director = Director.new()
    var plan: Dictionary = director.create_plan(weak_world)
    _check(plan["status"] == "proposed" and plan["action"]["event_kind"] == "recovery_opportunity", "director proposes recovery in a struggling world")
    _check(bool(plan["validation"]["approved"]), "proposed recovery event passes validation")
    var repeated: Dictionary = director.create_plan(weak_world)
    _check(repeated["status"] == "standby", "the same event is not proposed twice")
    director.record_outcome("test_boss", {"player_success": 0.2, "world_disruption": 0.1, "engagement": 0.9})
    _check(absf(director.memory.difficulty_bias) <= 0.15, "learning adjustment remains bounded")
    var saved: Dictionary = director.export_state()
    var restored = Director.new()
    restored.import_state(saved)
    _check(restored.memory.has_seen_event("recovery_0"), "event memory survives save and load")
    _check(is_equal_approx(restored.memory.difficulty_bias, director.memory.difficulty_bias), "learning state survives save and load")
    print("CARDINAL CORE TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
