extends SceneTree

func _initialize() -> void:
    call_deferred("_capture")

func _capture() -> void:
    var window := get_root()
    window.size = Vector2i(1280, 720)
    var world: Node3D = load("res://main.tscn").instantiate()
    window.add_child(world)
    for i in range(180):
        await process_frame
    var image := window.get_texture().get_image()
    if image == null or image.is_empty():
        push_error("Godot viewport returned an empty image")
        quit(1)
        return
    var error := image.save_png("res://nexora-world.png")
    if error != OK:
        push_error("Failed to save screenshot: %s" % error)
        quit(1)
        return
    print("WORLD_SCREENSHOT_CAPTURED: res://nexora-world.png")
    quit(0)
