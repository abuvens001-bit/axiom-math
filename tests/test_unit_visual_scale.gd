extends SceneTree

const UNIT_SCRIPT = preload("res://scripts/unit.gd")

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var unit := UNIT_SCRIPT.new()
    get_root().add_child(unit)
    await process_frame

    var model := unit.get("character_body") as Node3D
    if model == null:
        push_error("Gameplay unit did not attach the rigged humanoid visual.")
        unit.free()
        quit(1)
        return

    if not model.scale.is_equal_approx(Vector3.ONE):
        push_error("Skinned humanoid root scale was modified; imported armature scale must be preserved. Actual scale: %s" % model.scale)
        unit.free()
        quit(1)
        return

    var skinned_meshes := 0
    for node in model.find_children("*", "MeshInstance3D", true, false):
        if (node as MeshInstance3D).skin != null:
            skinned_meshes += 1
    if skinned_meshes == 0:
        push_error("Rigged humanoid visual has no skinned mesh.")
        unit.free()
        quit(1)
        return

    print("UNIT VISUAL SCALE TEST: PASS | root_scale=", model.scale, " | skinned_meshes=", skinned_meshes)
    unit.free()
    quit(0)
