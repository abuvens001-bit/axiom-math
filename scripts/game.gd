extends Node3D

const UNIT_SCRIPT = preload("res://scripts/unit.gd")
const BUILDING_SCRIPT = preload("res://scripts/building.gd")
const PLACEMENT_SERVICE = preload("res://scripts/placement_service.gd")
const ECONOMY_SERVICE = preload("res://scripts/economy_service.gd")
const SAVE_SERVICE = preload("res://scripts/save_service.gd")
const NAVIGATION_SERVICE = preload("res://scripts/navigation_service.gd")
const BOSS_SCRIPT = preload("res://scripts/boss.gd")
const BUILDING_CATALOG := [
    {"name": "Thatched Cottage", "terrain": "Plains"},
    {"name": "Stone Cottage", "terrain": "Plains"},
    {"name": "Timber House", "terrain": "Plains"},
    {"name": "Longhouse", "terrain": "Plains"},
    {"name": "Village Hall", "terrain": "Plains"},
    {"name": "Market Stall", "terrain": "Plains"},
    {"name": "Market Hall", "terrain": "Plains"},
    {"name": "Granary", "terrain": "Plains"},
    {"name": "Windmill", "terrain": "Plains"},
    {"name": "Watermill", "terrain": "Plains"},
    {"name": "Shepherd Hut", "terrain": "Plains"},
    {"name": "Stable", "terrain": "Plains"},
    {"name": "Horse Ranch", "terrain": "Plains"},
    {"name": "Chicken Coop", "terrain": "Plains"},
    {"name": "Pigsty", "terrain": "Plains"},
    {"name": "Dairy Barn", "terrain": "Plains"},
    {"name": "Wheat Farm", "terrain": "Plains"},
    {"name": "Vegetable Farm", "terrain": "Plains"},
    {"name": "Orchard House", "terrain": "Plains"},
    {"name": "Brewery", "terrain": "Plains"},
    {"name": "Lumber Camp", "terrain": "Forest"},
    {"name": "Forester Lodge", "terrain": "Forest"},
    {"name": "Woodcutter Hut", "terrain": "Forest"},
    {"name": "Charcoal Burner", "terrain": "Forest"},
    {"name": "Hunter Lodge", "terrain": "Forest"},
    {"name": "Trapper Cabin", "terrain": "Forest"},
    {"name": "Herbalist Hut", "terrain": "Forest"},
    {"name": "Apothecary", "terrain": "Forest"},
    {"name": "Bee Yard", "terrain": "Forest"},
    {"name": "Mushroom Shed", "terrain": "Forest"},
    {"name": "Wooden Watchtower", "terrain": "Forest"},
    {"name": "Timber Fort", "terrain": "Forest"},
    {"name": "Ranger Post", "terrain": "Forest"},
    {"name": "Deer Farm", "terrain": "Forest"},
    {"name": "Sawmill", "terrain": "Forest"},
    {"name": "Carpenter Workshop", "terrain": "Forest"},
    {"name": "Bowyer Workshop", "terrain": "Forest"},
    {"name": "Fletcher Hut", "terrain": "Forest"},
    {"name": "Forest Shrine", "terrain": "Forest"},
    {"name": "Resin Workshop", "terrain": "Forest"},
    {"name": "Mountain Keep", "terrain": "Highlands"},
    {"name": "Hilltop Castle", "terrain": "Highlands"},
    {"name": "Stone Watchtower", "terrain": "Highlands"},
    {"name": "Shepherd Stone Hut", "terrain": "Highlands"},
    {"name": "Goat Farm", "terrain": "Highlands"},
    {"name": "Eagle Aerie", "terrain": "Highlands"},
    {"name": "Cliff Monastery", "terrain": "Highlands"},
    {"name": "Mountain Shrine", "terrain": "Highlands"},
    {"name": "Signal Beacon", "terrain": "Highlands"},
    {"name": "Highland Hall", "terrain": "Highlands"},
    {"name": "Quarry Camp", "terrain": "Highlands"},
    {"name": "Granite Mason", "terrain": "Highlands"},
    {"name": "Slate Workshop", "terrain": "Highlands"},
    {"name": "Iron Mine", "terrain": "Highlands"},
    {"name": "Copper Mine", "terrain": "Highlands"},
    {"name": "Silver Mine", "terrain": "Highlands"},
    {"name": "Smelter", "terrain": "Highlands"},
    {"name": "Blacksmith Forge", "terrain": "Highlands"},
    {"name": "Armoury", "terrain": "Highlands"},
    {"name": "Siege Workshop", "terrain": "Highlands"},
    {"name": "Fisher Hut", "terrain": "Riverlands"},
    {"name": "Fishing Pier", "terrain": "Riverlands"},
    {"name": "River Market", "terrain": "Riverlands"},
    {"name": "Ferry House", "terrain": "Riverlands"},
    {"name": "Boathouse", "terrain": "Riverlands"},
    {"name": "Harbour Store", "terrain": "Riverlands"},
    {"name": "Riverside Inn", "terrain": "Riverlands"},
    {"name": "Waterwheel Mill", "terrain": "Riverlands"},
    {"name": "Canal Lock", "terrain": "Riverlands"},
    {"name": "Bridge Tollhouse", "terrain": "Riverlands"},
    {"name": "Reed Cutter Hut", "terrain": "Riverlands"},
    {"name": "Salt House", "terrain": "Riverlands"},
    {"name": "Net Maker", "terrain": "Riverlands"},
    {"name": "Smokehouse", "terrain": "Riverlands"},
    {"name": "River Shrine", "terrain": "Riverlands"},
    {"name": "Dockyard", "terrain": "Riverlands"},
    {"name": "Merchant Wharf", "terrain": "Riverlands"},
    {"name": "Lakeside Manor", "terrain": "Riverlands"},
    {"name": "Flood Watch Post", "terrain": "Riverlands"},
    {"name": "Irrigation Station", "terrain": "Riverlands"},
    {"name": "Stilt House", "terrain": "Marsh"},
    {"name": "Reed Hall", "terrain": "Marsh"},
    {"name": "Marsh Watchtower", "terrain": "Marsh"},
    {"name": "Peat Cutter Hut", "terrain": "Marsh"},
    {"name": "Herbalist Boardwalk", "terrain": "Marsh"},
    {"name": "Bog Iron Furnace", "terrain": "Marsh"},
    {"name": "Tannery", "terrain": "Marsh"},
    {"name": "Dye Workshop", "terrain": "Marsh"},
    {"name": "Marsh Shrine", "terrain": "Marsh"},
    {"name": "Willow Farm", "terrain": "Marsh"},
    {"name": "Causeway Gate", "terrain": "Marsh"},
    {"name": "Raised Granary", "terrain": "Marsh"},
    {"name": "Heron Aerie", "terrain": "Marsh"},
    {"name": "Fen Fisher Hut", "terrain": "Marsh"},
    {"name": "Moss Brewery", "terrain": "Marsh"},
    {"name": "Wetland Apiary", "terrain": "Marsh"},
    {"name": "Bogwood Sawmill", "terrain": "Marsh"},
    {"name": "Medicinal Garden", "terrain": "Marsh"},
    {"name": "Marsh Fort", "terrain": "Marsh"},
    {"name": "Hidden Outpost", "terrain": "Marsh"},
]

