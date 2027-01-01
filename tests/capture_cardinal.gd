extends SceneTree
# Pictures of a CARDINAL settlement and of a great enemy.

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
    cardinal.plan("darkness")
    while not cardinal.arc.is_empty() and cardinal.arc["stage"] != "battle":
        cardinal.tick()
    if cardinal.body.has_boss():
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
    print("CARDINAL_BASE64: " + Marshalls.raw_to_base64(sheet.save_jpg_to_buffer(0.8)))
    var directory := DirAccess.open(SAVE_CODEC.SAVE_DIR)
    if directory != null:
        for file in directory.get_files():
            directory.remove(file)
    quit(0)
