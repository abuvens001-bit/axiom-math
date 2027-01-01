extends SceneTree
const Runtime = preload("res://scripts/cardinal/cardinal_runtime.gd")

class MockMilitary extends RefCounted:
    func soldiers(_team: int = 0) -> Array:
        return []

class MockRealm extends RefCounted:
    var ticks := 0
    var states: Array = []

class MockResearch extends RefCounted:
    var done: Array = []

class MockWorld extends Node:
    var buildings: Array = []
    var units: Array = []
    var gold := 20
    var wood := 30
    var food := 1
    var stone := 10
    var newcomers := 0
    var village_time_minutes := 360.0
    var military = MockMilitary.new()
    var realm = MockRealm.new()
    var research = MockResearch.new()

var failures := 0

func _check(value: bool, label: String) -> void:
    print(("PASS: " if value else "FAIL: ") + label)
    if not value:
        failures += 1
        push_error(label)

func _initialize() -> void:
    var world = MockWorld.new()
    var runtime = Runtime.new()
    runtime.bind_world(world)
    var first: Dictionary = runtime.step()
    _check(first["status"] == "proposal_ready", "runtime observes the world and creates a proposal")
    _check(first["proposal"]["kind"] == "world_event", "weak world receives a non-catastrophic event")
    _check(first["execution"] == "disabled_until_world_adapter_validation", "runtime cannot execute unintegrated world mutations")
    var waiting: Dictionary = runtime.step()
    _check(waiting["status"] == "waiting", "runtime does not stack conflicting proposals")
    var proposal_id := str(first["proposal"]["id"])
    _check(not runtime.resolve_proposal("wrong_id", {}), "runtime rejects a mismatched outcome identifier")
    _check(runtime.resolve_proposal(proposal_id, {"player_success": 0.8, "world_disruption": 0.0, "engagement": 0.7}), "runtime records a resolved proposal")
    _check(runtime.pending.is_empty(), "resolved proposal leaves pending queue")
    var saved: Dictionary = runtime.export_state()
    var restored = Runtime.new()
    restored.import_state(saved)
    _check(restored.director.memory.has_seen_event(proposal_id), "runtime persists event memory and learning")
    restored.import_state({"version": 1, "pending": "corrupted", "history": 4, "director": null, "goals": []})
    _check(restored.pending.is_empty(), "runtime safely rejects corrupted save fields")
    world.free()
    print("CARDINAL RUNTIME TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
