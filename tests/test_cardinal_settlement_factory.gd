extends SceneTree
const Factory = preload("res://scripts/cardinal/cardinal_settlement_factory.gd")
var failures := 0

func _check(value: bool, label: String) -> void:
    print(("PASS: " if value else "FAIL: ") + label)
    if not value:
        failures += 1
        push_error(label)

func _initialize() -> void:
    var factory = Factory.new()
    var blueprint := {"valid": true, "kind": "city", "position": Vector2(40.0, 40.0), "building_slots": 20, "theme_seed": 77}
    var missing_world: Dictionary = factory.create_settlement(null, blueprint, {"approved": true}, {"approved": true})
    _check(not bool(missing_world["approved"]), "settlement factory rejects missing world")
    var no_approval: Dictionary = factory.create_settlement(Node3D.new(), blueprint, {"approved": false}, {"approved": true})
    _check(not bool(no_approval["approved"]), "settlement factory requires both safety approvals")
    var invalid_type := blueprint.duplicate(true)
    invalid_type["kind"] = "kingdom"
    var no_type: Dictionary = factory.create_settlement(Node3D.new(), invalid_type, {"approved": true}, {"approved": true})
    _check(not bool(no_type["approved"]), "settlement factory rejects unsupported settlement types")
    print("CARDINAL SETTLEMENT FACTORY TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