const RARITIES := [
    {"name": "Worn", "chance": 0.24, "color": Color(0.55, 0.55, 0.55)},
    {"name": "Common", "chance": 0.22, "color": Color(0.78, 0.78, 0.72)},
    {"name": "Uncommon", "chance": 0.18, "color": Color(0.30, 0.72, 0.38)},
    {"name": "Fine", "chance": 0.14, "color": Color(0.25, 0.58, 0.88)},
    {"name": "Rare", "chance": 0.10, "color": Color(0.62, 0.38, 0.88)},
    {"name": "Epic", "chance": 0.08, "color": Color(0.95, 0.58, 0.20)},
    {"name": "Legendary", "chance": 0.04, "color": Color(1.0, 0.82, 0.18)}
]

const TRAITS := [
    "Ancient","Reinforced","Overgrown","Royal","Compact","Grand","Weathered","Ornate","Fortified","Abandoned",
    "Blessed","Cursed","Scholarly","Trade-focused","Self-sufficient","Well-defended","Hidden","繁盛","Flood-resistant","Fire-resistant",
    "Wind-shaped","Stone-faced","Timber-framed","Moss-covered","Bannered","Underground cellar","Expanded yard","Twin-winged","Master-crafted","Festival-decorated"
]

const ROOF_NAMES := [
    "Gabled","Hipped","Pyramid","Conical","Flat parapet","Stepped","Mansard","Dome","Turreted","Thatched"
]

