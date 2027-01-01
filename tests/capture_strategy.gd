extends SceneTree
# Pictures of the defences with a battle, and of the world map panel.

const SAVE_CODEC = preload("res://scripts/npc_save_codec.gd")

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var world = load("res://main.tscn").instantiate()
    root.add_child(world)
    await process_frame
    await physics_frame
    var kinds := [["wall", -10, 42], ["wall", -6, 42], ["gate", 0, 42], ["wall", 6, 42], ["wall", 10, 42], ["watchtower", -15, 40], ["church", 15, 38]]
    for entry in kinds:
        var building = world.BUILDING_SCRIPT.new()
        building.building_name = world.ECONOMY.KINDS[entry[0]]["building"]
        building.set_meta("player_built", true)
        building.set_meta("kind", entry[0])
        building.position = Vector3(entry[1], world._height_at(entry[1], entry[2]), entry[2])
        world._add_player_building(building)
    var army = world.military
    for i in range(6):
        army.add_fighter(["infantry", "infantry", "archer", "cavalry"][i % 4], 0, Vector3(-6 + i * 2.2, 0, 46))
    for i in range(5):
        var raider = army.add_fighter("infantry", 1, Vector3(-4 + i * 2.0, 0, 53))
        raider.order = "raid"
        raider.post = Vector3(0, 0, 10)
    army.formation = "line"
    army.order_squad("guard", Vector3(0, 0, 49))
    for i in range(150):
        await physics_frame
    world.camera.position = Vector3(0, 20, 68)
    world.camera.rotation_degrees = Vector3(-40, 0, 0)
    for i in range(4):
        await process_frame
    var shot := root.get_texture().get_image()
    shot.resize(960, 540)
    world.command_ui.toggle("world")
    for i in range(4):
        await process_frame
    var map := root.get_texture().get_image()
    map.resize(960, 540)
    var sheet := Image.create(960, 1080, false, shot.get_format())
    sheet.blit_rect(shot, Rect2i(0, 0, 960, 540), Vector2i.ZERO)
    sheet.blit_rect(map, Rect2i(0, 0, 960, 540), Vector2i(0, 540))
    print("BATTLE_BASE64: " + Marshalls.raw_to_base64(sheet.save_jpg_to_buffer(0.8)))
    quit(0)
