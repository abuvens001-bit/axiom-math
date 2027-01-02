extends Node3D

const UNIT_SCRIPT = preload("res://scripts/unit.gd")
const NPC_FACTORY = preload("res://scripts/npc_factory.gd")
const SAVE_CODEC = preload("res://scripts/npc_save_codec.gd")
const NPC_CONVERSATION_SCRIPT = preload("res://scripts/npc_conversation.gd")
var npc_conversation := NPC_CONVERSATION_SCRIPT.new()
const WORLD_SAVE_ID := "nexora_village_world"
const WORLD_SAVE_ROLE := "village_world"
const BUILDING_SCRIPT = preload("res://scripts/building.gd")
const LAYOUT = preload("res://scripts/world_layout.gd")
const TERRAIN_SCRIPT = preload("res://scripts/terrain.gd")
const VEGETATION_SCRIPT = preload("res://scripts/vegetation.gd")
const QUALITY_SCRIPT = preload("res://scripts/quality.gd")
const SCREEN_FIT = preload("res://scripts/entry/screen_fit.gd")
const FEEL = preload("res://scripts/village_feel.gd")
const JUICE = preload("res://scripts/expedition/juice.gd")
const ECONOMY = preload("res://scripts/economy.gd")
const MILITARY = preload("res://scripts/military.gd")
const RESEARCH = preload("res://scripts/research.gd")
const REALM = preload("res://scripts/realm.gd")
const COMMAND_UI = preload("res://scripts/command_ui.gd")
const CARDINAL = preload("res://scripts/cardinal/cardinal.gd")
const WATER_SHADER = preload("res://shaders/water_waves.gdshader")
const SKY_SHADER = preload("res://shaders/atmosphere_sky.gdshader")
const MOTION_BLUR_SHADER = preload("res://shaders/motion_blur.gdshader")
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

var selected_unit: Node3D
var units: Array[Node3D] = []
var buildings: Array[Node3D] = []
var gold := 250
var wood := 180
var food := 120
var stone := 100
var economy_clock := 0.0
var world_reset_pending := false
var placing_kind := ""
const UPGRADE := "upgrade" # placing_kind while choosing a building to improve
var newcomers := 0 # residents who settled after the starting five
var military: Node3D
var research = RESEARCH.new()
var realm = REALM.new()
var command_ui = COMMAND_UI.new()
var saved_strategy := {}
var cardinal = CARDINAL.new()
const EXPEDITION = preload("res://scripts/expedition/expedition.gd")
const EXPEDITION_PROGRESS = preload("res://scripts/expedition/progress.gd")
var expedition_progress = EXPEDITION_PROGRESS.new()
var expedition: Node3D
var hidden_layers: Array = []
var landforms: Array = [] # {x, z, radius, height} added to the natural ground
var build_button: Button
var build_menu: GridContainer
var camera: Camera3D
var hud_label: Label
var hint_label: Label
var rng := RandomNumberGenerator.new()
var build_count := 0
var terrain_control_texture: ImageTexture
var grass_multimesh_instance: MultiMeshInstance3D
var rock_multimesh_instance: MultiMeshInstance3D
var chat_log: Label
var chat_input: LineEdit
var chat_panel: PanelContainer # shown while someone is selected
var feel # sounds, markers and other feedback
var village_event := "daily_routine"
var village_event_clock := 0.0
var village_event_index := 0
var village_time_minutes := 6.0 * 60.0
var village_pois: Dictionary = {}
var dialogue_queue: Array[Dictionary] = []
var active_dialogue_npcs: Dictionary = {}
var erosion_noise := FastNoiseLite.new()
var terrain
var vegetation
var quality: Node
var sun_light: DirectionalLight3D
var world_environment: Environment
var ui_layer: CanvasLayer
var detail_clock := 0.0
var house_detail_distance := 52.0
var motion_blur_material: ShaderMaterial
var previous_camera_position := Vector3.ZERO
const TAP_SLOP := 16.0
var touches := {}
var touch_travel := 0.0
var touch_is_gesture := false
var world_save_clock := 0.0
const WORLD_SAVE_INTERVAL := 30.0 # also saved on building, pausing and closing
const VILLAGE_EVENTS := ["daily_routine", "neighbor_needs_help", "weather_bad", "family_separated", "supplies_low"]

func _ready() -> void:
    add_to_group("village_world")
    rng.randomize()
    LAYOUT.generate(_choose_world_seed())
    _setup_erosion_noise()
    _make_world()
    _make_camera()
    _make_lighting()
    _make_water()
    _make_motion_blur()
    _make_ui()
    _populate_starting_village()
    _make_village_roads()
    _create_village_pois()
    _load_world_state()
    _spawn_starting_units()
    for index in range(newcomers):
        _spawn_newcomer(index)
    _assign_households()
    _start_strategy()
    expedition_progress.load_state()
    _collect_expedition_rewards()
    _update_hud()
    quality = QUALITY_SCRIPT.new()
    add_child(quality)
    quality.setup(self, ui_layer)
    # Thumb-sized buttons, then every control finds its side of the screen.
    for control in ui_layer.get_children():
        if control is Button and control.position.y == 82.0:
            control.custom_minimum_size.y = 64.0
            control.add_theme_font_size_override("font_size", 19)
    for panel in [build_menu] + command_ui.panels.values():
        panel.position.y = 154.0
    chat_panel.position.y = 154.0
    feel = FEEL.new()
    add_child(feel)
    feel.setup(self, ui_layer)
    var sound_button := Button.new()
    sound_button.name = "SoundButton"
    sound_button.text = "Звук"
    sound_button.position = Vector2(1150, 14)
    sound_button.custom_minimum_size = Vector2(116, 56)
    sound_button.focus_mode = Control.FOCUS_NONE
    sound_button.pressed.connect(feel.sound.toggle)
    ui_layer.add_child(sound_button)
    for button in ui_layer.find_children("*", "Button", true, false):
        JUICE.bouncy(button)
    SCREEN_FIT.fit(ui_layer, SCREEN_FIT.insets(get_viewport().get_visible_rect().size.x))

# Back button: closes an open menu or selection. True if there was one.
func close_menus() -> bool:
    if expedition != null:
        var open_travel: bool = expedition.travel_panel.visible
        expedition.travel_panel.visible = false
        return open_travel
    var closed := false
    if build_menu.visible:
        build_menu.visible = false
        closed = true
    for panel in command_ui.panels.values():
        closed = closed or panel.visible
        panel.visible = false
    if not placing_kind.is_empty() or not military.pending_order.is_empty():
        placing_kind = ""
        military.pending_order = ""
        hint_label.text = "Отменено"
        closed = true
    if not closed and chat_panel.visible:
        deselect()
        closed = true
    return closed

func deselect() -> void:
    if selected_unit != null and is_instance_valid(selected_unit):
        selected_unit.set_selected(false)
    selected_unit = null
    chat_input.release_focus()
    chat_panel.visible = false

func save_everything() -> void:
    for npc in units:
        if is_instance_valid(npc) and npc.has_method("_save_runtime_state"):
            npc.call("_save_runtime_state", true)
    _save_world_state(true)
    if expedition != null:
        expedition.leave()

func _process(delta: float) -> void:
    _update_motion_blur(delta)
    detail_clock += delta
    if detail_clock >= 0.2 and camera != null:
        detail_clock = 0.0
        _update_house_detail()
    _advance_dialogue_queue(delta)
    economy_clock += delta
    if economy_clock >= ECONOMY.TICK_SECONDS:
        economy_clock = 0.0
        run_economy_tick()
    world_save_clock += delta
    if world_save_clock >= WORLD_SAVE_INTERVAL:
        world_save_clock = 0.0
        _save_world_state()
    # One real second advances ten in-game minutes; a full day lasts 144 real seconds.
    village_time_minutes = fposmod(village_time_minutes + delta * 10.0, 24.0 * 60.0)
    village_event_clock += delta
    if village_event_clock >= 12.0:
        village_event_clock = 0.0
        village_event_index = (village_event_index + 1) % VILLAGE_EVENTS.size()
        village_event = VILLAGE_EVENTS[village_event_index]
        if hint_label != null:
            hint_label.text = "Village event: " + village_event.replace("_", " ")

func get_village_context() -> Dictionary:
    return {
        "neighbor_needs_help": village_event == "neighbor_needs_help",
        "weather_bad": village_event == "weather_bad",
        "family_separated": village_event == "family_separated",
        "supplies_low": village_event == "supplies_low" or food < 30,
        "event": village_event
    }

func get_npc_conversation_poi(a: Node3D, b: Node3D) -> String:
    if a == null or b == null:
        return "default"
    var poi_a := str(a.get("current_poi_id"))
    var poi_b := str(b.get("current_poi_id"))
    if not poi_a.is_empty() and poi_a == poi_b:
        return poi_a
    var midpoint := (a.global_position + b.global_position) * 0.5
    var nearest_id := "default"
    var nearest_distance := INF
    for poi_id in village_pois:
        var marker: Node3D = village_pois[poi_id]
        if marker == null or not is_instance_valid(marker):
            continue
        var distance := Vector2(midpoint.x, midpoint.z).distance_to(Vector2(marker.global_position.x, marker.global_position.z))
        if distance < nearest_distance:
            nearest_distance = distance
            nearest_id = str(poi_id)
    return nearest_id if nearest_distance <= 14.0 else "default"

func _setup_erosion_noise() -> void:
    # Domain-warped multi-octave noise creates natural ridges, valleys and eroded slopes.
    erosion_noise.seed = 481516 if LAYOUT.SEED == 0 else LAYOUT.SEED
    erosion_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
    erosion_noise.frequency = 0.032
    erosion_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
    erosion_noise.fractal_octaves = 5
    erosion_noise.fractal_lacunarity = 2.0
    erosion_noise.fractal_gain = 0.48
    erosion_noise.domain_warp_enabled = true
    erosion_noise.domain_warp_amplitude = 3.2
    erosion_noise.domain_warp_frequency = 0.022

# Every plot gets a level pad, so no ground pokes through a floor.
const PAD_FLAT_RADIUS := 4.6
const PAD_BLEND_RADIUS := 7.0
var _pad_heights := PackedFloat32Array()

func _height_at(x: float, z: float) -> float:
    if _pad_heights.is_empty():
        for plot in LAYOUT.PLOTS:
            _pad_heights.append(_natural_height_at(plot.x, plot.y))
    var point := Vector2(x, z)
    var height := _natural_height_at(x, z)
    for form in landforms:
        var reach := point.distance_to(Vector2(form["x"], form["z"])) / float(form["radius"])
        if reach < 1.0:
            height += float(form["height"]) * (1.0 - smoothstep(0.0, 1.0, reach))
    var blended := height
    for i in range(LAYOUT.PLOTS.size()):
        var distance: float = LAYOUT.PLOTS[i].distance_to(point)
        if distance <= PAD_FLAT_RADIUS:
            return _pad_heights[i]
        if distance < PAD_BLEND_RADIUS:
            blended = lerpf(blended, _pad_heights[i], 1.0 - smoothstep(PAD_FLAT_RADIUS, PAD_BLEND_RADIUS, distance))
    return blended

