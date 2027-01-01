extends SceneTree
const TerrainPlanner = preload("res://scripts/cardinal/cardinal_terrain_planner.gd")
const Layout = preload("res://scripts/world_layout.gd")
var failures := 0

func _check(value: bool, label: String) -> void:
    print(("PASS: " if value else "FAIL: ") + label)
    if not value:
        failures += 1
        push_error(label)

func _initialize() -> void:
    Layout.generate(777)
    var planner = TerrainPlanner.new()
    var valid: Dictionary = planner.propose_change("restore_forest", Vector2(100.0, 100.0), 8.0, 123)
    _check(bool(valid.get("valid", false)), "terrain planner can propose a bounded restoration outside protected corridors")
    if bool(valid.get("valid", false)):
        _check(bool(planner.validate_change(valid)["approved"]), "terrain blueprint passes preservation checks")
        _check(bool(valid["reversible"]) and bool(valid["preserve_roads"]) and bool(valid["preserve_rivers"]), "terrain blueprint preserves rollback, roads and rivers")
    _check(not bool(planner.propose_change("erase_world", Vector2.ZERO, 10.0, 1)["valid"]), "unapproved terrain operation is rejected")
    _check(not bool(planner.propose_change("raise_ridge", Vector2.ZERO, 100.0, 1)["valid"]), "oversized terrain footprint is rejected")
    _check(not bool(planner.propose_change("raise_ridge", Vector2(125.0, 125.0), 10.0, 1)["valid"]), "world-boundary crossing is rejected")
    print("CARDINAL TERRAIN PLANNER TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
