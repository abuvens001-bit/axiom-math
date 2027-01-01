extends SceneTree

# Regression test: model bounds must apply the child transform, not its inverse.
const SCRIPTS := {
    "unit": [preload("res://scripts/unit.gd"), "_get_model_bounds"],
    "world_asset_display": [preload("res://scripts/world_asset_display.gd"), "_combined_bounds"],
}

func _initialize() -> void:
    var root_node := Node3D.new()
    var child := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = Vector3(1.0, 2.0, 3.0)
    child.mesh = box
    child.transform = Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3(2.0, 3.0, 0.5)), Vector3(4.0, 5.0, 6.0))
    root_node.add_child(child)

    var expected: AABB = child.transform * box.get_aabb()
    var inverse: AABB = box.get_aabb() * child.transform
    var failures := 0
    if expected.is_equal_approx(inverse):
        push_error("Test setup cannot tell the two formulas apart.")
        failures += 1
    for label in SCRIPTS:
        var subject = SCRIPTS[label][0].new()
        var actual: AABB = subject.call(SCRIPTS[label][1], root_node)
        print("BOUNDS %s expected=%s actual=%s old_formula=%s" % [label, expected, actual, inverse])
        if not actual.is_equal_approx(expected):
            push_error("Wrong model bounds in " + label)
            failures += 1
        subject.free()
    root_node.free()
    print("MODEL BOUNDS TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