# Lore/data registry for future boss encounters; not yet connected to gameplay.
const BOSS_BIOMES := [
    {"name": "Ashen Crown Caldera", "boss": "Cinder Warden", "terrain": "Highlands", "hazard": "ash storms"},
    {"name": "Moonroot Wildwood", "boss": "Elder Thorn", "terrain": "Forest", "hazard": "living roots"},
    {"name": "Drowned Bellfen", "boss": "The Mire Herald", "terrain": "Marsh", "hazard": "deep bogs"},
    {"name": "Glasswater Reach", "boss": "Tideglass Serpent", "terrain": "Riverlands", "hazard": "shifting currents"},
    {"name": "Sunscar Expanse", "boss": "The Dune Colossus", "terrain": "Plains", "hazard": "heat mirages"}
]

var selected_unit: Node3D
var units: Array[Node3D] = []
var buildings: Array[Node3D] = []
var gold := 250
var wood := 180
var food := 120
var stone := 100
var camera: Camera3D
var hud_label: Label
var hint_label: Label
var rng := RandomNumberGenerator.new()
var build_count := 0
var economy_timer: Timer
var active_boss: Node3D
var boss_label: Label

func _ready() -> void:
    rng.randomize()
    _make_world()
    _make_camera()
    _make_lighting()
    _make_ui()
    _spawn_starting_units()
    _start_economy_timer()
    _update_hud()

func _height_at(x: float, z: float) -> float:
    return sin(x * 0.16) * 0.75 + cos(z * 0.13) * 0.65 + sin((x + z) * 0.09) * 0.45

func _terrain_at(pos: Vector3) -> String:
    var h := _height_at(pos.x, pos.z)
    if pos.x < -9.0 and pos.z < 8.0:
        return "Forest"
    if pos.x > 9.0 and pos.z > -5.0:
        return "Highlands"
    if pos.z < -11.0:
        return "Riverlands"
    if pos.z > 11.0:
        return "Marsh"
    if h > 0.55:
        return "Highlands"
    return "Plains"

func _make_world() -> void:
    # Procedural rolling terrain mesh with matching collision.
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var size := 80.0
    var steps := 80
    for z in range(steps):
        for x in range(steps):
            var x0 := -size / 2.0 + size * float(x) / steps
            var z0 := -size / 2.0 + size * float(z) / steps
            var x1 := -size / 2.0 + size * float(x + 1) / steps
            var z1 := -size / 2.0 + size * float(z + 1) / steps
            _add_terrain_quad(st, Vector3(x0, _height_at(x0,z0), z0), Vector3(x1, _height_at(x1,z0), z0), Vector3(x1, _height_at(x1,z1), z1), Vector3(x0, _height_at(x0,z1), z1))
    st.generate_normals()
    var terrain_mesh := st.commit()
    var terrain_body := StaticBody3D.new()
    var terrain_visual := MeshInstance3D.new()
    terrain_visual.mesh = terrain_mesh
    var terrain_mat := StandardMaterial3D.new()
    terrain_mat.vertex_color_use_as_albedo = true
    terrain_mat.albedo_color = Color.WHITE
    terrain_mat.roughness = 1.0
    terrain_visual.material_override = terrain_mat
    terrain_body.add_child(terrain_visual)
    var collision := CollisionShape3D.new()
    collision.shape = terrain_mesh.create_trimesh_shape()
    terrain_body.add_child(collision)
    add_child(terrain_body)

