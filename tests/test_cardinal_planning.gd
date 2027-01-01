extends SceneTree
const Goals = preload("res://scripts/cardinal/cardinal_goal_planner.gd")
const Diagnostics = preload("res://scripts/cardinal/cardinal_diagnostics.gd")
var failures := 0

func _check(value: bool, label: String) -> void:
    print(("PASS: " if value else "FAIL: ") + label)
    if not value:
        failures += 1
        push_error(label)

func _initialize() -> void:
    var planner = Goals.new()
    var weak := {"food_days": 1.0, "stability": 0.2}
    var policy := {"allow_major_threat": false}
    var goals: Array = planner.update(weak, policy)
    _check(goals.size() == 1 and goals[0]["domain"] == "recovery", "planner prioritises recovery in a vulnerable world")
    _check(not bool(planner.add_goal("state_governance", "Take over a kingdom", 99, "Forbidden")["approved"]), "planner rejects state-governance goals")
    _check(not bool(planner.add_goal("npc_control", "Control NPC minds", 99, "Forbidden")["approved"]), "planner rejects NPC-control goals")
    _check(str(planner.highest_priority()["domain"]) == "recovery", "planner selects the highest-priority active goal")
    var goal_id := str(planner.highest_priority()["id"])
    _check(planner.resolve_goal(goal_id, true, "Recovery complete"), "planner resolves a goal")
    var restored = Goals.new()
    restored.import_state(planner.export_state())
    _check(restored.goals.size() == 1 and restored.next_id == planner.next_id, "goal state survives persistence")
    var diagnostic: Dictionary = Diagnostics.explain({"status": "standby", "observation": {"world_tick": 5, "population": 12, "active_players": 1,
        "policy": {"capacity_level": 1, "target_level": 1, "readiness": 0.1, "resilience": 0.2, "reason": "World is recovering."}}})
    _check(str(diagnostic["summary"]).contains("World is recovering."), "diagnostics explain the policy decision")
    print("CARDINAL PLANNING TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