# Gentle ground under the village, rolling country around it, hills at the rim
# and a carved river bed.
func _natural_height_at(x: float, z: float) -> float:
    var broad := erosion_noise.get_noise_2d(x, z)
    var detail := erosion_noise.get_noise_2d(x * 2.7 + 81.0, z * 2.7 - 37.0)
    var ridge := 1.0 - absf(erosion_noise.get_noise_2d(x * 0.55, z * 0.55))
    var away := Vector2(x, z - 10.0).length()
    var wild := smoothstep(30.0, 75.0, away)
    var base := sin(x * 0.16) * 0.35 + cos(z * 0.13) * 0.30
    var relief: float = LAYOUT.BIOMES[LAYOUT.BIOME]["hills"]
    var height := (base + broad * 2.35 + detail * 0.32 + pow(ridge, 3.0) * 0.55) * lerpf(0.32, relief, wild)
    height += smoothstep(72.0, 125.0, away) * (2.5 + pow(ridge, 2.0) * 7.0) * relief
    var river := LAYOUT.river_distance(Vector2(x, z))
    if river < 7.0:
        var bank := maxf(height, LAYOUT.WATER_LEVEL + 0.45)
        height = lerpf(-1.55, bank, smoothstep(2.4, 6.5, river))
    return height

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
    terrain = TERRAIN_SCRIPT.new()
    terrain_control_texture = terrain.build(self, _height_at)
    _scatter_terrain_instances()
    vegetation = VEGETATION_SCRIPT.new()
    vegetation.build(self, terrain)

func _scatter_terrain_instances() -> void:
    var grass_mesh := _make_grass_mesh()
    var rock_mesh := _make_rock_mesh()
    grass_multimesh_instance = _make_multimesh(grass_mesh, 1250, 0xA11CE, true)
    grass_multimesh_instance.name = "GPU_Instanced_Grass"
    grass_multimesh_instance.visibility_range_end = 70.0
    grass_multimesh_instance.visibility_range_end_margin = 8.0
    grass_multimesh_instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
    add_child(grass_multimesh_instance)
    rock_multimesh_instance = _make_multimesh(rock_mesh, 260, 0xB01D)
    rock_multimesh_instance.name = "GPU_Instanced_Rocks"
    rock_multimesh_instance.visibility_range_end = 95.0
    rock_multimesh_instance.visibility_range_end_margin = 12.0
    rock_multimesh_instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
    add_child(rock_multimesh_instance)

func _make_multimesh(mesh: Mesh, amount: int, seed_value: int, is_grass: bool = false) -> MultiMeshInstance3D:
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.mesh = mesh
    mm.instance_count = amount
    mm.visible_instance_count = amount
    var random := RandomNumberGenerator.new()
    random.seed = seed_value
    for i in range(amount):
        var x := random.randf_range(-38.0, 38.0)
        var z := random.randf_range(-38.0, 38.0)
        var y := _height_at(x, z)
        var sx := (_height_at(x + 0.25, z) - _height_at(x - 0.25, z)) / 0.5
        var sz := (_height_at(x, z + 0.25) - _height_at(x, z - 0.25)) / 0.5
        var slope := Vector2(sx, sz).length()
        if (is_grass and slope > 0.72) or LAYOUT.is_reserved(Vector2(x, z), 0.2):
            y -= 1000.0
        var scale := random.randf_range(0.65, 1.45)
        var basis := Basis(Vector3.UP, random.randf_range(0.0, TAU)).scaled(Vector3(scale, scale * random.randf_range(0.8, 1.3), scale))
        mm.set_instance_transform(i, Transform3D(basis, Vector3(x, y, z)))
    var instance := MultiMeshInstance3D.new()
    instance.multimesh = mm
    return instance


func _make_grass_mesh() -> ArrayMesh:
    var vertices := PackedVector3Array()
    var normals := PackedVector3Array()
    var indices := PackedInt32Array()
    var height := 0.62
    for blade in range(3):
        var angle := float(blade) * PI / 3.0
        var direction := Vector3(cos(angle), 0.0, sin(angle)) * 0.16
        var start := vertices.size()
        vertices.append(-direction); vertices.append(direction)
        vertices.append(direction + Vector3(0.0, height, 0.0))
        vertices.append(-direction + Vector3(0.0, height * 0.86, 0.0))
        for k in range(4): normals.append(Vector3.UP)
        indices.append_array(PackedInt32Array([start, start+2, start+1, start, start+3, start+2]))
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_INDEX] = indices
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.32, 0.43, 0.17)
    mat.roughness = 1.0
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    mesh.surface_set_material(0, mat)
    return mesh

func _make_rock_mesh() -> ArrayMesh:
    var sphere := SphereMesh.new()
    sphere.radius = 0.2
    sphere.height = 0.28
    sphere.radial_segments = 7
    sphere.rings = 4
    var mesh := ArrayMesh.new()
    var arrays := sphere.get_mesh_arrays()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.38, 0.37, 0.33)
    mat.roughness = 0.96
    mesh.surface_set_material(0, mat)
    return mesh

func _make_camera() -> void:
    camera = Camera3D.new()
    # Frame the hall, front square and outer residential/work lanes together.
    camera.position = Vector3(0, 29, 34)
    camera.rotation_degrees = Vector3(-48, 0, 0)
    camera.current = true
    camera.fov = 55
    camera.far = 260.0
    add_child(camera)

func _make_lighting() -> void:
    var sun := DirectionalLight3D.new()
    sun_light = sun
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
    sun.directional_shadow_max_distance = 75.0
    sun.shadow_bias = 0.06
    sun.rotation_degrees = Vector3(-55, -30, 0)
    sun.light_energy = 0.98
    add_child(sun)
    var env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_material := ShaderMaterial.new()
    sky_material.shader = SKY_SHADER
    sky.sky_material = sky_material
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.72, 0.78, 0.68)
    environment.ambient_light_energy = 0.48
    world_environment = environment
    # Height fog and sky scattering approximate atmospheric perspective on mobile renderers.
    environment.fog_enabled = true
    environment.fog_light_color = Color(0.63, 0.73, 0.82)
    environment.fog_density = 0.0009
    environment.fog_sun_scatter = 0.12
    environment.fog_aerial_perspective = 0.08
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    environment.tonemap_exposure = 0.9
    env.environment = environment
    add_child(env)


func _make_water() -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var sides: Array[Vector2] = []
    for i in range(LAYOUT.RIVER.size()):
        var before: Vector2 = LAYOUT.RIVER[maxi(i - 1, 0)]
        var after: Vector2 = LAYOUT.RIVER[mini(i + 1, LAYOUT.RIVER.size() - 1)]
        sides.append((after - before).normalized().orthogonal() * 4.6)
    for i in range(LAYOUT.RIVER.size() - 1):
        var a: Vector2 = LAYOUT.RIVER[i]
        var b: Vector2 = LAYOUT.RIVER[i + 1]
        var corners := [a + sides[i], b + sides[i + 1], b - sides[i + 1], a - sides[i]]
        for index in [0, 1, 2, 0, 2, 3]:
            var corner: Vector2 = corners[index]
            st.set_normal(Vector3.UP)
            st.set_uv(corner * 0.1)
            st.add_vertex(Vector3(corner.x, LAYOUT.WATER_LEVEL, corner.y))
    var water := MeshInstance3D.new()
    water.name = "AnimatedRiverWater"
    water.mesh = st.commit()
    var material := ShaderMaterial.new()
    material.shader = WATER_SHADER
    water.material_override = material
    add_child(water)

func _make_motion_blur() -> void:
    var layer := CanvasLayer.new()
    layer.name = "MotionBlur"
    layer.layer = 0
    var overlay := ColorRect.new()
    overlay.name = "MotionBlurOverlay"
    overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    motion_blur_material = ShaderMaterial.new()
    motion_blur_material.shader = MOTION_BLUR_SHADER
    motion_blur_material.set_shader_parameter("blur_amount", 0.0)
    overlay.material = motion_blur_material
    overlay.visible = false
    layer.add_child(overlay)
    add_child(layer)
    previous_camera_position = camera.position

func _update_motion_blur(_delta: float) -> void:
    if motion_blur_material == null or camera == null:
        return
    var movement := camera.position - previous_camera_position
    previous_camera_position = camera.position
    var speed := movement.length()
    var overlay := get_node_or_null("MotionBlur/MotionBlurOverlay") as ColorRect
    if overlay != null:
        overlay.visible = speed >= 0.015 and not OS.has_feature("mobile") and quality != null and quality.level == "high"
    if speed < 0.015:
        motion_blur_material.set_shader_parameter("blur_amount", 0.0)
        return
    var direction := Vector2(movement.x, -movement.z).normalized()
    motion_blur_material.set_shader_parameter("blur_direction", direction)
    motion_blur_material.set_shader_parameter("blur_amount", minf(speed * 0.0018, 0.008))