func _add_terrain_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
    var col_a := _terrain_color(a)
    var col_b := _terrain_color(b)
    var col_c := _terrain_color(c)
    var col_d := _terrain_color(d)
    # Keep triangle winding upward so the terrain is visible from above.
    st.set_color(col_a); st.add_vertex(a)
    st.set_color(col_d); st.add_vertex(d)
    st.set_color(col_c); st.add_vertex(c)
    st.set_color(col_a); st.add_vertex(a)
    st.set_color(col_c); st.add_vertex(c)
    st.set_color(col_b); st.add_vertex(b)

func _terrain_color(p: Vector3) -> Color:
    var t := _terrain_at(p)
    match t:
        "Forest": return Color(0.20, 0.36, 0.18)
        "Highlands": return Color(0.48, 0.47, 0.43)
        "Riverlands": return Color(0.34, 0.48, 0.40)
        "Marsh": return Color(0.38, 0.45, 0.28)
        _: return Color(0.43, 0.56, 0.30)

func _make_camera() -> void:
    camera = Camera3D.new()
    camera.position = Vector3(0, 29, 25)
    camera.rotation_degrees = Vector3(-48, 0, 0)
    camera.current = true
    camera.fov = 55
    add_child(camera)

func _make_lighting() -> void:
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-55, -30, 0)
    sun.light_energy = 1.25
    add_child(sun)
    var env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    environment.sky = Sky.new()
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.72, 0.78, 0.68)
    environment.ambient_light_energy = 0.65
    env.environment = environment
    add_child(env)

func _make_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var panel := PanelContainer.new()
    panel.position = Vector2(16, 14)
    panel.custom_minimum_size = Vector2(500, 52)
    layer.add_child(panel)
    hud_label = Label.new()
    hud_label.add_theme_font_size_override("font_size", 17)
    panel.add_child(hud_label)

    var build_button := Button.new()
    build_button.text = "Build Random (50 wood)"
    build_button.position = Vector2(16, 82)
    build_button.custom_minimum_size = Vector2(220, 46)
    build_button.pressed.connect(_build_random)
    layer.add_child(build_button)

    var save_button := Button.new()
    save_button.text = "Save"
    save_button.position = Vector2(250, 82)
    save_button.custom_minimum_size = Vector2(90, 46)
    save_button.pressed.connect(_save_game)
    layer.add_child(save_button)
    var load_button := Button.new()
    load_button.text = "Load"
    load_button.position = Vector2(348, 82)
    load_button.custom_minimum_size = Vector2(90, 46)
    load_button.pressed.connect(_load_game)
    layer.add_child(load_button)
    var boss_button := Button.new()
    boss_button.text = "Boss Region"
    boss_button.position = Vector2(446, 82)
    boss_button.custom_minimum_size = Vector2(130, 46)
    boss_button.pressed.connect(_spawn_boss)
    layer.add_child(boss_button)
    boss_label = Label.new()
    boss_label.position = Vector2(16, 138)
    boss_label.add_theme_font_size_override("font_size", 16)
    boss_label.visible = false
    layer.add_child(boss_label)

    var hint_panel := PanelContainer.new()
    hint_panel.anchor_left = 0.0
    hint_panel.anchor_top = 1.0
    hint_panel.anchor_right = 1.0
    hint_panel.anchor_bottom = 1.0
    hint_panel.offset_left = 16
    hint_panel.offset_top = -68
    hint_panel.offset_right = -16
    hint_panel.offset_bottom = -12
    layer.add_child(hint_panel)
    hint_label = Label.new()
    hint_label.text = "NEXORA EMPIRES • 100 buildings • 5 terrain families • 7 rarity levels"
    hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint_label.add_theme_font_size_override("font_size", 15)
    hint_panel.add_child(hint_label)

