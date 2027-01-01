extends SceneTree
const Architect = preload("res://scripts/cardinal/cardinal_world_architect.gd")
const Layout = preload("res://scripts/world_layout.gd")
var failures := 0

func _check(value: bool, label: String) -> void:
    print(("PASS: " if value else "FAIL: ") + label)
    if not value:
        failures += 1
        push_error(label)

func _initialize() -> void:
    Layout.generate(42)
    var architect = Architect.new()
    var snapshot := {"building_positions": [Vector3.ZERO]}
    var first: Dictionary = architect.propose_location(snapshot, 1234, "ruin")
    var second: Dictionary = architect.propose_location(snapshot, 1234, "ruin")
    _check(bool(first.get("valid", false)), "architect finds a valid location on generated terrain")
    _check(first == second, "same seed produces a reproducible location blueprint")
    if bool(first.get("valid", false)):
        _check(bool(architect.validate_location(first, snapshot)["approved"]), "generated location passes layout revalidation")
        var position: Vector2 = first["position"]
        _check(absf(position.x) <= 128.0 and absf(position.y) <= 128.0, "generated location stays inside world bounds")
    _check(not bool(architect.propose_location(snapshot, 9, "capital_city")["valid"]), "unsupported location kinds are rejected")
    var outside := {"valid": true, "kind": "ruin", "position": Vector2(400.0, 400.0)}
    _check(not bool(architect.validate_location(outside, snapshot)["approved"]), "out-of-world location is rejected")
    print("CARDINAL WORLD ARCHITECT TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