func _make_ui() -> void:
    var layer := CanvasLayer.new()
    ui_layer = layer
    add_child(layer)
    var panel := PanelContainer.new()
    panel.position = Vector2(16, 14)
    panel.custom_minimum_size = Vector2(500, 52)
    layer.add_child(panel)
    hud_label = Label.new()
    hud_label.add_theme_font_size_override("font_size", 17)
    panel.add_child(hud_label)

    build_button = Button.new()
    build_button.name = "BuildButton"
    build_button.text = "Построить"
    build_button.position = Vector2(16, 82)
    build_button.custom_minimum_size = Vector2(220, 46)
    build_button.pressed.connect(_toggle_build_menu)
    layer.add_child(build_button)

    var confirm := ConfirmationDialog.new()
    confirm.title = "Новый мир"
    confirm.dialog_text = "Создать новый мир? Текущая деревня и память жителей будут удалены."
    confirm.ok_button_text = "Создать"
    confirm.cancel_button_text = "Отмена"
    confirm.confirmed.connect(start_new_world)
    layer.add_child(confirm)
    var new_world := Button.new()
    new_world.name = "NewWorldButton"
    new_world.text = "Новый мир"
    new_world.position = Vector2(510, 82)
    new_world.custom_minimum_size = Vector2(150, 46)
    new_world.pressed.connect(confirm.popup_centered)
    layer.add_child(new_world)

    var upgrade := Button.new()
    upgrade.name = "UpgradeButton"
    upgrade.text = "Улучшить"
    upgrade.position = Vector2(670, 82)
    upgrade.custom_minimum_size = Vector2(150, 46)
    upgrade.pressed.connect(begin_upgrade)
    layer.add_child(upgrade)

    build_menu = GridContainer.new()
    build_menu.columns = 2
    build_menu.name = "BuildMenu"
    build_menu.position = Vector2(16, 136)
    build_menu.visible = false
    layer.add_child(build_menu)
    for kind in ECONOMY.KINDS:
        var choice := Button.new()
        choice.name = kind
        choice.text = "%s: %s" % [ECONOMY.KINDS[kind]["title"], ECONOMY.price(kind)]
        choice.custom_minimum_size = Vector2(395, 48)
        choice.pressed.connect(begin_placement.bind(kind))
        build_menu.add_child(choice)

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

    var chat_width := 490.0
    var chat_height := 210.0
    chat_panel = PanelContainer.new()
    chat_panel.visible = false
    chat_panel.position = Vector2(1280.0 - chat_width - 16.0, 154.0)
    chat_panel.custom_minimum_size = Vector2(chat_width, chat_height)
    layer.add_child(chat_panel)
    var chat_box := VBoxContainer.new()
    chat_panel.add_child(chat_box)
    var close_chat := Button.new()
    close_chat.text = "Разговор  ✕"
    close_chat.custom_minimum_size = Vector2(0, 44)
    close_chat.pressed.connect(deselect)
    chat_box.add_child(close_chat)
    chat_log = Label.new()
    chat_log.text = "Выбери NPC и начни разговор."
    chat_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    chat_log.custom_minimum_size = Vector2(maxf(220.0, chat_width - 30.0), maxf(70.0, chat_height - 90.0))
    chat_box.add_child(chat_log)
    chat_input = LineEdit.new()
    chat_input.placeholder_text = "Напиши NPC..."
    chat_input.text_submitted.connect(_on_send_chat)
    chat_box.add_child(chat_input)
    var send_button := Button.new()
    send_button.text = "Отправить"
    send_button.pressed.connect(_on_send_chat)
    chat_box.add_child(send_button)

func _on_send_chat(_submitted_text: String = "") -> void:
    if selected_unit == null or not is_instance_valid(selected_unit):
        chat_log.text = "Сначала выбери NPC на карте."
        return
    var player_message := chat_input.text.strip_edges()
    if player_message.is_empty():
        return
    var npc_response: String = selected_unit.brain.respond_to_player(player_message)
    chat_log.text = "Ты: %s\nNPC: %s" % [player_message, npc_response]
    selected_unit.brain.observe_gameplay("player_dialogue", "responded", 0.15, "dialogue_complete")
    chat_input.clear()


# Layout slot -> authored house model. Their fronts face +Z and are turned to the street.
# The hall, inn-side stable, farm house and granary stay procedural.
const HERO_HOUSES := {
    0: "cottage", 1: "cottage", 2: "smithy", 3: "townhouse",
    5: "townhouse", 6: "merchant", 7: "lodge", 8: "lodge",
}
const STARTER_BUILDING_NAMES := [
    "Thatched Cottage", "Stone Cottage", "Blacksmith Forge", "Timber House",
    "Village Hall", "Market Hall", "Merchant House", "Village Inn",
    "Longhouse", "Stable", "Vegetable Farm", "Granary"
]

func _populate_starting_village() -> void:
    # Deterministic starter settlement: buildings are real gameplay nodes with collision,
    # terrain-matched catalog entries, and no deduction from the player's starting resources.
    # Organic village plan: the Village Hall is the anchor, with an open square
    # in front, homes in small clusters, and noisy workshops on the outer edge.
    # Keep specialist indices 0, 2, 5, 6 and 7 aligned with HERO_HOUSES/model_id.
    # Index 4 intentionally stays procedural so it uses the larger hall profile.
    var layout: Array[Vector3] = []
    for plot in LAYOUT.PLOTS:
        layout.append(Vector3(plot.x, 0.0, plot.y))
    for index in range(layout.size()):
        var spot: Vector3 = layout[index]
        var terrain := _terrain_at(spot)
        var suitable: Array = []
        for entry in BUILDING_CATALOG:
            if str(entry["terrain"]) == terrain:
                suitable.append(entry)
        if suitable.is_empty():
            suitable = BUILDING_CATALOG
        var entry: Dictionary = suitable[index % suitable.size()]
        var rarity: Dictionary = RARITIES[index % RARITIES.size()]
        var building = BUILDING_SCRIPT.new()
        building.building_name = STARTER_BUILDING_NAMES[index]
        building.terrain_type = terrain
        building.rarity = str(rarity["name"])
        building.rarity_color = rarity["color"]
        building.special_trait = TRAITS[(index * 7) % TRAITS.size()]
        building.roof_variant = index % ROOF_NAMES.size()
        building.variant_seed = 20261230 + index
        building.position = Vector3(spot.x, _height_at(spot.x, spot.z), spot.z)
        building.rotation.y = LAYOUT.facing(index)
        if not HERO_HOUSES.has(index): # model_id is only known after add_child
            building.rotation.y += PI # the procedural kit has its front on -Z
        building.scale = Vector3.ONE * 1.08
        if HERO_HOUSES.has(index):
            building.model_id = HERO_HOUSES[index]
        add_child(building)
        if building.model_id.is_empty() and DisplayServer.get_name() != "headless":
            building.bake_static()
        buildings.append(building)
    if hint_label != null:
        hint_label.text = "Starter village ready • 12 buildings • 5 residents"


func _make_village_roads() -> void:
    # A small cobbled market square sits directly in front of the hall entrance.
    # Dirt lanes branch organically from the square to the residential and work plots.
    var road_root := Node3D.new()
    road_root.name = "VillageRoadNetwork"
    add_child(road_root)

    var cobble := _road_material(Color(0.47, 0.44, 0.38), true)
    var dirt := _road_material(Color(0.45, 0.33, 0.21), false)

    var plaza_st := SurfaceTool.new()
    plaza_st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var area: Rect2 = LAYOUT.PLAZA
    for z in range(int(area.size.y)):
        for x in range(int(area.size.x)):
            var corner := area.position + Vector2(x, z)
            _road_quad(plaza_st, corner, corner + Vector2(1, 0), corner + Vector2(1, 1), corner + Vector2(0, 1), 0.05)
    var plaza := MeshInstance3D.new()
    plaza.name = "CentralMarketSquare"
    plaza.mesh = plaza_st.commit()
    plaza.material_override = cobble
    road_root.add_child(plaza)

    var lift := 0.055
    for road in LAYOUT.ROADS:
        lift = 0.055 + fposmod(lift - 0.055 + 0.004, 0.028) # crossings never flicker
        _make_road_strip(road_root, road[0], PackedVector2Array(road[3]), road[1], cobble if road[2] else dirt, lift)


func _road_material(color: Color, stones: bool) -> StandardMaterial3D:
    var noise := FastNoiseLite.new()
    noise.seed = 5 if stones else 9
    if stones:
        noise.noise_type = FastNoiseLite.TYPE_CELLULAR
        noise.frequency = 0.09
        noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
    else:
        noise.frequency = 0.035
    var image := noise.get_seamless_image(128, 128)
    image.convert(Image.FORMAT_RGB8)
    for y in range(128):
        for x in range(128):
            var value := image.get_pixel(x, y).r
            var shade := clampf(0.5 + value * 1.6, 0.55, 1.08) if stones else 0.8 + value * 0.35
            image.set_pixel(x, y, Color(shade, shade, shade))
    image.generate_mipmaps()
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.albedo_texture = ImageTexture.create_from_image(image)
    material.uv1_scale = Vector3(0.45, 0.45, 1.0)
    material.roughness = 1.0
    material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
    return material

# a, b, c, d run clockwise seen from above.
func _road_quad(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, d: Vector2, lift: float) -> void:
    for p in [a, b, c, a, c, d]:
        st.set_normal(Vector3.UP)
        st.set_uv(p)
        st.add_vertex(Vector3(p.x, terrain.surface(p.x, p.y) + lift, p.y))

# Streets are cut into short pieces so they hug the ground, with softly uneven edges.
func _make_road_strip(parent: Node3D, road_name: String, points: PackedVector2Array, width: float, material: Material, lift: float) -> void:
    if points.size() < 2:
        return
    var line: Array[Vector2] = []
    for i in range(points.size() - 1):
        var steps := maxi(1, int(ceil(points[i].distance_to(points[i + 1]) / 0.8)))
        for k in range(steps):
            line.append(points[i].lerp(points[i + 1], float(k) / steps))
    line.append(points[points.size() - 1])
    var rows: Array = []
    for i in range(line.size()):
        var direction := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
        var side := Vector2(-direction.y, direction.x)
        var row: Array[Vector2] = []
        for k in range(4):
            var offset := (k / 3.0 - 0.5) * width
            if k == 0 or k == 3:
                offset *= 1.0 + 0.09 * sin(i * 1.7 + k) + 0.05 * sin(i * 0.53)
            row.append(line[i] - side * offset)
        rows.append(row)
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in range(rows.size() - 1):
        for k in range(3):
            var a: Vector2 = rows[i][k]
            var b: Vector2 = rows[i + 1][k]
            var c: Vector2 = rows[i + 1][k + 1]
            var d: Vector2 = rows[i][k + 1]
            # Keep the face upwards whichever way the street runs.
            if (b - a).cross(c - a) > 0.0:
                _road_quad(st, a, b, c, d, lift)
            else:
                _road_quad(st, a, d, c, b, lift)
    var mesh := MeshInstance3D.new()
    mesh.name = road_name
    mesh.mesh = st.commit()
    mesh.material_override = material
    mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(mesh)


func apply_quality(preset: Dictionary) -> void:
    sun_light.shadow_enabled = preset["shadows"]
    # The Compatibility renderer blends a shadowed sun in a brighter separate
    # pass, so unshadowed presets need more light to look the same.
    sun_light.light_energy = 0.98 if preset["shadows"] else 2.15
    world_environment.ambient_light_energy = 0.48 if preset["shadows"] else 0.98
    house_detail_distance = preset["house_detail"]
    vegetation.set_quality(preset["density"], preset["range"], preset["shadows"])
    for instance in [grass_multimesh_instance, rock_multimesh_instance]:
        instance.multimesh.visible_instance_count = int(instance.multimesh.instance_count * float(preset["density"]))
    _update_house_detail()
    if expedition != null:
        expedition.set_quality(quality.level)

func _update_house_detail() -> void:
    for building in buildings:
        if is_instance_valid(building) and building.has_interior:
            building.update_detail(camera.global_position, house_detail_distance)