func _spawn_starting_units() -> void:
    for i in range(4):
        var unit = UNIT_SCRIPT.new()
        var p := Vector3(-3.0 + i * 2.0, _height_at(-3.0 + i * 2.0, 2.0), 2.0)
        unit.position = p
        add_child(unit)
        units.append(unit)

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
            _select_or_move(event.position)
        elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
            _move_selected(event.position)
    elif event is InputEventScreenTouch and event.pressed:
        _select_or_move(event.position)
    elif event is InputEventKey and event.pressed:
        var move := Vector3.ZERO
        if event.keycode == KEY_W: move.z -= 1
        if event.keycode == KEY_S: move.z += 1
        if event.keycode == KEY_A: move.x -= 1
        if event.keycode == KEY_D: move.x += 1
        camera.position += move * 1.2

func _select_or_move(screen_pos: Vector2) -> void:
    var hit := _raycast(screen_pos)
    if hit.is_empty(): return
    var collider = hit.get("collider")
    if collider != null and collider.is_in_group("bosses"):
        _damage_boss(collider)
        return
    if collider != null and collider.is_in_group("units"):
        _set_selected(collider)
    elif selected_unit != null:
        _command_unit_move(selected_unit, hit.position)

func _move_selected(screen_pos: Vector2) -> void:
    if selected_unit == null: return
    var hit := _raycast(screen_pos)
    if not hit.is_empty():
        var collider = hit.get("collider")
        if collider != null and collider.is_in_group("bosses"):
            _damage_boss(collider)
        else:
            _command_unit_move(selected_unit, hit.position)

func _command_unit_move(unit: Node3D, target: Vector3) -> void:
    var path: Array[Vector3] = NAVIGATION_SERVICE.find_path(unit.global_position, target, buildings)
    if path.is_empty():
        hint_label.text = "No safe route to that destination."
        return
    if unit.has_method("set_path"):
        unit.set_path(path)
    else:
        unit.set_destination(target)

func _raycast(screen_pos: Vector2) -> Dictionary:
    var origin := camera.project_ray_origin(screen_pos)
    var direction := camera.project_ray_normal(screen_pos)
    var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 200.0)
    return get_world_3d().direct_space_state.intersect_ray(query)

func _set_selected(unit: Node3D) -> void:
    if selected_unit != null and is_instance_valid(selected_unit):
        selected_unit.set_selected(false)
    selected_unit = unit
    selected_unit.set_selected(true)
    hint_label.text = "Selected soldier • Tap ground to move"

func _pick_rarity() -> Dictionary:
    var roll := rng.randf()
    var cumulative := 0.0
    for rarity in RARITIES:
        cumulative += rarity["chance"]
        if roll <= cumulative:
            return rarity
    return RARITIES[RARITIES.size() - 1]

