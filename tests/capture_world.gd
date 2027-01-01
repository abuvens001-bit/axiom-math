extends SceneTree

func _initialize() -> void:
    call_deferred("_capture")

func _capture() -> void:
    var window := get_root()
    window.size = Vector2i(1600, 900)
    var world: Node3D = load("res://main.tscn").instantiate()
    window.add_child(world)
    for i in range(180):
        await process_frame
    # Capture a high, near-overhead overview so the complete generated map
    # and every settlement visible in the current world fit in one frame.
    var world_camera: Camera3D = world.get("camera")
    if world_camera == null:
        push_error("Main world camera was not created")
        quit(1)
        return
    world_camera.position = Vector3(0.0, 260.0, 8.0)
    world_camera.rotation_degrees = Vector3(-85.0, 0.0, 0.0)
    world_camera.fov = 55.0
    world_camera.current = true
    for i in range(30):
        await process_frame
    var image := window.get_texture().get_image()
    if image == null or image.is_empty():
        push_error("Godot viewport returned an empty image")
        quit(1)
        return
    var error := image.save_png("res://nexora-world-overview.png")
    if error != OK:
        push_error("Failed to save screenshot: %s" % error)
        quit(1)
        return
    print("WORLD_OVERVIEW_SCREENSHOT_CAPTURED: res://nexora-world-overview.png")
    quit(0)