# The 100 km world around the village, walked in the same scene.
func research_region() -> String:
    if expedition_progress.researched.has("ashen"):
        return "Пепельные земли уже изучены"
    var short: String = ECONOMY.shortfall(_stock(), EXPEDITION_PROGRESS.RESEARCH_COST)
    if not short.is_empty():
        return "Не хватает: " + short
    _pay(EXPEDITION_PROGRESS.RESEARCH_COST)
    expedition_progress.researched.append("ashen")
    expedition_progress.save_state()
    _update_hud()
    return "Пепельные земли изучены: арена открыта"

func start_expedition() -> void:
    if expedition != null:
        return
    _save_world_state(true)
    expedition = EXPEDITION.new()
    expedition.progress = expedition_progress
    expedition.world_seed = LAYOUT.SEED
    expedition.soldiers = military.soldiers().size()
    expedition.difficulty = empire_difficulty()
    expedition.quality = quality.level
    expedition.village = self
    expedition.left.connect(end_expedition)
    hidden_layers = find_children("*", "CanvasLayer", true, false).filter(func(layer): return layer.visible)
    for layer in hidden_layers:
        layer.visible = false
    # The same world, seen from the ground: the village stays where it is.
    sun_light.visible = false # the traveller's sun lights both
    get_parent().add_child(expedition)

# Far from home the village is neither drawn nor simulated.
func set_awake(awake: bool) -> void:
    if visible == awake:
        return
    visible = awake
    process_mode = Node.PROCESS_MODE_INHERIT if awake else Node.PROCESS_MODE_DISABLED

func end_expedition() -> void:
    if expedition == null:
        return
    expedition.queue_free()
    expedition = null
    set_awake(true)
    sun_light.visible = true
    for layer in hidden_layers:
        layer.visible = true
    camera.current = true
    _collect_expedition_rewards()

func _collect_expedition_rewards() -> void:
    var owed: Dictionary = expedition_progress.owed
    if owed.is_empty():
        return
    gold += int(owed.get("gold", 0))
    wood += int(owed.get("wood", 0))
    food += int(owed.get("food", 0))
    stone += int(owed.get("stone", 0))
    expedition_progress.owed = {}
    _save_world_state(true)
    expedition_progress.save_state()
    _update_hud()
    hint_label.text = "Добыча из похода доставлена в деревню"

# A stronger empire meets a stronger Ash Lord, within fixed limits.
func empire_difficulty() -> float:
    return clampf(0.85 + buildings.size() * 0.006 + military.soldiers().size() * 0.012 + expedition_progress.victories * 0.08, 0.85, 1.5)

func _start_strategy() -> void:
    realm.setup(LAYOUT.SEED)
    realm.import_state(saved_strategy.get("realm", {}))
    research.import_state(saved_strategy.get("research", {}))
    military = MILITARY.new()
    military.name = "Military"
    military.world = self
    add_child(military)
    military.import_state(saved_strategy.get("military", {}))
    command_ui.setup(self, ui_layer)
    cardinal.setup(self)
    cardinal.import_state(saved_strategy.get("cardinal", {}))

func _doorstep(index: int) -> Vector3:
    var point: Vector2 = LAYOUT.front_of(index, 3.8)
    return Vector3(point.x, 0.0, point.y)

# The nearest open ground to a wished-for spot: not in a house, river or field.
func _open_spot(wanted: Vector2) -> Vector3:
    for ring in range(0, 24):
        for step in range(maxi(1, ring * 6)):
            var p := wanted + Vector2.from_angle(TAU * step / maxf(1.0, ring * 6.0)) * ring * 1.2
            var free: bool = LAYOUT.river_distance(p) > 6.0
            for plot in LAYOUT.PLOTS:
                free = free and p.distance_to(plot) > 4.6
            if free:
                return Vector3(p.x, 0.0, p.y)
    return Vector3(0.0, 0.0, 8.0)

# In generated worlds the daily destinations follow the new plan.
func _generated_poi_positions() -> Dictionary:
    var side: float = LAYOUT.FOREST_SIDE
    var garden: Vector2 = LAYOUT.FIELDS[0].get_center() if not LAYOUT.FIELDS.is_empty() else Vector2(-18, 32)
    return {
        "home_mother": _doorstep(0), "home_child": _open_spot(LAYOUT.front_of(0, 4.6) + Vector2(1.2, 0)),
        "home_father": _doorstep(1), "home_commander": _doorstep(9), "home_knight": _doorstep(3),
        "work_garden": _open_spot(garden), "work_woodyard": _open_spot(Vector2(side * 27.0, 14.0)),
        "work_schoolyard": _open_spot(Vector2(-5, 8)), "work_watchtower": _open_spot(Vector2(-side * 27.0, 22.0)),
        "work_training_yard": _open_spot(Vector2(-side * 27.0, 32.0)), "meal_hall": _open_spot(Vector2(5, 14)),
        "village_square": Vector3(0, 0, 8), "family_shelter": _open_spot(Vector2(side * 22.0, -6.0)),
    }

func _create_village_pois() -> void:
    # Named, persistent navigation destinations used by the residents' daily schedules.
    var specs := {
        "home_mother": {"position": Vector3(-11.5, 0.0, -4.5), "kind": "home"},
        "home_father": {"position": _doorstep(1), "kind": "home"},
        "home_child": {"position": Vector3(-10.0, 0.0, -4.0), "kind": "home"},
        "home_commander": {"position": _doorstep(9), "kind": "home"},
        "home_knight": {"position": _doorstep(3), "kind": "home"},
        "work_garden": {"position": Vector3(-18.0, 0.0, 32.0), "kind": "work"},
        "work_woodyard": {"position": Vector3(-23.0, 0.0, 12.0), "kind": "work"},
        "work_schoolyard": {"position": Vector3(-5.0, 0.0, 8.0), "kind": "work"},
        "work_watchtower": {"position": Vector3(23.0, 0.0, 22.0), "kind": "work"},
        "work_training_yard": {"position": Vector3(23.0, 0.0, 30.0), "kind": "work"},
        "meal_hall": {"position": Vector3(5.0, 0.0, 14.0), "kind": "meal"},
        "village_square": {"position": Vector3(0.0, 0.0, 8.0), "kind": "social"},
        "family_shelter": {"position": Vector3(-20.0, 0.0, -8.0), "kind": "shelter"}
    }
    if LAYOUT.SEED != 0:
        var moved := _generated_poi_positions()
        for poi_id in moved:
            specs[poi_id]["position"] = moved[poi_id]
    for poi_id in specs:
        var spec: Dictionary = specs[poi_id]
        var marker := Marker3D.new()
        marker.name = "POI_" + str(poi_id)
        var point: Vector3 = spec["position"]
        marker.position = Vector3(point.x, _height_at(point.x, point.z) + 0.12, point.z)
        marker.set_meta("poi_id", str(poi_id))
        marker.set_meta("poi_kind", str(spec["kind"]))
        marker.add_to_group("village_poi")
        var visual := MeshInstance3D.new()
        var sphere := SphereMesh.new()
        sphere.radius = 0.22
        sphere.height = 0.44
        visual.mesh = sphere
        var material := StandardMaterial3D.new()
        material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        material.albedo_color = Color(0.25, 0.9, 0.45) if str(spec["kind"]) == "work" else (Color(0.95, 0.75, 0.2) if str(spec["kind"]) == "meal" else Color(0.3, 0.7, 1.0))
        visual.material_override = material
        visual.visible = false # planning marker, not part of the scenery
        marker.add_child(visual)
        add_child(marker)
        village_pois[str(poi_id)] = marker


func perform_npc_activity(npc: Node, action: String) -> void:
    if npc == null or not is_instance_valid(npc):
        return
    var brain: Variant = npc.get("brain")
    match action:
        "tend_crops":
            food += 1
            if brain != null: brain.record_experience("farm_work", {"food_produced": 1})
        "gather_and_cut_wood":
            wood += 1
            if brain != null: brain.record_experience("wood_work", {"wood_produced": 1})
        "quarry_stone":
            stone += 1
            if brain != null: brain.record_experience("quarry_work", {"stone_produced": 1})
        "trade_goods":
            gold += 1
            if brain != null: brain.record_experience("trade_work", {"gold_earned": 1})
        "study_and_play":
            if brain != null: brain.record_experience("learning_and_play", {"location": "schoolyard"})
        "patrol_and_command":
            if brain != null:
                brain.set_morale(minf(1.0, float(brain.morale) + 0.01))
                brain.record_experience("patrol_shift", {"location": "watchtower"})
        "train_and_guard":
            if brain != null: brain.record_experience("training_shift", {"location": "training_yard"})
        "eat_breakfast", "eat_lunch", "eat_dinner", "visit_inn":
            if brain != null:
                brain.set_morale(minf(1.0, float(brain.morale) + 0.025))
                brain.satisfy_need("hunger", 0.45 if action != "visit_inn" else 0.28)
                brain.remember("meal_taken", {"meal": action, "day_minute": int(village_time_minutes)})
        "sleep":
            if brain != null: brain.set_morale(minf(1.0, float(brain.morale) + 0.035))
        "talk_and_rest", "spend_time_at_home":
            if brain != null:
                brain.trust = minf(1.0, float(brain.trust) + 0.005)
                brain.remember("social_time", {"activity": action})
        "wash_and_prepare":
            if brain != null: brain.remember("morning_routine", {"day_minute": int(village_time_minutes)})
        "socialize", "talk_to_residents":
            if brain != null:
                brain.trust = minf(1.0, float(brain.trust) + 0.01)
                brain.satisfy_need("social", 0.16)
                brain.remember("spontaneous_social", {"action": action, "day_minute": int(village_time_minutes)})
        "relax", "rest_at_home":
            if brain != null:
                brain.set_morale(minf(1.0, float(brain.morale) + 0.02))
                brain.satisfy_need("energy", 0.18)
                brain.satisfy_need("stress", 0.12)
                brain.remember("spontaneous_rest", {"action": action})
        "visit_inn":
            if brain != null: brain.remember("visited_inn", {"day_minute": int(village_time_minutes)})
        "help_garden":
            food += 1
            if brain != null: brain.record_experience("voluntary_help", {"task": "garden"})
        "visit_schoolyard", "watch_training", "observe_training", "check_watch", "practice_optional", "play":
            if brain != null:
                brain.satisfy_need("curiosity", 0.2)
                brain.record_experience("optional_activity", {"action": action})
        "wander":
            if brain != null: brain.satisfy_need("curiosity", 0.08)
    _update_hud()

func get_village_poi_position(poi_id: String) -> Vector3:
    var marker: Node3D = village_pois.get(poi_id)
    return marker.global_position if marker != null and is_instance_valid(marker) else Vector3.ZERO