func _build_random() -> void:
    if wood < 50:
        hint_label.text = "Not enough wood. Need 50 wood."
        return
    var pos: Variant = _find_random_build_spot()
    if pos == null:
        hint_label.text = "No valid building site found."
        return
    wood -= 50
    build_count += 1
    var terrain := _terrain_at(pos)
    var suitable: Array = []
    for entry in BUILDING_CATALOG:
        if entry["terrain"] == terrain:
            suitable.append(entry)
    if suitable.is_empty():
        suitable = BUILDING_CATALOG

    var entry: Dictionary = suitable[rng.randi_range(0, suitable.size() - 1)]
    var rarity: Dictionary = _pick_rarity()
    var building_trait: String = TRAITS[rng.randi_range(0, TRAITS.size() - 1)]
    var roof_index := rng.randi_range(0, ROOF_NAMES.size() - 1)

    var building = BUILDING_SCRIPT.new()
    building.building_name = entry["name"]
    building.terrain_type = terrain
    building.rarity = rarity["name"]
    building.rarity_color = rarity["color"]
    building.special_trait = building_trait
    building.roof_variant = roof_index
    building.variant_seed = rng.randi()
    building.position = Vector3(pos.x, _height_at(pos.x, pos.z), pos.z)
    building.rotation.y = rng.randf_range(0.0, TAU)
    var size_scale := rng.randf_range(0.82, 1.55)
    building.scale = Vector3(size_scale, rng.randf_range(0.85, 1.6), size_scale)
    add_child(building)
    buildings.append(building)

    var bonus := ""
    if rarity["name"] == "Legendary":
        gold += 100
        bonus = " • +100 gold"
    elif rarity["name"] == "Epic":
        food += 40
        bonus = " • +40 food"
    elif rarity["name"] == "Rare":
        stone += 25
        bonus = " • +25 stone"

    hint_label.text = "%s %s • %s • %s terrain • %s roof%s" % [
        rarity["name"], entry["name"], building_trait, terrain, ROOF_NAMES[roof_index], bonus
    ]
    _update_hud()

func _find_random_build_spot() -> Variant:
    for attempt in range(100):
        var candidate := Vector3(rng.randf_range(-32.0, 32.0), 0.0, rng.randf_range(-32.0, 32.0))
        var validation: Dictionary = PLACEMENT_SERVICE.validate(candidate, buildings, units, Callable(self, "_height_at"))
        if validation["valid"]:
            return candidate
    return null

func _update_hud() -> void:
    if hud_label:
        hud_label.text = "  GOLD: %d   WOOD: %d   FOOD: %d   STONE: %d   BUILDINGS: %d" % [gold, wood, food, stone, buildings.size()]

func _start_economy_timer() -> void:
    economy_timer = Timer.new()
    economy_timer.wait_time = 5.0
    economy_timer.one_shot = false
    economy_timer.timeout.connect(_economy_tick)
    add_child(economy_timer)
    economy_timer.start()

func _economy_tick() -> void:
    var income: Dictionary = ECONOMY_SERVICE.calculate_income(buildings)
    gold += income["gold"]
    wood += income["wood"]
    food += income["food"]
    stone += income["stone"]
    _update_hud()

func _save_game() -> void:
    var result: Error = SAVE_SERVICE.save_game("user://nexora_save.cfg", self)
    hint_label.text = "Save complete." if result == OK else "Save failed: %s" % error_string(result)

