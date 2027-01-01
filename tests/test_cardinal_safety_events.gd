extends SceneTree
const Registry = preload("res://scripts/cardinal/cardinal_event_registry.gd")
const Safety = preload("res://scripts/cardinal/cardinal_safety_core.gd")
var failures := 0

func _check(value: bool, label: String) -> void:
    print(("PASS: " if value else "FAIL: ") + label)
    if not value:
        failures += 1
        push_error(label)

func _initialize() -> void:
    var registry = Registry.new()
    var major := {"id": "dark_arc_1", "title": "The Advancing Darkness", "major_threat": true,
        "stages": [{"name": "Warning", "duration_ticks": 2}, {"name": "Pressure", "duration_ticks": 3}],
        "counterplay": "Discover weakness and prepare"}
    _check(bool(registry.register_event(major)["approved"]), "event registry accepts a valid staged event")
    _check(not bool(registry.register_event(major)["approved"]), "event registry rejects duplicate event IDs")
    var second_major := major.duplicate(true)
    second_major["id"] = "dark_arc_2"
    _check(not bool(registry.register_event(second_major)["approved"]), "only one major threat can be active")
    var changes: Array = registry.advance(2)
    _check(not changes.is_empty() and int(registry.active["dark_arc_1"]["stage_index"]) == 1, "event lifecycle advances stages")
    _check(registry.resolve("dark_arc_1", true, {"players_won": true}), "event can be resolved")
    _check(not bool(registry.register_event(major)["approved"]), "resolved event IDs remain in history")
    var restored = Registry.new()
    restored.import_state(registry.export_state())
    _check(restored.history.size() == 1, "event registry history survives persistence")

    var safety = Safety.new()
    var action := {"type": "create_location", "impact": "regional", "radius": 80.0}
    var partial_world := {"valid": true, "telemetry_quality": "partial"}
    _check(not bool(safety.preflight(action, partial_world, {"approved": true})["approved"]), "regional edits require complete telemetry")
    action["impact"] = "local"
    _check(bool(safety.preflight(action, partial_world, {"approved": true})["approved"]), "bounded local edit passes preflight")
    action["irreversible"] = true
    _check(not bool(safety.preflight(action, partial_world, {"approved": true})["approved"]), "irreversible changes are rejected")
    var transaction: Dictionary = safety.open_transaction("edit-1", {"terrain_seed": 77, "objects": 4}, "local")
    _check(bool(transaction["approved"]), "transaction stores a recovery snapshot")
    _check(safety.mark_applied("edit-1"), "prepared transaction can be marked applied")
    var rollback: Dictionary = safety.rollback("edit-1")
    _check(bool(rollback["approved"]) and int(rollback["restore_state"]["terrain_seed"]) == 77, "rollback returns the exact recovery snapshot")
    print("CARDINAL SAFETY/EVENT TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