func get_village_schedule_time() -> Dictionary:
    var total_minutes := int(floor(village_time_minutes)) % (24 * 60)
    return {"hour": total_minutes / 60, "minute": total_minutes % 60, "total_minutes": total_minutes}

func get_npc_schedule(npc: Node) -> Dictionary:
    var clock := get_village_schedule_time()
    var hour := int(clock["hour"])
    var minute := int(clock["minute"])
    var role := str(npc.get("npc_role"))
    var npc_id := str(npc.get("npc_id"))
    var home_by_id := {
        "family_parent_a": "home_mother",
        "family_parent_b": "home_father",
        "family_child": "home_child",
        "commander_01": "home_commander",
        "knight_01": "home_knight"
    }
    var home := str(npc.get_meta("home_poi", home_by_id.get(npc_id, "village_square")))
    var work := "work_schoolyard"
    var work_action := "study_and_play"
    if npc.has_meta("work_poi"):
        work = str(npc.get_meta("work_poi"))
        work_action = str(npc.get_meta("work_action"))
    elif npc_id == "family_parent_a":
        work = "work_garden"
        work_action = "tend_crops"
    elif npc_id == "family_parent_b":
        work = "work_woodyard"
        work_action = "gather_and_cut_wood"
    elif npc_id == "commander_01":
        work = "work_watchtower"
        work_action = "patrol_and_command"
    elif npc_id == "knight_01":
        work = "work_training_yard"
        work_action = "train_and_guard"

    # Only essential obligations are fixed. All other hours are autonomous free time.
    var activity := "free_roam"
    var action := "choose_freely"
    var poi_id := ""
    var mandatory := false
    if military != null and military.raid_active and role == "village_family":
        activity = "shelter"
        action = "take_shelter"
        poi_id = "family_shelter"
        mandatory = true
    elif hour >= 22 or hour < 5:
        activity = "sleep"
        action = "sleep"
        poi_id = home
        mandatory = true
    elif hour >= 6 and hour < 7:
        activity = "breakfast"
        action = "eat_breakfast"
        poi_id = "meal_hall"
        mandatory = true
    elif hour >= 12 and hour < 13:
        activity = "lunch"
        action = "eat_lunch"
        poi_id = "meal_hall"
        mandatory = true
    elif hour >= 19 and hour < 20:
        activity = "dinner"
        action = "eat_dinner"
        poi_id = "meal_hall"
        mandatory = true
    elif (hour >= 8 and hour < 12) or (hour >= 13 and hour < 17):
        activity = "work"
        action = work_action
        poi_id = work
        mandatory = true

    return {
        "npc_id": npc_id,
        "role": role,
        "hour": hour,
        "minute": minute,
        "activity": activity,
        "action": action,
        "poi_id": poi_id,
        "mandatory": mandatory,
        "target": get_village_poi_position(poi_id) if mandatory else Vector3.ZERO
    }

func get_npc_autonomous_goal(npc: Node) -> Dictionary:
    var npc_id := str(npc.get("npc_id"))
    var role := str(npc.get("npc_role"))
    var home_by_id := {
        "family_parent_a": "home_mother",
        "family_parent_b": "home_father",
        "family_child": "home_child",
        "commander_01": "home_commander",
        "knight_01": "home_knight"
    }
    var home := str(npc.get_meta("home_poi", home_by_id.get(npc_id, "village_square")))
    var choices: Array[Dictionary] = []
    if role == "village_family":
        choices = [
            {"poi_id":"meal_hall","action":"visit_inn","need":"hunger"},
            {"poi_id":home,"action":"rest_at_home","need":"energy"},
            {"poi_id":"family_shelter","action":"relax","need":"calm"},
            {"poi_id":"village_square","action":"socialize","need":"social"},
            {"poi_id":str(npc.get_meta("work_poi", "work_garden")),"action":"help_garden","need":"duty"},
            {"poi_id":"work_schoolyard","action":"visit_schoolyard","need":"curiosity"},
            {"poi_id":"work_training_yard","action":"watch_training","need":"curiosity"}
        ]
        if npc_id == "family_child":
            choices.append({"poi_id":"family_shelter","action":"play","need":"curiosity","personality_bonus":0.12})
    elif role == "elite_commander":
        choices = [
            {"poi_id":home,"action":"rest_at_home","need":"energy"},
            {"poi_id":"meal_hall","action":"visit_inn","need":"hunger"},
            {"poi_id":"village_square","action":"talk_to_residents","need":"social"},
            {"poi_id":"work_watchtower","action":"check_watch","need":"duty"},
            {"poi_id":"work_training_yard","action":"observe_training","need":"curiosity"}
        ]
    else:
        choices = [
            {"poi_id":home,"action":"rest_at_home","need":"energy"},
            {"poi_id":"meal_hall","action":"visit_inn","need":"hunger"},
            {"poi_id":"village_square","action":"socialize","need":"social"},
            {"poi_id":"work_training_yard","action":"practice_optional","need":"duty"},
            {"poi_id":"work_watchtower","action":"check_watch","need":"curiosity"}
        ]
    var brain: Variant = npc.get("brain")
    var selected: Dictionary = brain.choose_autonomous_candidate(choices) if brain != null and brain.has_method("choose_autonomous_candidate") else choices[rng.randi_range(0, choices.size() - 1)]
    var selected_poi := str(selected.get("poi_id", "village_square"))
    return {
        "activity":"free_roam",
        "action":str(selected.get("action", "wander")),
        "poi_id":selected_poi,
        "need":str(selected.get("need", "")),
        "target":get_village_poi_position(selected_poi),
        "mandatory":false
    }

func _advance_dialogue_queue(delta: float) -> void:
    if dialogue_queue.is_empty():
        return
    # Process one queued line at a time so a long frame cannot reorder turns.
    var entry: Dictionary = dialogue_queue[0]
    entry["remaining"] = float(entry.get("remaining", 0.0)) - delta
    if float(entry["remaining"]) <= 0.0:
        var speaker: Node = entry.get("npc") as Node
        if speaker != null and is_instance_valid(speaker) and speaker.has_method("show_dialogue_line"):
            speaker.call("show_dialogue_line", str(entry.get("line", "")))
        dialogue_queue.pop_front()
        var conversation_id := str(entry.get("conversation_id", ""))
        if not conversation_id.is_empty():
            var conversation_still_queued := false
            for pending in dialogue_queue:
                if str(pending.get("conversation_id", "")) == conversation_id:
                    conversation_still_queued = true
                    break
            if not conversation_still_queued:
                var participant_a_id := str(entry.get("participant_a", ""))
                var participant_b_id := str(entry.get("participant_b", ""))
                active_dialogue_npcs.erase(participant_a_id)
                active_dialogue_npcs.erase(participant_b_id)
                # Release the physical pause at the exact final turn, even if frame timing drifted.
                for resident in units:
                    if resident == null or not is_instance_valid(resident):
                        continue
                    var resident_id := str(resident.get("npc_id"))
                    if resident_id == participant_a_id or resident_id == participant_b_id:
                        if resident.has_method("end_conversation_pause"):
                            resident.call("end_conversation_pause")
    else:
        dialogue_queue[0] = entry

func is_npc_in_active_dialogue(npc: Node) -> bool:
    if npc == null or not is_instance_valid(npc):
        return false
    return active_dialogue_npcs.has(str(npc.get("npc_id")))

func resolve_npc_social_encounter(npc: Node) -> void:
    if npc == null or not is_instance_valid(npc):
        return
    var a: Variant = npc.get("brain")
    # Do not pull residents away from a scheduled or urgent destination to make small talk.
    if bool(npc.get("has_destination")):
        return
    if a == null or not a.can_start_social_encounter() or is_npc_in_active_dialogue(npc):
        return
    var nearest: Node = null
    var nearest_distance := 3.2
    for other in units:
        if other == npc or not is_instance_valid(other):
            continue
        var other_brain: Variant = other.get("brain")
        if bool(other.get("has_destination")):
            continue
        if other_brain == null or not other_brain.can_start_social_encounter() or is_npc_in_active_dialogue(other):
            continue
        # Conversations happen only when both residents are physically together.
        var distance: float = npc.global_position.distance_to(other.global_position)
        if distance < nearest_distance:
            nearest = other
            nearest_distance = distance
    if nearest == null:
        return
    var b: Variant = nearest.get("brain")
    if b == null:
        return
    var context := get_village_context()
    context["poi_id"] = get_npc_conversation_poi(npc as Node3D, nearest as Node3D)
    context["speaker_activity"] = str(npc.get("current_activity_action"))
    context["listener_activity"] = str(nearest.get("current_activity_action"))
    var exchange: Dictionary = npc_conversation.create_exchange(npc, nearest, context)
    if exchange.is_empty():
        return
    a.mark_social_encounter()
    b.mark_social_encounter()
    if npc.has_method("face_towards"):
        npc.call("face_towards", nearest.global_position)
    if nearest.has_method("face_towards"):
        nearest.call("face_towards", npc.global_position)
    var other_id := str(nearest.get("npc_id"))
    var self_id := str(npc.get("npc_id"))
    var relationship: float = float(a.get_relationship(other_id))
    var tense := bool(exchange.get("tense", false)) or (float(a.stress) > 0.62 and float(b.stress) > 0.62 and relationship < 0.15)
    var conversation_tone := "tense" if tense else str(exchange.get("tone", "neutral"))
    if tense:
        a.update_relationship(other_id, -0.025)
        b.update_relationship(self_id, -0.025)
        a.stress = minf(1.0, float(a.stress) + 0.035)
        b.stress = minf(1.0, float(b.stress) + 0.035)
        a.remember("disagreement", {"with": other_id, "topic": str(exchange.get("topic", "разговор")), "reason": "stress_and_relationship_tension"})
        b.remember("disagreement", {"with": self_id, "topic": str(exchange.get("topic", "разговор")), "reason": "stress_and_relationship_tension"})
    else:
        var tone := str(exchange.get("tone", "neutral"))
        var positive_delta := 0.012 if tone in ["warm", "playful"] else (0.006 if tone == "neutral" else 0.002)
        if relationship < -0.25:
            positive_delta *= 0.5
        a.update_relationship(other_id, positive_delta)
        b.update_relationship(self_id, positive_delta)
        var social_gain := 0.10 if tone in ["warm", "playful"] else (0.06 if tone == "neutral" else 0.025)
        a.satisfy_need("social", social_gain)
        b.satisfy_need("social", social_gain * 0.8)
    var topic := str(exchange.get("topic", "разговор"))
    var event_name := str(exchange.get("event", "daily_routine"))
    a.remember("npc_dialogue", {"with": other_id, "topic": topic, "line": str(exchange.get("speaker_line", "")), "event": event_name, "tense": tense, "intent": str(exchange.get("intent", "observation")), "tone": conversation_tone, "memory_reference": str(exchange.get("memory_reference", ""))})
    b.remember("npc_dialogue", {"with": self_id, "topic": topic, "line": str(exchange.get("listener_line", "")), "event": event_name, "tense": tense, "intent": str(exchange.get("intent", "observation")), "tone": conversation_tone, "memory_reference": str(exchange.get("memory_reference", ""))})
    var turns_for_memory: Array = exchange.get("turns", [])
    for turn_index in range(2, turns_for_memory.size()):
        var memory_turn: Dictionary = turns_for_memory[turn_index]
        var memory_brain: Variant = a if int(memory_turn.get("participant", 0)) == 0 else b
        var memory_other_id := other_id if int(memory_turn.get("participant", 0)) == 0 else self_id
        memory_brain.remember("npc_dialogue", {"with": memory_other_id, "topic": topic, "line": str(memory_turn.get("line", "")), "event": event_name, "tense": tense, "intent": str(exchange.get("intent", "observation")), "tone": conversation_tone})
    var turns: Array = exchange.get("turns", [])
    if turns.is_empty():
        turns = [{"participant": 0, "line": str(exchange.get("speaker_line", ""))}, {"participant": 1, "line": str(exchange.get("listener_line", ""))}]
    var turn_delay := float(exchange.get("duration", 1.9))
    var pause_duration := turn_delay * float(maxi(1, turns.size() - 1)) + 0.25
    # Account for other pairs already waiting in the global turn queue.
    for pending_line in dialogue_queue:
        pause_duration += maxf(0.0, float(pending_line.get("remaining", 0.0)))
    if npc.has_method("pause_for_conversation"):
        npc.call("pause_for_conversation", pause_duration)
    if nearest.has_method("pause_for_conversation"):
        nearest.call("pause_for_conversation", pause_duration)
    var conversation_ids := [self_id, other_id]
    conversation_ids.sort()
    var conversation_id := str(conversation_ids[0]) + "|" + str(conversation_ids[1])
    if turns.size() > 1:
        active_dialogue_npcs[self_id] = conversation_id
        active_dialogue_npcs[other_id] = conversation_id
    for turn_index in range(1, turns.size()):
        var turn: Dictionary = turns[turn_index]
        var participant := npc if int(turn.get("participant", 0)) == 0 else nearest
        dialogue_queue.append({
            "npc": participant,
            "line": str(turn.get("line", "")),
            "remaining": turn_delay,
            "conversation_id": conversation_id,
            "participant_a": self_id,
            "participant_b": other_id
        })
    if npc.has_method("show_dialogue_line") and not turns.is_empty():
        npc.call("show_dialogue_line", str(turns[0].get("line", "")))
    a.save_memory()
    b.save_memory()

