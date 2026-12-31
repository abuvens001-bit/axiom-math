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
    # Snapshot the initial economy before NPC work intentionally produces resources.
    var starter_resources_preserved := (
        int(game.get("gold")) == 250
        and int(game.get("wood")) == 180
        and int(game.get("food")) == 120
        and int(game.get("stone")) == 100
    )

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

    var central_hall_valid := false
    if buildings.size() > 4:
        var hall: Node = buildings[4]
        central_hall_valid = (
            str(hall.get("building_name")) == "Village Hall"
            and str(hall.get("model_id")).is_empty()
            and Vector2(hall.global_position.x, hall.global_position.z).distance_to(Vector2(0.0, 0.0)) < 0.1
        )
    _check(central_hall_valid, "central plot is a real procedural Village Hall at the heart of the settlement, not a cottage GLB")

    var square_pois: Dictionary = game.get("village_pois")
    var square_poi: Node3D = square_pois.get("village_square")
    var square_valid := square_poi != null and Vector2(square_poi.global_position.x, square_poi.global_position.z).distance_to(Vector2(0.0, 8.0)) < 0.1
    _check(square_valid, "open village square is placed directly in front of the central hall")

    var road_root := game.get_node_or_null("VillageRoadNetwork")
    var plaza_mesh: MeshInstance3D = game.get_node_or_null("VillageRoadNetwork/CentralMarketSquare")
    var roads_valid := road_root != null and plaza_mesh != null and plaza_mesh.mesh != null and plaza_mesh.mesh.get_surface_count() > 0
    if roads_valid:
        roads_valid = road_root.get_node_or_null("MainStreet") != null and road_root.get_node_or_null("WestLane") != null and road_root.get_node_or_null("EastMarketLane") != null
    _check(roads_valid, "central paved square and connected main, west and market lanes are real rendered meshes")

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

    var needs_valid := mother != null and mother.get("brain") != null
    if needs_valid:
        var mother_brain: Variant = mother.get("brain")
        needs_valid = mother_brain.hunger >= 0.0 and mother_brain.hunger <= 1.0 and mother_brain.energy >= 0.0 and mother_brain.energy <= 1.0
        var previous_hunger: float = float(mother_brain.hunger)
        mother_brain.advance_needs(120.0, true)
        needs_valid = needs_valid and mother_brain.hunger > previous_hunger
        mother_brain.satisfy_need("hunger", 0.25)
        needs_valid = needs_valid and mother_brain.hunger < previous_hunger + 0.05
    _check(needs_valid, "NPC needs evolve over time and can be satisfied by activities")

    var personality_valid := true
    for npc in units:
        var npc_brain: Variant = npc.get("brain")
        if npc_brain == null or not npc_brain.personality.has("sociability") or not npc_brain.personality.has("curiosity"):
            personality_valid = false
    _check(personality_valid, "every NPC has an individual personality profile")

    if mother != null:
        var mother_brain: Variant = mother.get("brain")
        mother_brain.hunger = 0.95
        mother_brain.energy = 1.0
        mother_brain.social_need = 0.0
        var need_choice: Dictionary = mother_brain.choose_autonomous_candidate([
            {"poi_id":"meal_hall","action":"eat","need":"hunger"},
            {"poi_id":"home_mother","action":"sleep","need":"energy"}
        ])
        _check(str(need_choice.get("action")) == "eat", "urgent hunger influences autonomous destination selection")

    if mother != null and father != null:
        var mother_brain: Variant = mother.get("brain")
        var father_brain: Variant = father.get("brain")
        mother_brain.relationships["family_parent_b"] = 0.0
        father_brain.relationships["family_parent_a"] = 0.0
        mother_brain.stress = 0.1
        father_brain.stress = 0.1
        # This test places both residents at their POI; neither is travelling to a scheduled destination.
        mother.set("has_destination", false)
        father.set("has_destination", false)
        # Keep the child outside encounter range so this assertion targets the intended pair.
        child.global_position = Vector3(50.0, 0.0, 50.0)
        game.call("resolve_npc_social_encounter", mother)
        _check(mother_brain.get_relationship("family_parent_b") > 0.0 and father_brain.get_relationship("family_parent_a") > 0.0, "nearby NPC encounters create reciprocal remembered relationships")
        var mother_bubble: Label3D = mother.get_node_or_null("DialogueBubble") as Label3D
        _check(mother_bubble != null and mother_bubble.visible, "a real nearby NPC encounter displays the opening dialogue bubble")
        var mother_to_father: Vector3 = (father.global_position - mother.global_position).normalized()
        _check((-mother.global_transform.basis.z).dot(mother_to_father) > 0.9, "NPC turns its body toward the conversation partner")
        _check(not game.get("dialogue_queue").is_empty(), "the listener's next turn is queued for a paced conversation")
        _check(game.call("is_npc_in_active_dialogue", mother) and game.call("is_npc_in_active_dialogue", father), "both participants stay reserved for the full conversation, not just their queued turn")
        _check(float(mother.get("conversation_pause_remaining")) > 0.0 and float(father.get("conversation_pause_remaining")) > 0.0, "both residents pause their movement while the conversation turns are being delivered")
        var queue_size_before_third_npc: int = game.get("dialogue_queue").size()
        child.global_position = mother.global_position + Vector3(0.0, 0.0, 1.0)
        game.call("resolve_npc_social_encounter", child)
        _check(game.get("dialogue_queue").size() == queue_size_before_third_npc and not game.call("is_npc_in_active_dialogue", child), "a third nearby NPC cannot interrupt or duplicate an active pair conversation")
        child.global_position = Vector3(50.0, 0.0, 50.0)
        var conversation_poi := str(game.call("get_npc_conversation_poi", mother, father))
        _check(game.get("village_pois").has(conversation_poi), "conversation context resolves to a real nearby named POI")
        game.call("_advance_dialogue_queue", 10.0)
        var father_bubble: Label3D = father.get_node_or_null("DialogueBubble") as Label3D
        _check(father_bubble != null and father_bubble.visible, "the listener speaks after the opening line even after a long frame")
        var relationship_after_first_encounter: float = mother_brain.get_relationship("family_parent_b")
        game.call("resolve_npc_social_encounter", mother)
        _check(is_equal_approx(mother_brain.get_relationship("family_parent_b"), relationship_after_first_encounter), "NPCs cannot repeatedly farm relationship gains during the social cooldown")
        mother_brain.advance_needs(45.0, false)
        father_brain.advance_needs(45.0, false)
        _check(mother_brain.can_start_social_encounter() and father_brain.can_start_social_encounter(), "social cooldown expires as game time advances")
        while not game.get("dialogue_queue").is_empty():
            game.call("_advance_dialogue_queue", 10.0)
        _check(not game.call("is_npc_in_active_dialogue", mother) and not game.call("is_npc_in_active_dialogue", father), "conversation reservations are released after the final queued turn")
        _check(float(mother.get("conversation_pause_remaining")) <= 0.0 and float(father.get("conversation_pause_remaining")) <= 0.0, "both residents resume movement immediately after the final dialogue turn")
        mother_brain.social_cooldown_remaining = 0.0
        father_brain.social_cooldown_remaining = 0.0
        mother.set("has_destination", true)
        var queue_before_scheduled_travel: int = game.get("dialogue_queue").size()
        game.call("resolve_npc_social_encounter", mother)
        _check(game.get("dialogue_queue").size() == queue_before_scheduled_travel, "NPCs travelling to scheduled destinations are not pulled into optional conversations")
        mother.set("has_destination", false)
        mother_brain.life_goal = "help_neighbors"
        mother_brain.hunger = 0.0
        mother_brain.energy = 1.0
        mother_brain.social_need = 0.0
        mother_brain.stress = 0.0
        var goal_choice: Dictionary = mother_brain.choose_autonomous_candidate([
            {"poi_id":"village_square","action":"socialize","need":"social"},
            {"poi_id":"home_mother","action":"rest_at_home","need":"energy"}
        ])
        _check(str(goal_choice.get("action")) == "socialize", "personal life goals influence autonomous decisions")
        _check(not str(mother_brain.life_goal).is_empty() and not str(father_brain.life_goal).is_empty(), "NPCs receive persistent role-appropriate personal life goals")
        mother_brain.stress = 0.9
        father_brain.stress = 0.9
        game.call("resolve_npc_social_encounter", mother)
        var disagreement_remembered := false
        for memory in mother_brain.memories:
            if str(memory.get("key", "")) == "disagreement":
                disagreement_remembered = true
        _check(disagreement_remembered and mother_brain.get_relationship("family_parent_b") < 0.0, "high-stress encounters can create remembered disagreements and relationship changes")
    else:
        _check(false, "nearby NPC encounter test has both family members")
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
            "resources_preserved": starter_resources_preserved,
            "renderer": "headless_gameplay_scene_not_visual_device_test"
        }, "\t"))
        report.close()
    _check(report != null, "starter village report was written")
    game.queue_free()
    await process_frame
    quit(1 if failures > 0 else 0)
