extends SceneTree
# Captures the actual running Godot world: a founded settlement and a CARDINAL boss.

const SAVE_CODEC = preload("res://scripts/npc_save_codec.gd")

func _initialize() -> void:
    call_deferred("_run")

func _shot() -> Image:
    for i in range(6):
        await process_frame
    var image := root.get_texture().get_image()
    image.resize(960, 540)
    return image

func _run() -> void:
    var world = load("res://main.tscn").instantiate()
    root.add_child(world)
    await process_frame
    await physics_frame
    var cardinal = world.cardinal
    cardinal.plan("neighbours")
    if cardinal.arc.is_empty():
        push_error("CARDINAL could not create the settlement for screenshot")
        quit(1)
        return
    var town: Node3D = cardinal.body.sites[cardinal.arc["site"]]
    world.camera.position = town.position + Vector3(0, 22, 24)
    world.camera.rotation_degrees = Vector3(-42, 0, 0)
    var first: Image = await _shot()

    cardinal.arc = {}
    for i in range(8):
        world.military.add_fighter(["infantry", "infantry", "archer", "cavalry"][i % 4], 0, Vector3(-5 + i * 1.5, 0, 36))
    world.food = 400
    if not cardinal.plan("darkness"):
        push_error("CARDINAL could not create the boss scene for screenshot")
        quit(1)
        return
    var safety := 0
    while not cardinal.arc.is_empty() and cardinal.arc["stage"] != "battle" and safety < 100:
        cardinal.tick()
        safety += 1
    if not cardinal.body.has_boss():
        push_error("CARDINAL boss did not spawn for screenshot")
        quit(1)
        return
    cardinal.body.boss.global_position = Vector3(0, world._height_at(0, 45), 45)
    for i in range(200):
        await physics_frame
    world.camera.position = Vector3(0, 19, 64)
    world.camera.rotation_degrees = Vector3(-40, 0, 0)
    world.command_ui.toggle("cardinal")
    var second: Image = await _shot()

    var sheet := Image.create(960, 1080, false, first.get_format())
    sheet.blit_rect(first, Rect2i(0, 0, 960, 540), Vector2i.ZERO)
    sheet.blit_rect(second, Rect2i(0, 0, 960, 540), Vector2i(0, 540))
    var save_error := sheet.save_jpg("res://cardinal_world.jpg", 0.88)
    if save_error != OK:
        push_error("Could not save CARDINAL screenshot: %s" % save_error)
        quit(1)
        return
    print("CARDINAL_SCREENSHOT: res://cardinal_world.jpg")
    var directory := DirAccess.open(SAVE_CODEC.SAVE_DIR)
    if directory != null:
        for file in directory.get_files():
            directory.remove(file)
    quit(0)