func _start_point(authored: Vector2, generated: Vector2) -> Vector3:
    var p := authored if LAYOUT.SEED == 0 else generated
    return Vector3(p.x, _height_at(p.x, p.y), p.y)

# A saved world keeps its seed; a brand new game gets a new one. Automated
# runs use the hand-drawn village unless NEXORA_SEED says otherwise.
func _choose_world_seed() -> int:
    var forced := OS.get_environment("NEXORA_SEED")
    if forced.is_valid_int():
        return forced.to_int()
    var saved := SAVE_CODEC.load(WORLD_SAVE_ID, WORLD_SAVE_ROLE)
    if not saved.is_empty():
        return int(saved.get("world_seed", 0))
    var arguments := OS.get_cmdline_args()
    if arguments.has("-s") or arguments.has("--script"):
        return 0
    return _new_seed()

func _new_seed() -> int:
    var random := RandomNumberGenerator.new()
    random.randomize()
    return random.randi_range(1, 2000000000)

# Forgets the current world, its residents' memories and starts another one.
func start_new_world(world_seed: int = -1, reload: bool = true) -> void:
    var directory := DirAccess.open(SAVE_CODEC.SAVE_DIR)
    if directory != null:
        for file in directory.get_files():
            directory.remove(file)
    SAVE_CODEC.save(WORLD_SAVE_ID, WORLD_SAVE_ROLE, {"world_seed": world_seed if world_seed >= 0 else _new_seed()})
    world_reset_pending = true
    if reload:
        get_tree().reload_current_scene()

func _spawn_starting_units() -> void:
    var commander := NPC_FACTORY.spawn(self, {
        "role": "elite_commander",
        "npc_id": "commander_01",
        "position": _start_point(Vector2(-1.5, -4.0), Vector2(-1.5, 6.0))
    })
    if commander == null:
        push_error("Could not create starter commander.")
        return
    units.append(commander)

    var knight := NPC_FACTORY.spawn(self, {
        "role": "common_knight",
        "npc_id": "knight_01",
        "position": _start_point(Vector2(1.5, -4.0), Vector2(1.5, 6.0)),
        "leader": commander
    })
    if knight == null:
        push_error("Could not create starter knight.")
        return
    units.append(knight)

    var family_spawns := [
        {"id": "family_parent_a", "kinship_role": "mother", "position": Vector3(-7.0, 0.0, -3.5)},
        {"id": "family_parent_b", "kinship_role": "father", "position": Vector3(-8.5, 0.0, -3.0)},
        {"id": "family_child", "kinship_role": "child", "position": Vector3(-5.5, 0.0, -4.5)}
    ]
    for member in family_spawns:
        var spawn: Vector3 = member["position"]
        if LAYOUT.SEED != 0:
            spawn = Vector3(float(family_spawns.find(member)) * 1.6 - 1.6, 0.0, 10.6)
        var villager := NPC_FACTORY.spawn(self, {
            "role": "village_family",
            "npc_id": str(member["id"]),
            "position": Vector3(spawn.x, _height_at(spawn.x, spawn.z), spawn.z),
            "family_role": str(member["kinship_role"])
        })
        if villager == null:
            push_error("Could not create starter villager: " + str(member["id"]))
            continue
        var home := get_village_poi_position("home_mother")
        villager.set("family_home_position", home if LAYOUT.SEED != 0 else Vector3(-11.5, _height_at(-11.5, -4.5), -4.5))
        units.append(villager)

func _unhandled_input(event: InputEvent) -> void:
    if expedition != null:
        return # the hero is being steered, not the village
    # Touches arrive as touch events; skip the mouse events Godot emulates from them.
    if event is InputEventMouse and event.device == -1:
        return
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
            _select_or_move(event.position)
        elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
            _move_selected(event.position)
    elif event is InputEventScreenTouch:
        _handle_touch(event)
    elif event is InputEventScreenDrag:
        _handle_drag(event)
    elif event is InputEventKey and event.pressed:
        var move := Vector3.ZERO
        if event.keycode == KEY_W: move.z -= 1
        if event.keycode == KEY_S: move.z += 1
        if event.keycode == KEY_A: move.x -= 1
        if event.keycode == KEY_D: move.x += 1
        camera.position += move * 1.2

# A tap selects or orders, one finger drags the map, two fingers zoom.
func _handle_touch(event: InputEventScreenTouch) -> void:
    if event.pressed:
        feel.touched()
        if touches.is_empty():
            touch_travel = 0.0
            touch_is_gesture = false
        else:
            touch_is_gesture = true
        touches[event.index] = event.position
    elif touches.erase(event.index):
        if touches.is_empty() and not touch_is_gesture and not event.canceled:
            _select_or_move(event.position)
        elif touches.is_empty() and not event.canceled:
            feel.released()

func _handle_drag(event: InputEventScreenDrag) -> void:
    if not touches.has(event.index):
        return
    var previous: Vector2 = touches[event.index]
    touches[event.index] = event.position
    if touches.size() == 1:
        touch_travel += previous.distance_to(event.position)
        if touch_travel < TAP_SLOP:
            return
        touch_is_gesture = true
        var shift := _ground_under(previous) - _ground_under(event.position)
        camera.position.x = clampf(camera.position.x + shift.x, -105.0, 105.0)
        camera.position.z = clampf(camera.position.z + shift.z, -95.0, 130.0)
        feel.dragged(shift)
    elif touches.size() == 2:
        for index in touches:
            if index != event.index:
                var other: Vector2 = touches[index]
                var spread := event.position.distance_to(other) - previous.distance_to(other)
                var target := camera.position - camera.global_basis.z * spread * 0.05
                if target.y >= 7.0 and target.y <= 70.0:
                    camera.position = target

func _ground_under(screen_pos: Vector2) -> Vector3:
    var origin := camera.project_ray_origin(screen_pos)
    var direction := camera.project_ray_normal(screen_pos)
    return origin - direction * (origin.y / minf(direction.y, -0.05))

func _select_or_move(screen_pos: Vector2) -> void:
    var hit := _raycast(screen_pos)
    var collider = hit.get("collider") if not hit.is_empty() else null
    if military != null and not military.pending_order.is_empty():
        if not hit.is_empty():
            var sent: int = military.order_squad(military.pending_order, hit.position)
            military.pending_order = ""
            hint_label.text = "Приказ получили: %d" % sent if sent > 0 else "В этом отряде никого нет"
        return
    if placing_kind == UPGRADE:
        if not hit.is_empty():
            upgrade_at(hit.position)
        return
    if not placing_kind.is_empty():
        if not hit.is_empty():
            place_building(placing_kind, hit.position)
        return
    # A door under the finger wins over the nearby-unit assistance below.
    if collider != null and collider.has_meta("house_door"):
        var house = collider.get_parent()
        var door_name: String = collider.get_meta("house_door")
        house.toggle_door(door_name)
        hint_label.text = "Door %s • Tap the house to look inside" % ("opened" if house.is_door_open(door_name) else "closed")
        return
    if collider != null and collider.is_in_group("units"):
        _set_selected(collider)
        return

    # Physics raycasts can hit the terrain just in front of a character's
    # capsule, especially on sloped ground. Keep taps reliable by checking
    # the visible screen-space position of nearby starter/runtime units.
    var nearest_unit: Node3D = null
    var nearest_distance := 48.0
    for candidate in units:
        if not is_instance_valid(candidate):
            continue
        var screen_position := camera.unproject_position(candidate.global_position + Vector3(0.0, 0.8, 0.0))
        var distance := screen_position.distance_to(screen_pos)
        if distance < nearest_distance:
            nearest_distance = distance
            nearest_unit = candidate
    if nearest_unit != null:
        _set_selected(nearest_unit)
    elif selected_unit == null and collider != null and collider.is_in_group("buildings") and collider.has_interior:
        collider.cycle_view()
        hint_label.text = "Looking inside • Tap again to change the view" if collider.view_level > 0 else "Roof restored"
    elif not hit.is_empty() and selected_unit != null:
        selected_unit.set_destination(hit.position)
        feel.marker(hit.position)

