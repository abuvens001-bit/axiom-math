extends SceneTree
# Generated worlds must differ from each other, stay logical and survive a reload.

const LAYOUT = preload("res://scripts/world_layout.gd")
const SAVE_CODEC = preload("res://scripts/npc_save_codec.gd")

var failures := 0

func _check(ok: bool, what: String) -> void:
    if not ok:
        failures += 1
        push_error("FAIL: " + what)

func _initialize() -> void:
    call_deferred("_run")

func _signature() -> String:
    return str(LAYOUT.BIOME, LAYOUT.PLOTS, LAYOUT.RIVER, LAYOUT.FIELDS, LAYOUT.STONE_SITES)

func _run() -> void:
    var seen := {}
    var biomes := {}
    for world_seed in range(1, 41):
        LAYOUT.generate(world_seed)
        var tag := "seed %d: " % world_seed
        var first := _signature()
        LAYOUT.generate(world_seed)
        _check(first == _signature(), tag + "the same seed gives the same world")
        seen[first] = true
        biomes[LAYOUT.BIOME] = true
        _check(LAYOUT.PLOTS.size() == 12, tag + "twelve plots")
        for i in range(LAYOUT.PLOTS.size()):
            var plot: Vector2 = LAYOUT.PLOTS[i]
            _check(LAYOUT.river_distance(plot) > 6.0, tag + "plot %d is dry" % i)
            _check(i == 4 or LAYOUT.road_distance(plot) > 3.0, tag + "plot %d is not on a street" % i)
            _check(i == 4 or LAYOUT.road_distance(LAYOUT.front_of(i, 4.4)) < 1.0, tag + "plot %d has a way to the streets" % i)
            for j in range(i):
                _check(plot.distance_to(LAYOUT.PLOTS[j]) > 6.5, tag + "plots %d and %d do not overlap" % [j, i])
        _check(LAYOUT.FIELDS.size() >= 2, tag + "there is farm land")
        for field in LAYOUT.FIELDS:
            _check(LAYOUT.river_distance(field.get_center()) > 6.0, tag + "fields are dry")
        _check(not LAYOUT.STONE_SITES.is_empty(), tag + "there is stone to quarry")
        for site in LAYOUT.STONE_SITES:
            _check(not LAYOUT.in_forest(site), tag + "stone lies away from the forest")
    _check(seen.size() == 40, "forty seeds give forty different worlds")
    _check(biomes.size() == LAYOUT.BIOMES.size(), "every biome occurs")
    print("WORLD GENERATION PLAN: failures=%d" % failures)

    # Build two generated worlds for real and look at them.
    var path := ProjectSettings.globalize_path(SAVE_CODEC._path_for("nexora_village_world"))
    var sheet := Image.create(1280, 720, false, Image.FORMAT_RGB8)
    var wanted := {}
    for world_seed in range(1, 200):
        LAYOUT.generate(world_seed)
        if not wanted.has(LAYOUT.BIOME):
            wanted[LAYOUT.BIOME] = world_seed
    var cell := 0
    for biome in LAYOUT.BIOMES:
        DirAccess.remove_absolute(path)
        SAVE_CODEC.save("nexora_village_world", "village_world", {"world_seed": wanted[biome]})
        var world = load("res://main.tscn").instantiate()
        root.add_child(world)
        for i in range(8):
            await process_frame
        _check(LAYOUT.SEED == wanted[biome] and LAYOUT.BIOME == biome, biome + " world loads from its saved seed")
        _check(world.buildings.size() == 12 and world.units.size() == 5, biome + " world has its buildings and residents")
        for npc in world.units:
            _check(npc.global_position.y > world._height_at(npc.global_position.x, npc.global_position.z) - 0.6, biome + " resident is above ground")
        world._save_world_state(true)
        _check(int(SAVE_CODEC.load("nexora_village_world", "village_world").get("world_seed", -1)) == wanted[biome], biome + " world keeps its seed")
        for layer in world.find_children("*", "CanvasLayer", true, false):
            layer.visible = false
        world.camera.look_at_from_position(Vector3(0, 62, 68), Vector3(0, 0, 6))
        world._update_house_detail()
        for i in range(4):
            await RenderingServer.frame_post_draw
        var image: Image = root.get_texture().get_image()
        image.convert(Image.FORMAT_RGB8)
        image.resize(640, 360)
        sheet.blit_rect(image, Rect2i(0, 0, 640, 360), Vector2i((cell % 2) * 640, (cell / 2) * 360))
        cell += 1
        world.queue_free()
        await process_frame
    DirAccess.remove_absolute(path)
    print("SEEDS_BASE64:", Marshalls.raw_to_base64(sheet.save_jpg_to_buffer(0.75)))
    print("WORLD GENERATION TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
