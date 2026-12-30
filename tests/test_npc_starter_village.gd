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

    var pois: Dictionary = game.get("village_pois")
    _check(pois.size() >= 13, "village creates all named home, work, meal, social and shelter POIs")
    var poi_nodes_valid := true
    for poi_id in pois:
        var poi: Node3D = pois[poi_id]
        if not is_instance_valid(poi) or not poi.is_in_group("village_poi") or poi.get_meta("poi_id", "") != poi_id:
            poi_nodes_valid = false
    _check(poi_nodes_valid, "every POI is a live named world node with its category metadata")

    var expected_work := {
        "family_parent_a": "work_garden",
        "family_parent_b": "work_woodyard",
        "family_child": "work_schoolyard",
        "commander_01": "work_watchtower",
        "knight_01": "work_training_yard"
    }
    game.set("village_time_minutes", 8.0 * 60.0)
    var work_assignments_valid := true
    for npc in units:
        var schedule: Dictionary = game.call("get_npc_schedule", npc)
        if str(schedule.get("activity")) != "work" or str(schedule.get("poi_id")) != str(expected_work.get(str(npc.get("npc_id")), "")):
            work_assignments_valid = false
        if not pois.has(str(schedule.get("poi_id"))):
            work_assignments_valid = false
        var target: Vector3 = schedule.get("target", Vector3.ZERO)
        if target == Vector3.ZERO:
            work_assignments_valid = false
    _check(work_assignments_valid, "each resident receives a distinct role-appropriate workplace and reachable POI")

    game.set("village_time_minutes", 12.0 * 60.0)
    var meal_schedule_valid := true
    for npc in units:
        var schedule: Dictionary = game.call("get_npc_schedule", npc)
        if str(schedule.get("activity")) != "lunch" or str(schedule.get("poi_id")) != "meal_hall":
            meal_schedule_valid = false
    _check(meal_schedule_valid, "all residents receive the scheduled shared lunch break")

    game.set("village_time_minutes", 22.0 * 60.0)
    var sleep_schedule_valid := true
    for npc in units:
        var schedule: Dictionary = game.call("get_npc_schedule", npc)
        if str(schedule.get("activity")) != "sleep" or not str(schedule.get("poi_id")).begins_with("home_"):
            sleep_schedule_valid = false
    _check(sleep_schedule_valid, "all residents return to their own homes for the night")

    game.set("village_time_minutes", 18.0 * 60.0)
    var free_time_valid := true
    for npc in units:
        var schedule: Dictionary = game.call("get_npc_schedule", npc)
        if str(schedule.get("activity")) != "free_roam" or bool(schedule.get("mandatory", true)):
            free_time_valid = false
        var goal: Dictionary = game.call("get_npc_autonomous_goal", npc)
        if str(goal.get("poi_id", "")).is_empty() or goal.get("target", Vector3.ZERO) == Vector3.ZERO:
            free_time_valid = false
    _check(free_time_valid, "evening is autonomous free time with optional self-chosen destinations, not forced social routing")

    game.set("village_time_minutes", 10.0 * 60.0)
    var work_is_mandatory := true
    for npc in units:
        var schedule: Dictionary = game.call("get_npc_schedule", npc)
        if not bool(schedule.get("mandatory", false)) or str(schedule.get("activity")) != "work":
            work_is_mandatory = false
    _check(work_is_mandatory, "work shifts remain mandatory only during their scheduled time window")

    game.set("village_time_minutes", 5.5 * 60.0)
    var morning_is_free := true
    for npc in units:
        var schedule: Dictionary = game.call("get_npc_schedule", npc)
        if bool(schedule.get("mandatory", true)) or str(schedule.get("activity")) != "free_roam":
            morning_is_free = false
    _check(morning_is_free, "unscheduled morning hours remain free rather than forcing a waypoint")

    var mother: Node = null
    var father: Node = null
    var child: Node = null
    for npc in units:
        match str(npc.get("npc_id")):
            "family_parent_a": mother = npc
            "family_parent_b": father = npc
            "family_child": child = npc
    var food_before := int(game.get("food"))
    var wood_before := int(game.get("wood"))
    var child_xp_before := int(child.get("brain").experience_points) if child != null else -1
    if mother != null: game.call("perform_npc_activity", mother, "tend_crops")
    if father != null: game.call("perform_npc_activity", father, "gather_and_cut_wood")
    if child != null: game.call("perform_npc_activity", child, "study_and_play")
    _check(int(game.get("food")) == food_before + 1, "farmer NPC performs work and produces food")
    _check(int(game.get("wood")) == wood_before + 1, "woodcutter NPC performs work and produces wood")
    _check(child != null and int(child.get("brain").experience_points) > child_xp_before, "child NPC gains experience from study/play activity")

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
