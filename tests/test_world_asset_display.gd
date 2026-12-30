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
    var unwanted_display := world.get_node_or_null("ImportedWorldModels")
    if unwanted_display != null:
        push_error("Unwanted imported showcase models are still attached to the gameplay world.")
        quit(1)
        return
    var camera := world.get_node_or_null("Camera3D") as Camera3D
    if camera == null:
        push_error("Gameplay camera is missing.")
        quit(1)
        return
    if camera.rotation_degrees.x <= 0.0:
        push_error("Gameplay camera must point down toward the terrain, not upward into the sky.")
        quit(1)
        return
    var failures := 0
    var stack: Array[Node] = [world]
    while not stack.is_empty():
        var current: Node = stack.pop_back()
        if current is MeshInstance3D and (current as MeshInstance3D).mesh == null:
            push_error("Gameplay world contains a MeshInstance3D with no mesh: %s" % current.get_path())
            failures += 1
        for child in current.get_children():
            stack.append(child)
    print("GAME WORLD CLEANUP TEST: unwanted showcase scenes absent; mesh failures=%d" % failures)
    quit(1 if failures > 0 else 0)