func _load_game() -> void:
    var data: Dictionary = SAVE_SERVICE.load_game("user://nexora_save.cfg")
    if data.is_empty():
        hint_label.text = "No valid save found."
        return
    gold = int(data.get("gold", gold))
    wood = int(data.get("wood", wood))
    food = int(data.get("food", food))
    stone = int(data.get("stone", stone))
    if int(data.get("schema_version", 1)) >= 2:
        rng.state = int(data.get("rng_state", rng.state))
        var camera_position: Array = data.get("camera_position", [])
        var camera_rotation: Array = data.get("camera_rotation", [])
        if camera_position.size() == 3:
            camera.position = Vector3(camera_position[0], camera_position[1], camera_position[2])
        if camera_rotation.size() == 3:
            camera.rotation = Vector3(camera_rotation[0], camera_rotation[1], camera_rotation[2])
        var saved_units: Array = data.get("units", [])
        # Restore the exact saved unit count rather than silently ignoring missing units.
        while units.size() > saved_units.size():
            var removed_unit: Node3D = units.pop_back()
            if is_instance_valid(removed_unit):
                removed_unit.queue_free()
        while units.size() < saved_units.size():
            var restored_unit = UNIT_SCRIPT.new()
            add_child(restored_unit)
            units.append(restored_unit)
        for i in range(saved_units.size()):
            if typeof(saved_units[i]) != TYPE_DICTIONARY:
                continue
            units[i].position = Vector3(
                float(saved_units[i].get("x", units[i].position.x)),
                float(saved_units[i].get("y", units[i].position.y)),
                float(saved_units[i].get("z", units[i].position.z))
            )
            units[i].rotation.y = float(saved_units[i].get("rotation", units[i].rotation.y))
            units[i].set_destination(units[i].global_position)
    for building in buildings:
        if is_instance_valid(building):
            building.queue_free()
    buildings.clear()
    for item in data.get("buildings", []):
        var restored = BUILDING_SCRIPT.new()
        restored.building_name = str(item.get("name", "Restored Building"))
        restored.terrain_type = str(item.get("terrain", "Plains"))
        restored.rarity = str(item.get("rarity", "Common"))
        restored.special_trait = str(item.get("trait", "Standard"))
        restored.roof_variant = int(item.get("roof", 0))
        restored.variant_seed = int(item.get("seed", 1))
        restored.position = Vector3(item.get("x", 0.0), item.get("y", 0.0), item.get("z", 0.0))
        restored.rotation.y = float(item.get("rotation", 0.0))
        restored.scale = Vector3(item.get("scale_x", 1.0), item.get("scale_y", 1.0), item.get("scale_z", 1.0))
        add_child(restored)
        buildings.append(restored)
    _update_hud()
    hint_label.text = "Loaded %d buildings." % buildings.size()

func _spawn_boss() -> void:
    if is_instance_valid(active_boss):
        hint_label.text = "A boss encounter is already active."
        return
    var biome: Dictionary = BOSS_BIOMES[rng.randi_range(0, BOSS_BIOMES.size() - 1)]
    var boss = BOSS_SCRIPT.new()
    boss.boss_name = biome["boss"]
    boss.biome_name = biome["name"]
    boss.boss_color = _boss_color_for_biome(biome["name"])
    boss.health = 250
    boss.max_health = 250
    boss.defeated.connect(_on_boss_defeated)
    boss.position = Vector3(0.0, _height_at(0.0, -25.0), -25.0)
    add_child(boss)
    active_boss = boss
    _update_boss_hud()
    hint_label.text = "Boss region opened: %s. Tap the guardian to attack." % biome["name"]

func _damage_boss(boss: Node) -> void:
    if not is_instance_valid(boss):
        return
    boss.take_damage(10)
    if is_instance_valid(active_boss):
        _update_boss_hud()

func _update_boss_hud() -> void:
    if boss_label == null:
        return
    if is_instance_valid(active_boss):
        boss_label.text = "%s • %s • HP %d/%d" % [active_boss.biome_name, active_boss.boss_name, active_boss.health, active_boss.max_health]
        boss_label.visible = true
    else:
        boss_label.visible = false

func _boss_color_for_biome(biome_name: String) -> Color:
    match biome_name:
        "Ashen Crown Caldera": return Color(0.92, 0.24, 0.08)
        "Moonroot Wildwood": return Color(0.22, 0.72, 0.30)
        "Drowned Bellfen": return Color(0.28, 0.62, 0.52)
        "Glasswater Reach": return Color(0.20, 0.72, 0.92)
        "Sunscar Expanse": return Color(0.96, 0.68, 0.16)
        _: return Color(0.72, 0.18, 0.22)

func _on_boss_defeated(boss_name: String) -> void:
    gold += 250
    stone += 100
    active_boss = null
    _update_boss_hud()
    hint_label.text = "%s defeated! +250 gold, +100 stone." % boss_name
    _update_hud()