func _move_selected(screen_pos: Vector2) -> void:
    if selected_unit == null: return
    var hit := _raycast(screen_pos)
    if not hit.is_empty():
        selected_unit.set_destination(hit.position)
        feel.marker(hit.position)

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
    chat_panel.visible = true
    feel.selected(selected_unit)
    hint_label.text = "Selected %s • Tap ground to move or chat" % selected_unit.npc_role
    chat_log.text = "Выбран NPC: %s. Напиши ему." % selected_unit.npc_id

func _pick_rarity() -> Dictionary:
    var roll := rng.randf()
    var cumulative := 0.0
    for rarity in RARITIES:
        cumulative += rarity["chance"]
        if roll <= cumulative:
            return rarity
    return RARITIES[0]

func _build_random() -> void:
    if wood < 50:
        hint_label.text = "Not enough wood. Need 50 wood."
        return
    wood -= 50
    build_count += 1

    var pos := _find_random_build_spot()
    var terrain := _terrain_at(pos)
    var suitable: Array = []
    for entry in BUILDING_CATALOG:
        if entry["terrain"] == terrain:
            suitable.append(entry)
    if suitable.is_empty():
        suitable = BUILDING_CATALOG

    var entry: Dictionary = suitable[rng.randi_range(0, suitable.size() - 1)]
    var rarity: Dictionary = _pick_rarity()
    var trait_name: String = TRAITS[rng.randi_range(0, TRAITS.size() - 1)]
    var roof_index := rng.randi_range(0, ROOF_NAMES.size() - 1)

    var building = BUILDING_SCRIPT.new()
    building.building_name = entry["name"]
    building.terrain_type = terrain
    building.rarity = rarity["name"]
    building.rarity_color = rarity["color"]
    building.special_trait = trait_name
    building.roof_variant = roof_index
    building.variant_seed = rng.randi()
    building.set_meta("player_built", true)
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
        rarity["name"], entry["name"], trait_name, terrain, ROOF_NAMES[roof_index], bonus
    ]
    _update_hud()
    _save_world_state()

func _stock() -> Dictionary:
    return {"gold": gold, "wood": wood, "food": food, "stone": stone}

func _toggle_build_menu() -> void:
    if not placing_kind.is_empty():
        placing_kind = ""
        build_button.text = "Построить"
        hint_label.text = "Строительство отменено"
        return
    build_menu.visible = not build_menu.visible

func begin_placement(kind: String) -> bool:
    build_menu.visible = false
    var short: String = ECONOMY.missing(_stock(), kind)
    if not short.is_empty():
        hint_label.text = "Не хватает: " + short
        feel.denied(hint_label)
        return false
    placing_kind = kind
    build_button.text = "Отменить стройку"
    hint_label.text = "%s: коснитесь ровной земли, где строить" % ECONOMY.KINDS[kind]["title"]
    return true

func begin_upgrade() -> void:
    build_menu.visible = false
    placing_kind = UPGRADE
    build_button.text = "Отменить"
    hint_label.text = "Коснитесь своей постройки, чтобы улучшить её"

# Improves the player's building next to the tapped spot.
func upgrade_at(point: Vector3) -> bool:
    var target: Node3D = null
    var nearest := 4.5
    for building in buildings:
        if is_instance_valid(building) and building.has_meta("player_built"):
            var gap := Vector2(building.position.x - point.x, building.position.z - point.z).length()
            if gap < nearest:
                nearest = gap
                target = building
    if target == null:
        hint_label.text = "Здесь нет вашей постройки"
        feel.denied(hint_label)
        return false
    var kind: String = ECONOMY.kind_of(target)
    var level: int = ECONOMY.level_of(target)
    if not ECONOMY.upgradable(kind) or level >= ECONOMY.MAX_LEVEL:
        hint_label.text = "Эту постройку улучшить нельзя"
        feel.denied(hint_label)
        return false
    var cost: Dictionary = ECONOMY.upgrade_cost(kind, level)
    var short: String = ECONOMY.shortfall(_stock(), cost)
    if not short.is_empty():
        hint_label.text = "Не хватает: " + short
        feel.denied(hint_label)
        return false
    _pay(cost)
    target.set_meta("level", level + 1)
    _mark_level(target)
    feel.upgraded(target)
    _assign_households()
    placing_kind = ""
    build_button.text = "Построить"
    hint_label.text = "%s: уровень %d" % [ECONOMY.KINDS[kind]["title"], level + 1]
    _update_hud()
    _save_world_state()
    return true

func _pay(cost: Dictionary) -> void:
    gold -= int(cost.get("gold", 0))
    wood -= int(cost.get("wood", 0))
    food -= int(cost.get("food", 0))
    stone -= int(cost.get("stone", 0))

# One pennant for every level above the first, so upgrades can be seen.
func _mark_level(building: Node3D) -> void:
    for index in range(ECONOMY.level_of(building) - 1):
        var pennant_name := "Pennant%d" % index
        if building.has_node(pennant_name):
            continue
        var pennant := Node3D.new()
        pennant.name = pennant_name
        pennant.position = Vector3(2.3 - index * 4.6, 0.0, 2.3)
        for part in [[Vector3(0.09, 3.2, 0.09), Vector3(0, 1.6, 0), Color(0.3, 0.2, 0.12)], [Vector3(0.9, 0.5, 0.04), Vector3(0.48, 2.9, 0), Color(0.8, 0.16, 0.12)]]:
            var mesh := MeshInstance3D.new()
            var box := BoxMesh.new()
            box.size = part[0]
            mesh.mesh = box
            mesh.position = part[1]
            var material := StandardMaterial3D.new()
            material.albedo_color = part[2]
            mesh.material_override = material
            pennant.add_child(mesh)
        building.add_child(pennant)

# Why nothing can be built at this spot; empty when it can.
func placement_problem(point: Vector3, kind: String = "") -> String:
    var spot := Vector2(point.x, point.z)
    if absf(spot.x) > 100.0 or absf(spot.y) > 100.0:
        return "слишком близко к краю мира"
    var defensive := kind in ["wall", "gate"]
    if kind != "gate" and LAYOUT.road_distance(spot) < 2.6:
        return "здесь дорога"
    if LAYOUT.river_distance(spot) < 7.0:
        return "слишком близко к реке"
    if kind == "quarry" and LAYOUT.stone_distance(spot) > 18.0:
        return "каменоломня нужна у каменной породы"
    if kind == "sawmill" and not LAYOUT.in_forest(spot):
        return "лесопилка нужна в лесу"
    if kind == "farm" and LAYOUT.river_distance(spot) > 80.0:
        return "ферме нужна вода поблизости"
    for field in LAYOUT.FIELDS:
        if field.grow(2.5).has_point(spot):
            return "здесь поле"
    for building in buildings:
        var spacing := 6.0
        if defensive:
            spacing = 3.7 if ECONOMY.kind_of(building) in ["wall", "gate"] else 4.5
        if Vector2(building.position.x, building.position.z).distance_to(spot) < spacing:
            return "мешает другое здание"
    var centre := _height_at(spot.x, spot.y)
    for dx in [-2.4, 2.4]:
        for dz in [-2.4, 2.4]:
            if absf(_height_at(spot.x + dx, spot.y + dz) - centre) > 0.45:
                return "слишком крутой склон"
    return ""

func place_building(kind: String, point: Vector3) -> bool:
    var problem := placement_problem(point, kind)
    if problem.is_empty() and not ECONOMY.missing(_stock(), kind).is_empty():
        problem = "не хватает ресурсов"
    if not problem.is_empty():
        hint_label.text = "Нельзя построить: " + problem
        feel.denied(hint_label)
        return false
    var spec: Dictionary = ECONOMY.KINDS[kind]
    var cost: Dictionary = spec["cost"]
    _pay(cost)
    build_count += 1
    var building = BUILDING_SCRIPT.new()
    building.building_name = spec["building"]
    building.model_id = str(spec.get("model", ""))
    building.terrain_type = _terrain_at(point)
    building.variant_seed = rng.randi()
    building.set_meta("player_built", true)
    building.set_meta("kind", kind)
    var height := _height_at(point.x, point.z)
    for dx in [-2.0, 2.0]:
        for dz in [-2.0, 2.0]:
            height = maxf(height, _height_at(point.x + dx, point.z + dz))
    building.position = Vector3(point.x, height, point.z)
    building.rotation.y = LAYOUT.facing_point(Vector2(point.x, point.z))
    if building.model_id.is_empty():
        building.rotation.y += PI # the procedural kit has its front on -Z
    if kind in ["wall", "gate"]:
        # A wall runs across the line from the village to the spot.
        building.rotation.y = atan2(point.x, point.z)
    _add_player_building(building)
    feel.built(building)
    _assign_households()
    placing_kind = ""
    build_button.text = "Построить"
    hint_label.text = "Построено: %s" % spec["title"]
    _update_hud()
    _save_world_state()
    return true

func _add_player_building(building: Node3D) -> void:
    add_child(building)
    buildings.append(building)
    var spot := Vector2(building.position.x, building.position.z)
    if vegetation != null:
        vegetation.clear_area(spot, 4.2)
    if building.model_id.is_empty() and DisplayServer.get_name() != "headless":
        building.bake_static()

func run_economy_tick() -> void:
    var before := _stock()
    _run_economy()
    if feel != null:
        feel.income(before, _stock())

func _run_economy() -> void:
    var change: Dictionary = ECONOMY.income(buildings, units.size(), research.bonus(buildings))
    var foreign: Dictionary = realm.income()
    var worldly: Dictionary = cardinal.income()
    for resource in worldly:
        change[resource] += worldly[resource]
    for resource in foreign:
        change[resource] += foreign[resource]
    var limit: int = ECONOMY.capacity(buildings)
    gold = ECONOMY.stored(gold, int(change["gold"]), limit)
    wood = ECONOMY.stored(wood, int(change["wood"]), limit)
    food = ECONOMY.stored(food, int(change["food"]), limit)
    stone = ECONOMY.stored(stone, int(change["stone"]), limit)
    # A free bed and a full larder bring one new resident at a time.
    if units.size() < ECONOMY.housing(buildings) and food >= ECONOMY.FOOD_TO_SETTLE:
        if _spawn_newcomer(newcomers):
            newcomers += 1
            _assign_households()
            hint_label.text = "В деревню пришёл новый житель"
            _save_world_state()
    _strategy_tick()
    _update_hud()

