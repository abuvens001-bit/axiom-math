extends SceneTree

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var packed := load("res://main.tscn") as PackedScene
    if packed == null:
        push_error("Main gameplay scene could not be loaded.")
        quit(1)
        return
    var world := packed.instantiate()
    get_root().add_child(world)
    await process_frame
    var display = world.get_node_or_null("ImportedWorldModels")
    if display == null:
        push_error("ImportedWorldModels node is missing from the main scene.")
        quit(1)
        return
    var failures := 0
    if display.imported_models.size() != 3:
        push_error("Expected 3 imported GLB models in the gameplay world, got %d" % display.imported_models.size())
        failures += 1
    for model in display.imported_models:
        if not is_instance_valid(model) or model.find_children("*", "MeshInstance3D", true, false).is_empty():
            push_error("An imported gameplay model is missing or has no renderable mesh.")
            failures += 1
    print("GAME WORLD MODEL TEST: imported=%d failures=%d" % [display.imported_models.size(), failures])
    quit(1 if failures > 0 else 0)
