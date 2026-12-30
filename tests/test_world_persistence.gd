extends SceneTree

const GAME_SCENE = preload("res://main.tscn")
const BUILDING_SCRIPT = preload("res://scripts/building.gd")
const SAVE_CODEC = preload("res://scripts/npc_save_codec.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func _check(condition: bool, message: String) -> void:
    checks += 1
    if condition:
        print("PASS: " + message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func _run() -> void:
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_CODEC._path_for("nexora_village_world")))
    var first_game = GAME_SCENE.instantiate()
    root.add_child(first_game)
    await process_frame
    await physics_frame

    first_game.set("gold", 777)
    first_game.set("wood", 321)
    first_game.set("food", 456)
    first_game.set("stone", 654)
    first_game.set("village_time_minutes", 915.0)
    first_game.set("village_event", "weather_bad")
    first_game.set("village_event_index", 2)
    first_game.set("village_event_clock", 4.5)
    first_game.set("build_count", 9)
    var camera: Camera3D = first_game.get("camera")
    camera.position = Vector3(17.0, 31.0, 22.0)
    camera.rotation = Vector3(-0.8, 0.25, 0.0)

    var player_building = BUILDING_SCRIPT.new()
    player_building.building_name = "Persistent Test Keep"
    player_building.terrain_type = "Highlands"
    player_building.rarity = "Epic"
    player_building.rarity_color = Color(0.6, 0.3, 0.9)
    player_building.special_trait = "Persistent"
    player_building.roof_variant = 4
    player_building.variant_seed = 987654
    player_building.position = Vector3(21.0, 1.2, -13.0)
    player_building.rotation.y = 0.65
    player_building.scale = Vector3(1.2, 1.4, 1.2)
    player_building.set_meta("player_built", true)
    first_game.add_child(player_building)
    var first_buildings: Array = first_game.get("buildings")
    first_buildings.append(player_building)

    first_game.call("_save_world_state", true)
    _check(FileAccess.file_exists(SAVE_CODEC._path_for("nexora_village_world")), "world save is written")

    first_game.queue_free()
    await process_frame

    var restored_game = GAME_SCENE.instantiate()
    root.add_child(restored_game)
    await process_frame
    await physics_frame

    _check(int(restored_game.get("gold")) == 777 and int(restored_game.get("wood")) == 321, "gold and wood resources restore")
    _check(int(restored_game.get("food")) == 456 and int(restored_game.get("stone")) == 654, "food and stone resources restore")
    _check(is_equal_approx(float(restored_game.get("village_time_minutes")), 915.0), "village day clock restores")
    _check(str(restored_game.get("village_event")) == "weather_bad" and int(restored_game.get("village_event_index")) == 2, "village event state restores")
    _check(is_equal_approx(float(restored_game.get("village_event_clock")), 4.5), "village event timer restores")
    _check(int(restored_game.get("build_count")) == 9, "construction counter restores")
    var restored_camera: Camera3D = restored_game.get("camera")
    _check(restored_camera.position.is_equal_approx(Vector3(17.0, 31.0, 22.0)), "camera position restores")
    _check(restored_camera.rotation.is_equal_approx(Vector3(-0.8, 0.25, 0.0)), "camera rotation restores")

    var restored_buildings: Array = restored_game.get("buildings")
    var found_player_building := false
    for building in restored_buildings:
        if str(building.get("building_name")) == "Persistent Test Keep":
            found_player_building = true
            _check(building.position.is_equal_approx(Vector3(21.0, 1.2, -13.0)), "player-built structure position restores")
            _check(is_equal_approx(building.rotation.y, 0.65), "player-built structure rotation restores")
            _check(building.scale.is_equal_approx(Vector3(1.2, 1.4, 1.2)), "player-built structure scale restores")
            _check(str(building.get("special_trait")) == "Persistent" and int(building.get("variant_seed")) == 987654, "player-built structure identity and appearance seed restore")
    _check(found_player_building and restored_buildings.size() == 13, "player-built structures restore alongside the twelve starter buildings")

    restored_game.queue_free()
    await process_frame
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_CODEC._path_for("nexora_village_world")))
    print("NEXORA WORLD PERSISTENCE TEST: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