func _strategy_tick() -> void:
    if military == null:
        return
    military.economy_tick()
    cardinal.tick()
    var learned: String = research.tick(buildings)
    if not learned.is_empty():
        hint_label.text = "Изучено: " + str(research.TECHS[learned]["title"])
    if realm.tick(self) and not military.raid_active:
        var allies: int = realm.states.filter(func(s): return s["ally"]).size()
        military.start_raid(maxi(2, 5 - allies * 2))
    if not realm.news.is_empty():
        hint_label.text = realm.news
    if realm.ticks % REALM.EVENT_TICKS == 0:
        hint_label.text = realm.event(self)

func _doorstep_of(building: Node3D) -> Vector3:
    var spot := Vector2(building.position.x, building.position.z)
    var front := LAYOUT.nearest_road_point(spot) - spot
    var point := spot + (front.normalized() if front.length() > 0.1 else Vector2(0, 1)) * 3.6
    return Vector3(point.x, _height_at(point.x, point.y), point.y)

# The houses with a place for each newcomer, in building order.
func _household_slots() -> Array:
    var slots: Array = []
    for building in buildings:
        if is_instance_valid(building) and building.has_meta("player_built") and ECONOMY.kind_of(building) == "house":
            for place in range(ECONOMY.HOUSEHOLD + ECONOMY.level_of(building) - 1):
                slots.append(building)
    return slots

func _spawn_newcomer(index: int) -> bool:
    var slots := _household_slots()
    var spot: Vector3 = _doorstep_of(slots[index]) if index < slots.size() else get_village_poi_position("village_square")
    var npc := NPC_FACTORY.spawn(self, {
        "role": "village_family",
        "npc_id": "resident_%02d" % index,
        "position": spot,
        "family_role": "villager"
    })
    if npc == null:
        return false
    units.append(npc)
    return true

func _set_poi(poi_id: String, point: Vector3, kind: String) -> void:
    var marker: Marker3D = village_pois.get(poi_id)
    if marker == null:
        marker = Marker3D.new()
        marker.name = "POI_" + poi_id
        marker.set_meta("poi_id", poi_id)
        marker.add_to_group("village_poi")
        add_child(marker)
        village_pois[poi_id] = marker
    marker.set_meta("poi_kind", kind)
    marker.position = point

# Gives every newcomer a home and the workplace with the fewest workers.
# It follows from the buildings alone, so nothing extra has to be saved.
func _assign_households() -> void:
    var slots := _household_slots()
    var workplaces: Array = buildings.filter(func(b): return is_instance_valid(b) and b.has_meta("player_built") and ECONOMY.JOBS.has(ECONOMY.kind_of(b)))
    var staff: Array[int] = []
    staff.resize(workplaces.size())
    staff.fill(0)
    for unit in units:
        var npc_id := str(unit.get("npc_id"))
        if not npc_id.begins_with("resident_"):
            continue
        var index := int(npc_id.trim_prefix("resident_"))
        var home_id := "village_square"
        if index < slots.size():
            home_id = "home_" + npc_id
            _set_poi(home_id, _doorstep_of(slots[index]), "home")
            unit.set("family_home_position", get_village_poi_position(home_id))
        var work_id := "work_garden"
        var work_action := "tend_crops"
        if not workplaces.is_empty():
            var choice := 0
            for i in range(workplaces.size()):
                if staff[i] < staff[choice]:
                    choice = i
            staff[choice] += 1
            work_id = "work_" + npc_id
            work_action = ECONOMY.JOBS[ECONOMY.kind_of(workplaces[choice])]
            _set_poi(work_id, _doorstep_of(workplaces[choice]), "work")
        unit.set_meta("home_poi", home_id)
        unit.set_meta("work_poi", work_id)
        unit.set_meta("work_action", work_action)

func _find_random_build_spot() -> Vector3:
    for attempt in range(60):
        var candidate := Vector3(rng.randf_range(-44.0, 44.0), 0.0, rng.randf_range(-44.0, 44.0))
        var spot := Vector2(candidate.x, candidate.z)
        var clear: bool = LAYOUT.road_distance(spot) > 2.6 and LAYOUT.river_distance(spot) > 7.0
        for existing in buildings:
            if Vector2(existing.position.x, existing.position.z).distance_to(Vector2(candidate.x, candidate.z)) < 4.5:
                clear = false
                break
        if clear:
            return candidate
    return Vector3(rng.randf_range(-34.0, 34.0), 0.0, rng.randf_range(-34.0, 34.0))

func _update_hud() -> void:
    if hud_label:
        hud_label.text = "  GOLD: %d   WOOD: %d   FOOD: %d   STONE: %d   / %d   RESIDENTS: %d/%d   BUILDINGS: %d" % [gold, wood, food, stone, ECONOMY.capacity(buildings), units.size(), ECONOMY.housing(buildings), buildings.size()]


func _world_vector_to_save(value: Vector3) -> Array:
    return [value.x, value.y, value.z]

func _world_vector_from_save(value: Variant, fallback: Vector3) -> Vector3:
    if not value is Array or value.size() < 3:
        return fallback
    var x := float(value[0])
    var y := float(value[1])
    var z := float(value[2])
    if not is_finite(x) or not is_finite(y) or not is_finite(z):
        return fallback
    return Vector3(x, y, z)

func _load_world_state() -> void:
    for existing in buildings.duplicate():
        if is_instance_valid(existing) and existing.has_meta("player_built") and bool(existing.get_meta("player_built")):
            buildings.erase(existing)
            existing.queue_free()
    var saved := SAVE_CODEC.load(WORLD_SAVE_ID, WORLD_SAVE_ROLE)
    if saved.is_empty():
        return
    gold = maxi(0, int(saved.get("gold", gold)))
    wood = maxi(0, int(saved.get("wood", wood)))
    food = maxi(0, int(saved.get("food", food)))
    stone = maxi(0, int(saved.get("stone", stone)))
    village_time_minutes = fposmod(float(saved.get("village_time_minutes", village_time_minutes)), 1440.0)
    village_event_index = posmod(int(saved.get("village_event_index", 0)), VILLAGE_EVENTS.size())
    village_event = str(saved.get("village_event", VILLAGE_EVENTS[village_event_index]))
    if not VILLAGE_EVENTS.has(village_event):
        village_event = VILLAGE_EVENTS[village_event_index]
    village_event_clock = clampf(float(saved.get("village_event_clock", 0.0)), 0.0, 12.0)
    build_count = maxi(0, int(saved.get("build_count", 0)))
    saved_strategy = {}
    for part in ["research", "realm", "military", "cardinal"]:
        if saved.get(part) is Dictionary:
            saved_strategy[part] = saved[part]
    newcomers = clampi(int(saved.get("newcomers", 0)), 0, ECONOMY.MAX_RESIDENTS - ECONOMY.STARTING_RESIDENTS)
    if saved.has("rng_state"):
        var restored_rng_state := int(saved["rng_state"])
        if restored_rng_state > 0:
            rng.state = restored_rng_state
    var camera_state = saved.get("camera", {})
    if camera_state is Dictionary and camera != null:
        camera.position = _world_vector_from_save(camera_state.get("position", []), camera.position)
        camera.rotation = _world_vector_from_save(camera_state.get("rotation", []), camera.rotation)
    var saved_buildings = saved.get("player_buildings", [])
    if saved_buildings is Array:
        for index in range(mini(saved_buildings.size(), 500)):
            var entry = saved_buildings[index]
            if not entry is Dictionary:
                continue
            var building := BUILDING_SCRIPT.new()
            building.building_name = str(entry.get("building_name", "Building"))
            building.terrain_type = str(entry.get("terrain_type", "Plains"))
            building.rarity = str(entry.get("rarity", "Common"))
            building.rarity_color = Color.from_string(str(entry.get("rarity_color", "#cccccc")), Color(0.8, 0.8, 0.8))
            building.special_trait = str(entry.get("special_trait", "Standard"))
            building.roof_variant = clampi(int(entry.get("roof_variant", 0)), 0, ROOF_NAMES.size() - 1)
            building.variant_seed = int(entry.get("variant_seed", 1))
            building.position = _world_vector_from_save(entry.get("position", []), Vector3.ZERO)
            building.rotation = _world_vector_from_save(entry.get("rotation", []), Vector3.ZERO)
            building.scale = _world_vector_from_save(entry.get("scale", []), Vector3.ONE)
            building.set_meta("player_built", true)
            building.model_id = str(entry.get("model_id", ""))
            if ECONOMY.KINDS.has(str(entry.get("kind", ""))):
                building.set_meta("kind", str(entry["kind"]))
            building.set_meta("level", clampi(int(entry.get("level", 1)), 1, ECONOMY.MAX_LEVEL))
            _add_player_building(building)
            _mark_level(building)
    _update_hud()

func _save_world_state(force: bool = false) -> void:
    if world_reset_pending:
        return
    if not force and DisplayServer.get_name() == "headless":
        return
    var saved_buildings: Array[Dictionary] = []
    for building in buildings:
        if not is_instance_valid(building) or not building.has_meta("player_built") or not bool(building.get_meta("player_built")):
            continue
        var building_rarity_color: Color = building.get("rarity_color")
        saved_buildings.append({
            "building_name": str(building.get("building_name")),
            "model_id": str(building.get("model_id")),
            "kind": str(building.get_meta("kind", "")),
            "level": ECONOMY.level_of(building),
            "terrain_type": str(building.get("terrain_type")),
            "rarity": str(building.get("rarity")),
            "rarity_color": building_rarity_color.to_html(true),
            "special_trait": str(building.get("special_trait")),
            "roof_variant": int(building.get("roof_variant")),
            "variant_seed": int(building.get("variant_seed")),
            "position": _world_vector_to_save(building.position),
            "rotation": _world_vector_to_save(building.rotation),
            "scale": _world_vector_to_save(building.scale)
        })
    var camera_state := {}
    if camera != null:
        camera_state = {
            "position": _world_vector_to_save(camera.position),
            "rotation": _world_vector_to_save(camera.rotation)
        }
    var state := {
        "world_seed": LAYOUT.SEED,
        "gold": gold,
        "wood": wood,
        "food": food,
        "stone": stone,
        "village_time_minutes": village_time_minutes,
        "village_event": village_event,
        "village_event_index": village_event_index,
        "village_event_clock": village_event_clock,
        "build_count": build_count,
        "newcomers": newcomers,
        "research": research.export_state(),
        "realm": realm.export_state(),
        "military": military.export_state() if military != null else {},
        "cardinal": cardinal.export_state(),
        "rng_state": int(rng.state),
        "camera": camera_state,
        "player_buildings": saved_buildings
    }
    if not SAVE_CODEC.save(WORLD_SAVE_ID, WORLD_SAVE_ROLE, state):
        push_warning("Village world state could not be saved.")

func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
        for npc in units:
            if is_instance_valid(npc) and npc.has_method("_save_runtime_state"):
                npc.call("_save_runtime_state", true)
        _save_world_state(true)
