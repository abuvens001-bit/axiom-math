extends SceneTree

const GAME_SCENE = preload("res://main.tscn")
const EXPECTED_BUILDINGS := 12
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
    var game := GAME_SCENE.instantiate()
    root.add_child(game)
    await process_frame
    await physics_frame

    var buildings: Array = game.get("buildings")
    var units: Array = game.get("units")
    _check(buildings.size() == EXPECTED_BUILDINGS, "main gameplay scene starts with twelve real village buildings")
    _check(units.size() == 5, "all five starter NPCs still spawn alongside the village")
    _check(int(game.get("wood")) == 180, "starter village does not consume player construction resources")
    _check(int(game.get("gold")) == 250 and int(game.get("food")) == 120 and int(game.get("stone")) == 100, "all other starting resources remain unchanged")

    var valid_buildings := true
    var positions: Array[Vector3] = []
    for building in buildings:
        if not is_instance_valid(building) or not building.is_in_group("buildings"):
            valid_buildings = false
            continue
        if building.get_node_or_null("CollisionShape3D") == null:
            valid_buildings = false
        positions.append(building.global_position)
    _check(valid_buildings and positions.size() == EXPECTED_BUILDINGS, "every starter building is a live grouped physics object with collision")

    var spacing_ok := true
    for i in range(positions.size()):
        for j in range(i + 1, positions.size()):
            var a := Vector2(positions[i].x, positions[i].z)
            var b := Vector2(positions[j].x, positions[j].z)
            if a.distance_to(b) < 5.5:
                spacing_ok = false
    _check(spacing_ok, "starter buildings have safe non-overlapping placement spacing")

    var terrain_matched := true
    for building in buildings:
        if str(building.get("terrain_type")) != str(game.call("_terrain_at", building.global_position)):
            terrain_matched = false
    _check(terrain_matched, "each building uses the biome catalog matching its terrain")

    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
    var report := FileAccess.open("res://build/npc_starter_village_report.json", FileAccess.WRITE)
    if report != null:
        report.store_string(JSON.stringify({
            "test": "nexora_starter_village",
            "checks": checks,
            "failures": failures,
            "building_count": buildings.size(),
            "npc_count": units.size(),
            "resources_preserved": int(game.get("wood")) == 180,
            "renderer": "headless_gameplay_scene_not_visual_device_test"
        }, "\t"))
        report.close()
    _check(report != null, "starter village report was written")
    game.queue_free()
    await process_frame
    quit(1 if failures > 0 else 0)
