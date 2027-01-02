extends Node3D
# Walking the world: the hero and escort, creatures, ash storms, the arena and
# the on-screen controls. step() advances one frame, so tests can drive it.

signal left

const REGIONS = preload("res://scripts/expedition/regions.gd")
const GENERATOR = preload("res://scripts/expedition/generator.gd")
const STREAMER = preload("res://scripts/expedition/streamer.gd")
const MODELS = preload("res://scripts/expedition/models.gd")
const BOSS = preload("res://scripts/expedition/boss.gd")
const BOSSES = preload("res://scripts/expedition/bosses.gd")
const SCREEN_FIT = preload("res://scripts/entry/screen_fit.gd")
const STICK = preload("res://scripts/expedition/stick.gd")
const JUICE = preload("res://scripts/expedition/juice.gd")
const BOSS_MODELS = preload("res://scripts/expedition/boss_models.gd")
const TEXTURES = preload("res://scripts/expedition/ashen/textures.gd")
const NPC_VISUAL = preload("res://scripts/npc_visual.gd")
const PROPS = preload("res://scripts/expedition/ashen/props.gd")
const SITES = preload("res://scripts/expedition/ashen/sites.gd")
const SOUND = preload("res://scripts/expedition/ashen/sound.gd")
const SKY = preload("res://scripts/expedition/ashen/sky.gdshader")
const BIOMES = preload("res://scripts/expedition/biomes.gd")
const MINIMAP = preload("res://scripts/expedition/minimap.gd")
const SPEEDS := [["Шаг", 1.4], ["Бег", 5.0], ["Верхом", 12.0]]
const CREATURES := {
	"hound": {"health": 55.0, "damage": 8.0, "speed": 4.2, "reach": 1.6},
	"brute": {"health": 160.0, "damage": 18.0, "speed": 2.2, "reach": 2.2},
	"wisp": {"health": 40.0, "damage": 6.0, "speed": 3.0, "reach": 11.0},
	"warrior": {"health": 70.0, "damage": 9.0, "speed": 3.4, "reach": 1.9},
	"archer": {"health": 45.0, "damage": 7.0, "speed": 3.0, "reach": 14.0},
}
const GUARDS := ["warrior", "warrior", "warrior", "archer", "archer"]
const MAX_CREATURES := 7
const MAX_ESCORT := 8
const HERO_HEALTH := 220.0
# The hero's own blows: two quick cuts and a wide finisher.
const COMBO := [
	{"damage": 12.0, "wait": 0.28, "reach": 3.0, "push": 4.0},
	{"damage": 14.0, "wait": 0.28, "reach": 3.0, "push": 4.0},
	{"damage": 26.0, "wait": 0.6, "reach": 4.2, "push": 11.0},
]
const COMBO_WINDOW := 1.0
const DODGE_SECONDS := 0.25
const WINDUP := 0.45 # creatures draw back before they strike
const BAR_HEIGHT := {"hound": 1.8, "brute": 3.3, "wisp": 2.7, "warrior": 2.4, "archer": 2.4}
const STORM := {"calm": 50.0, "warning": 8.0, "storm": 22.0}
const SHIFT_AT := 384.0

var progress
var village: Node3D # the village in the same world, alive when the hero is near
const NEAR_HOME := 600.0 # within this the scene's zero point stays on the village
const VILLAGE_AWAKE := 420.0
const SQUARE := Vector2(0, 12)
const HOME_SKY := {"horizon": Color(0.63, 0.73, 0.82), "zenith": Color(0.28, 0.48, 0.8), "fog": 0.0012,
	"ambient": Color(0.72, 0.78, 0.68), "sun": Color(1.0, 0.96, 0.9), "exposure": 0.9}
var world_seed := 1
var soldiers := 0 # the village army that came along
var difficulty := 1.0
var quality := "high" # the village's graphics level

var sites
var sound
var sky_material: ShaderMaterial
var sun: DirectionalLight3D
var embers: CPUParticles3D
var smoke: CPUParticles3D
var heart_light: OmniLight3D
var minimap: Control
var quest_label: Label
var hurt_veil: ColorRect
var use_bar: ProgressBar
var effects: Array = [] # short-lived nodes: {node, left, local velocity}
var guards := {} # altar id -> its living guards
var clock := 0.0
var swing := 0.0
var shake := 0.0
var last_health := HERO_HEALTH

var gen
var land
var hero: Dictionary
var escorts: Array = []
var creatures: Array = []
var warnings: Array = []
var lord: Variant = null # the boss actor while the fight lasts
var mind
var fight := 0 # region index of the arena in use
var travel_panel: VBoxContainer
var attack_button: Button
var attack_cooldown := 0.0
var attack_wait := 1.0
var attack_buffer := 0.0 # a tap a moment early still counts
var combo := 0
var combo_left := 0.0
var dodge_way := Vector2.DOWN
var face_lock := 0.0
var hitstop := 0.0
var frame_delta := 0.0
var hud_clock := 0.0 # words and the map change ten times a second, not every frame
var dust_clock := 0.0
var lead := Vector2.ZERO # the camera looks a little ahead
var fov_kick := 0.0
var dying: Array = [] # fallen creatures still toppling
var hero_ghost: ProgressBar
var boss_ghost: ProgressBar
var banner_label: Label
var dodge_button: Button
var speed_index := 1
var move_input := Vector2.ZERO
var camera_yaw := 0.0
var dodge_time := 0.0
var dodge_cooldown := 0.0
var spawn_clock := 3.0
var weather := "calm"
var weather_clock := STORM["calm"] as float
var boss_ready_clock := 0.0
var message_clock := 0.0
var rng := RandomNumberGenerator.new()

var camera: Camera3D
var environment: Environment
var ash: CPUParticles3D
var motes: CPUParticles3D # the air of the other biomes
var hud: CanvasLayer
var info: Label
var message: Label
var hero_bar: ProgressBar
var boss_bar: ProgressBar
var boss_label: Label
var speed_button: Button
var stick_finger := -1
var look_finger := -1
var stick_start := Vector2.ZERO

func _ready() -> void:
	rng.seed = world_seed
	gen = GENERATOR.new()
	gen.setup(world_seed)
	if village != null:
		gen.home = village._height_at
	land = STREAMER.new()
	land.gen = gen
	land.set_quality(quality == "high")
	add_child(land)
	sites = SITES.new()
	add_child(sites)
	sites.setup(gen.arena_centre(), progress)
	land.solid = sites.obstacles()
	sound = SOUND.new()
	add_child(sound)
	_make_sky()
	_make_hud()
	# The first step into the world is from the village square.
	var start: Vector2 = SQUARE if village != null else gen.camp_centre()
	if progress.position != null:
		start = Vector2(float(progress.position[0]), float(progress.position[1]))
	hero = _actor(_character("elite_commander"), start, HERO_HEALTH)
	for i in range(clampi(3 + soldiers, 3, MAX_ESCORT)):
		escorts.append(_actor(_character("common_knight"), start + _slot(i), 120.0))
	_make_landmarks()
	travel_to(start)
	if village != null and start.length() < VILLAGE_AWAKE:
		_add_buildings()
		# The view glides down from where the ruler was looking.
		camera.global_position = village.camera.global_position
	last_health = hero["health"]
	say("Весь мир перед вами: идите пешком в любую сторону. Быстрый путь - кнопка «Боссы».", 7.0)
	set_quality(quality)

func _character(role: String) -> Node3D:
	var body := NPC_VISUAL.create(role, "")
	if body == null:
		body = Node3D.new()
		MODELS.part(body, MODELS.box(Vector3(0.6, 1.8, 0.4)), Vector3(0, 0.9, 0), Color(0.3, 0.4, 0.7))
	var holder := Node3D.new()
	holder.add_child(body)
	return holder

func _actor(body: Node3D, at: Vector2, health: float) -> Dictionary:
	add_child(body)
	var animation: AnimationPlayer = NPC_VISUAL.animation_player(body)
	return {"body": body, "pos": at - Vector2(land.origin), "health": health, "max": health, "cooldown": 0.0, "anim": animation, "moving": false}

func global_of(actor: Dictionary) -> Vector2:
	return Vector2(land.origin) + (actor["pos"] as Vector2)

func set_global(actor: Dictionary, at: Vector2) -> void:
	actor["pos"] = at - Vector2(land.origin)

func _slot(i: int) -> Vector2:
	return Vector2((i % 4 - 1.5) * 1.8, 2.5 + (i / 4) * 1.8)

func actors() -> Array:
	var all: Array = [hero]
	all.append_array(escorts)
	all.append_array(creatures)
	if lord != null:
		all.append(lord)
	return all

# Shadows and the far ground cost a phone the most, so only High has them.
func set_quality(level: String) -> void:
	quality = level
	var full := level == "high"
	land.set_quality(full)
	sun.shadow_enabled = full
	# As in the village: without shadows this renderer needs more light.
	sun.light_energy = 1.0 if full else 2.0
	environment.ambient_light_energy = 0.55 if full else 1.0
	ash.amount = 500 if full else 160

# Moves everyone somewhere at once and builds the ground there.
func travel_to(at: Vector2) -> void:
	at = at.clamp(Vector2.ONE * (-REGIONS.HALF + 500.0), Vector2.ONE * (REGIONS.HALF - 500.0))
	end_fight()
	_clear_creatures()
	_clear_effects()
	for actor in [hero] + escorts:
		actor["vel"] = Vector2.ZERO
		actor["push"] = Vector2.ZERO
	lead = Vector2.ZERO
	_shift((Vector2i.ZERO if at.length() < NEAR_HOME else Vector2i(at)) - land.origin)
	set_global(hero, at)
	for i in range(escorts.size()):
		set_global(escorts[i], at + _slot(i))
	land.update(at, 200)
	_place(0.0)

func _shift(by: Vector2i) -> void:
	if by == Vector2i.ZERO:
		return
	for actor in actors():
		actor["pos"] = (actor["pos"] as Vector2) - Vector2(by)
	land.shift(by)
	for effect in effects:
		effect["node"].position -= Vector3(by.x, 0, by.y)
	for corpse in dying:
		corpse["body"].position -= Vector3(by.x, 0, by.y)
	camera.position -= Vector3(by.x, 0, by.y)

func step(delta: float) -> void:
	dodge_time = maxf(0.0, dodge_time - delta)
	dodge_cooldown = maxf(0.0, dodge_cooldown - delta)
	boss_ready_clock = maxf(0.0, boss_ready_clock - delta)
	message_clock -= delta
	if message_clock <= 0.0:
		message.text = ""
	frame_delta = delta
	_combat_clocks(delta)
	_move_hero(delta)
	_apply_push(hero, delta)
	land.update(global_of(hero), 1)
	var region: int = REGIONS.index_at(global_of(hero).x, global_of(hero).y)
	if progress.discover(region):
		say("Открыт новый регион: " + REGIONS.title(region))
	clock += delta
	swing = maxf(0.0, swing - delta)
	_weather(delta, region)
	_guards()
	_sites(delta)
	_arena(delta)
	_escorts(delta)
	_creatures(delta, region)
	_warnings(delta)
	_hazards(delta)
	_separate()
	_dying(delta)
	if float(hero["health"]) <= 0.0:
		_fall()
	if global_of(hero).length() < NEAR_HOME:
		_shift(-land.origin) # the village is drawn around the true zero
	elif (hero["pos"] as Vector2).length() > SHIFT_AT:
		_shift(Vector2i(hero["pos"] as Vector2))
	_village_life()
	_effects(delta)
	_place(delta)
	_update_hud(region)

func _move_hero(delta: float) -> void:
	var input := move_input
	var keys := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if keys != Vector2.ZERO:
		input = keys
	input = input.limit_length(1.0).rotated(-camera_yaw)
	var pace: float = SPEEDS[speed_index][1]
	if lord != null:
		pace = minf(pace, 6.0) # no horses in the arena
	if weather == "storm" and not sheltered():
		pace *= 0.7
	var velocity: Vector2 = hero.get("vel", Vector2.ZERO)
	if dodge_time > 0.0:
		velocity = dodge_way * lerpf(9.0, 17.0, dodge_time / DODGE_SECONDS)
	else:
		var wanted := input * pace if input.length() > 0.1 else Vector2.ZERO
		# A horse takes longer to get going and to stop than a person.
		var grip := 20.0 if pace > 6.0 else 48.0
		velocity = velocity.move_toward(wanted, grip * (1.0 if wanted != Vector2.ZERO else 1.3) * delta)
	hero["vel"] = velocity
	hero["moving"] = velocity.length() > 0.6
	if velocity.length() > 0.01:
		var from := global_of(hero)
		var at: Vector2 = land.resolve(from + velocity * delta, 0.4)
		set_global(hero, at.clamp(Vector2.ONE * (-REGIONS.HALF + 500.0), Vector2.ONE * (REGIONS.HALF - 500.0)))
		if face_lock <= 0.0 and input.length() > 0.1:
			hero["face"] = atan2(-input.x, -input.y)
	dust_clock -= delta
	if dust_clock <= 0.0 and velocity.length() > 3.5:
		dust_clock = 0.22
		_dust(hero["body"].position, 4)

func dodge() -> void:
	if dodge_cooldown <= 0.0:
		var input := move_input.limit_length(1.0).rotated(-camera_yaw)
		var face: float = hero.get("face", hero["body"].rotation.y)
		# Standing still, the hero still rolls: the way he is looking.
		dodge_way = input.normalized() if input.length() > 0.1 else Vector2(-sin(face), -cos(face))
		dodge_time = DODGE_SECONDS
		dodge_cooldown = 1.0
		fov_kick = 5.0
		_dust(hero["body"].position, 12)
		sound.play("dodge", -8.0)

# Near home the village is in plain sight and goes on living; far away it
# sleeps, which also spares the phone.
func _village_life() -> void:
	if village != null:
		village.set_awake(global_of(hero).length() < VILLAGE_AWAKE)

# Houses are as solid to the hero as rocks are.
func _add_buildings() -> void:
	for building in village.buildings:
		if is_instance_valid(building):
			land.solid.append({"at": Vector2(building.position.x, building.position.z), "radius": 2.4})

func sheltered() -> bool:
	return land.inside(global_of(hero), "shelters")

func _weather(delta: float, region: int) -> void:
	weather_clock -= delta
	if weather_clock <= 0.0:
		weather = {"calm": "warning", "warning": "storm", "storm": "calm"}[weather]
		weather_clock = STORM[weather]
		if region == 0 and weather == "warning":
			say("Надвигается пепельная буря! Укройтесь в руинах.")
	var here: bool = region == 0 and weather == "storm"
	ash.emitting = here
	embers.emitting = region == 0
	var fog := 0.02 if here else (0.0045 if region == 0 else 0.002)
	var blend := minf(1.0, delta * 1.5)
	environment.fog_density = lerpf(environment.fog_density, fog, blend)
	var horizon := Color(0.62, 0.17, 0.13)
	var zenith := Color(0.12, 0.05, 0.07)
	if here:
		horizon = Color(0.3, 0.15, 0.09)
		zenith = Color(0.14, 0.09, 0.07)
	elif region == REGIONS.HOME:
		horizon = Color(0.63, 0.73, 0.82)
		zenith = Color(0.25, 0.45, 0.75)
	elif region > 0:
		horizon = (REGIONS.LIST[region]["high"] as Color).darkened(0.2)
		zenith = (REGIONS.LIST[region]["colour"] as Color).darkened(0.35)
	var biome: Dictionary = HOME_SKY if region < 0 else BIOMES.SKY.get(REGIONS.LIST[region]["id"], {})
	if not biome.is_empty():
		horizon = biome["horizon"]
		zenith = biome["zenith"]
		environment.fog_density = lerpf(environment.fog_density, biome["fog"], blend)
	motes.emitting = biome.has("motes")
	if motes.emitting:
		motes.material_override = MODELS.material(biome["motes"], 1.5)
		motes.direction = biome.get("drift", Vector3(0.2, 1, 0))
		var amount := int(biome.get("amount", 110)) / (1 if quality != "low" else 3)
		if motes.amount != amount:
			motes.amount = amount
	environment.ambient_light_color = environment.ambient_light_color.lerp(biome.get("ambient", Color(0.62, 0.55, 0.68)), blend)
	var seen: Color = environment.fog_light_color
	seen = seen.lerp(horizon.darkened(0.15), blend)
	environment.fog_light_color = seen
	# An icy sky is drawn as a fiery one with red and blue swapped at the end.
	var frozen := float(biome.get("frozen", 0.0))
	sky_material.set_shader_parameter("horizon", Color(horizon.b, horizon.g, horizon.r) if frozen > 0.0 else horizon)
	sky_material.set_shader_parameter("zenith", Color(zenith.b, zenith.g, zenith.r) if frozen > 0.0 else zenith)
	sky_material.set_shader_parameter("frozen", frozen)
	sky_material.set_shader_parameter("volcano", 0.0 if here else (1.0 if region == 0 else maxf(float(biome.get("castle", 0.0)), frozen)))
	sky_material.set_shader_parameter("magic", float(biome.get("castle", 0.0)))
	sky_material.set_shader_parameter("moon", float(biome.get("castle", 0.0)))
	sky_material.set_shader_parameter("smoke", 0.75 if region == 0 else float(biome.get("smoke", 0.25)))
	sun.light_color = Color(1.0, 0.74, 0.54) if region == 0 else biome.get("sun", Color(1.0, 0.95, 0.88))
	# Snow and pale land need a smaller exposure than black ash.
	environment.tonemap_exposure = lerpf(environment.tonemap_exposure, 0.95 if region == 0 else float(biome.get("exposure", 0.6)), blend)
	sound.wind.volume_db = lerpf(sound.wind.volume_db, -7.0 if here else -20.0, blend)
	if here and not sheltered() and lord == null:
		hero["health"] = float(hero["health"]) - 3.0 * delta

# --- places and their guards --------------------------------------------------

# War bands stand at every altar that has not been won.
func _guards() -> void:
	for id in SITES.ALTARS:
		var entry: Dictionary = sites.get_entry(id)
		var distance := global_of(hero).distance_to(entry["global"])
		if not guards.has(id) and not progress.altars.has(id) and distance < 75.0:
			guards[id] = []
			for i in range(GUARDS.size()):
				var guard := spawn(GUARDS[i], (entry["global"] as Vector2) + Vector2.from_angle(i * TAU / GUARDS.size()) * 8.0)
				guard["home"] = entry["global"]
				guards[id].append(guard)
		elif guards.has(id) and distance > 130.0:
			for guard in guards[id]:
				if creatures.has(guard):
					creatures.erase(guard)
					_remove(guard)
			guards.erase(id)

func guarded(id: String) -> bool:
	return guards.has(id) and guards[id].any(func(g): return creatures.has(g))

func _sites(delta: float) -> void:
	use_bar.visible = false
	if lord != null:
		return
	var here := global_of(hero)
	var under_guard := SITES.ALTARS.any(func(id): return here.distance_to(sites.get_entry(id)["global"]) < 8.0 and guarded(id))
	var result: Dictionary = sites.use(delta, here, under_guard, progress)
	if result.has("blocked"):
		say(result["blocked"], 1.5)
	elif result.has("progress"):
		use_bar.visible = true
		use_bar.value = float(result["progress"]) * 100.0
	elif result.has("done"):
		sound.play("chime")
		_burst(hero["body"].position + Vector3(0, 1, 0), Color(1.0, 0.8, 0.3), 30)
		if result["done"] == "altar":
			var lit: int = SITES.altars_lit(progress)
			say("%s горит (%d из 3)." % [result["title"], lit] + (" Пепельный Владыка ждёт на арене." if lit == 3 else ""), 7.0)
		else:
			say(str(result["text"]), 10.0 if result["done"] == "lore" else 4.0)

# The Ash Lord can be fought once all altars burn, and again after a victory.
# The other six wait in their arenas from the start.
func may_wake(index: int = 0) -> String:
	if index != 0:
		return ""
	if not progress.researched.has("ashen"):
		return "Сначала изучите Пепельные земли (панель «Мир» в деревне)."
	if SITES.altars_lit(progress) < 3 and not progress.artifacts.has("ashen"):
		return "Владыка спит. Зажгите алтари: %d из 3." % SITES.altars_lit(progress)
	return ""

# --- the arena ---------------------------------------------------------------

# The region whose arena matters here: the one being fought in, or the one we are in.
func arena_index() -> int:
	if lord != null:
		return fight
	var at := global_of(hero)
	return maxi(0, REGIONS.index_at(at.x, at.y))

# Where a visitor arrives: on the side of the arena that faces home.
func entrance(index: int) -> Vector2:
	return gen.arena_centre(index) - REGIONS.direction(index) * (float(gen.ARENA_RADIUS) + 8.0)

func visit_boss(index: int) -> void:
	travel_panel.visible = false
	travel_to(entrance(index))
	var ahead := REGIONS.direction(index)
	camera_yaw = atan2(-ahead.x, -ahead.y)
	boss_ready_clock = 2.0
	say("%s. %s ждёт на арене." % [REGIONS.title(index), REGIONS.LIST[index]["boss"]])

func _arena(delta: float) -> void:
	var index := arena_index()
	var centre: Vector2 = gen.arena_centre(index)
	var distance := global_of(hero).distance_to(centre)
	if lord == null:
		if distance < gen.ARENA_RADIUS - 8.0 and boss_ready_clock <= 0.0:
			var reason := may_wake(index)
			if reason.is_empty():
				begin_fight(index)
			else:
				say(reason)
		return
	if distance > gen.ARENA_RADIUS + 12.0:
		end_fight()
		say("Вы покинули арену. Босс восстановил силы.")
		return
	var order: Dictionary = mind.think(delta, global_of(lord), global_of(hero), centre, gen.ARENA_RADIUS)
	for warning in order["warnings"]:
		add_warning(warning)
		swing = 0.6
	for kind in order["summon"]:
		if creatures.size() < 3: # a few servants at a time
			_tint(spawn(kind, global_of(lord) + Vector2.from_angle(rng.randf() * TAU) * 5.0)["body"], boss_colour())
	var to: Vector2 = global_of(hero) - global_of(lord)
	lord["face"] = atan2(-to.x, -to.y)
	lord["moving"] = to.length() > mind.REACH
	if lord["moving"]:
		set_global(lord, global_of(lord) + to.normalized() * (1.6 + mind.phase * 0.4) * delta)

func boss_colour() -> Color:
	return BOSSES.LIST[REGIONS.LIST[arena_index()]["id"]]["colour"]

# A boss's servants glow in its colour instead of ember.
func _tint(body: Node3D, colour: Color) -> void:
	for child in body.get_children():
		if child is MeshInstance3D and child.material_override is StandardMaterial3D and child.material_override.emission_enabled:
			child.material_override = MODELS.material(colour, 2.0)

func begin_fight(index: int = 0) -> void:
	if lord != null:
		return
	_clear_creatures()
	fight = index
	var id: String = REGIONS.LIST[index]["id"]
	mind = BOSS.new()
	mind.setup(difficulty, escorts.size(), world_seed + progress.victories, id)
	lord = _actor(BOSS_MODELS.create(id), gen.arena_centre(index), mind.max_health)
	_place(0.0)
	boss_bar.max_value = mind.max_health
	boss_bar.value = mind.health
	boss_bar.visible = true
	boss_label.visible = true
	shake = 0.8
	sound.play("roar", 0.0)
	_burst(lord["body"].position + Vector3(0, 3, 0), boss_colour(), 80)
	say("%s пробудился!" % REGIONS.LIST[index]["boss"])
	banner(str(REGIONS.LIST[index]["boss"]), boss_colour())
	_shockwave(lord["body"].position + Vector3(0, 0.3, 0), boss_colour(), 22.0)
	boss_ghost.max_value = mind.max_health
	boss_ghost.value = mind.health
	boss_ghost.visible = true

func end_fight() -> void:
	if lord == null:
		return
	_remove(lord)
	lord = null
	boss_bar.visible = false
	boss_ghost.visible = false
	boss_label.visible = false
	boss_ready_clock = 6.0
	for warning in warnings:
		warning["node"].queue_free()
	warnings = []

func damage_lord(amount: float) -> void:
	if lord == null:
		return
	if mind.hurt(amount):
		say("Фаза %d: %s" % [mind.phase, mind.names[mind.phase - 1]])
		lord["size"] = 1.0 + 0.08 * (mind.phase - 1)
		lord["body"].scale = Vector3.ONE * float(lord["size"])
		banner("Фаза %d: %s" % [mind.phase, mind.names[mind.phase - 1]], boss_colour())
		_shockwave(lord["body"].position + Vector3(0, 0.3, 0), boss_colour(), 16.0)
		hitstop = 0.18
		shake = 0.9
		sound.play("roar", 0.0)
		_burst(lord["body"].position + Vector3(0, 4, 0), boss_colour(), 90)
	lord["health"] = mind.health
	if mind.health <= 0.0:
		var region: Dictionary = REGIONS.LIST[fight]
		var result: Dictionary = progress.claim_victory(region["id"])
		shake = 1.2
		sound.play("boom", 0.0)
		sound.play("chime", 0.0)
		_burst(lord["body"].position + Vector3(0, 3, 0), boss_colour(), 160)
		banner("ПОБЕДА", Color(1.0, 0.85, 0.3))
		_shockwave(lord["body"].position + Vector3(0, 0.3, 0), boss_colour(), 26.0)
		hitstop = 0.35
		end_fight()
		_clear_creatures()
		var prize := "Получено: %s." % region["reward"] + (" Урон армии +15%." if region["id"] == "ashen" else "")
		say("Победа! " + (prize if result["first"] else "Награда за повторное испытание получена."), 8.0)

func add_warning(warning: Dictionary) -> void:
	var node := Node3D.new()
	var colour := boss_colour()
	MODELS.part(node, MODELS.cylinder(warning["radius"], warning["radius"], 0.12, 24), Vector3.ZERO, Color(colour.darkened(0.25), 0.45))
	var fill := MODELS.part(node, MODELS.cylinder(warning["radius"], warning["radius"], 0.16, 24), Vector3.ZERO, Color(colour.lightened(0.15), 0.5))
	var meteor := MODELS.part(node, PROPS.rock(2), Vector3(0, 30, 0), colour, 2.5)
	meteor.scale = Vector3.ONE * 0.9
	PROPS.halo(meteor, Vector3.ZERO, 4.0, Color(colour, 0.7))
	meteor.visible = false
	var rim := MODELS.part(node, JUICE.ring_mesh(), Vector3(0, 0.1, 0), colour.lightened(0.4), 2.0)
	rim.scale = Vector3(float(warning["radius"]), 1.0, float(warning["radius"]))
	add_child(node)
	warnings.append({"at": warning["at"], "radius": warning["radius"], "left": warning["delay"], "delay": warning["delay"], "damage": warning["damage"], "node": node, "fill": fill, "meteor": meteor})

func _warnings(delta: float) -> void:
	for warning in warnings.duplicate():
		warning["left"] -= delta
		var done := clampf(1.0 - float(warning["left"]) / float(warning["delay"]), 0.05, 1.0)
		warning["fill"].scale = Vector3(done, 1, done)
		var meteor: MeshInstance3D = warning["meteor"]
		meteor.visible = float(warning["radius"]) < 6.0 and float(warning["left"]) < 0.6
		meteor.position.y = maxf(0.5, float(warning["left"]) * 45.0)
		if float(warning["left"]) > 0.0:
			continue
		var landed: Vector3 = warning["node"].position
		_shockwave(landed + Vector3(0, 0.2, 0), boss_colour(), float(warning["radius"]) * 1.15)
		_burst(landed + Vector3(0, 0.5, 0), boss_colour(), 22)
		shake = maxf(shake, 0.25)
		sound.play("boom", -10.0)
		for actor in [hero] + escorts:
			if global_of(actor).distance_to(warning["at"]) < float(warning["radius"]):
				if actor == hero and dodge_time > 0.0:
					_number(hero["body"].position + Vector3(0, 1.6, 0), "Уклон!", Color(0.6, 0.95, 1.0))
					continue
				# Guards take less, so that a long fight does not strip the escort.
				actor["health"] = float(actor["health"]) - float(warning["damage"]) * (1.0 if actor == hero else 0.12)
				# A light shove for the hero: a big one would throw him into the next circle.
				_recoil(actor, warning["at"], 3.0 if actor == hero else 8.0)
		warning["node"].queue_free()
		warnings.erase(warning)

# --- fighting ------------------------------------------------------------------

func _targets() -> Array:
	var list: Array = creatures.duplicate()
	if lord != null:
		list.append(lord)
	return list

func _nearest(from: Vector2, list: Array, within: float) -> Variant:
	var best: Variant = null
	for other in list:
		var distance := from.distance_to(global_of(other))
		if distance < within:
			within = distance
			best = other
	return best

func _strike(actor: Dictionary, damage: float, reach: float, delta: float) -> void:
	actor["cooldown"] = maxf(0.0, float(actor["cooldown"]) - delta)
	if float(actor["cooldown"]) > 0.0:
		return
	var targets := _targets()
	var extra := 2.5 if lord != null and global_of(actor).distance_to(global_of(lord)) < reach + 2.5 else 0.0
	var target: Variant = lord if extra > 0.0 and creatures.is_empty() else _nearest(global_of(actor), targets, reach + extra)
	if target == null:
		return
	actor["cooldown"] = 0.7
	damage *= progress.damage_scale()
	actor["attack"] = 0.4
	var toward: Vector2 = global_of(target) - global_of(actor)
	actor["face"] = atan2(-toward.x, -toward.y)
	if actor == hero:
		sound.play("hit", -8.0)
	_deal(actor, target, damage, 2.5, actor == hero)

# One blow landing, from anyone: what it shows and what it costs.
func _deal(actor: Dictionary, target: Dictionary, damage: float, push: float, numbered: bool, heavy: bool = false) -> void:
	var struck: Vector3 = target["body"].position + Vector3(0, 3.5 if lord != null and target == lord else 1.1, 0)
	_burst(struck, Color(1.0, 0.7, 0.3), 14 if heavy else 6)
	if numbered:
		_number(struck, str(int(damage)), Color(1.0, 0.55, 0.2) if heavy else Color(1.0, 0.85, 0.35), 1.25 if heavy else 0.9)
	if lord != null and target == lord:
		if numbered: # only the player's blows, or six attackers would make it strobe
			_flinch(lord, 0.06 if heavy else 0.03, 0.3)
		damage_lord(damage)
		return
	target["health"] = float(target["health"]) - damage
	if heavy:
		target["windup"] = 0.0 # the finisher breaks an enemy's blow
	_recoil(target, global_of(actor), push)
	if float(target["health"]) <= 0.0:
		_burst(target["body"].position + Vector3(0, 1, 0), Color(0.35, 0.3, 0.3), 26)
		creatures.erase(target)
		_topple(target, global_of(actor))
		return
	if not target.has("bar"):
		target["bar"] = JUICE.health_bar(target["body"], BAR_HEIGHT.get(target.get("kind", ""), 2.4))
	JUICE.set_bar(target["bar"], float(target["health"]) / float(target["max"]))

# The attack button.
func attack() -> void:
	if attack_cooldown > 0.0:
		attack_buffer = 0.3
		return
	attack_buffer = 0.0
	combo = combo % COMBO.size() + 1 if combo_left > 0.0 else 1
	combo_left = COMBO_WINDOW
	var blow: Dictionary = COMBO[combo - 1]
	attack_cooldown = blow["wait"]
	attack_wait = blow["wait"]
	hero["attack"] = 0.4
	var here := global_of(hero)
	var aim: Variant = _nearest(here, creatures, 7.0)
	if aim == null and lord != null and here.distance_to(global_of(lord)) < 9.0:
		aim = lord
	var face: float = hero.get("face", hero["body"].rotation.y)
	if aim != null:
		var to: Vector2 = global_of(aim) - here
		face = atan2(-to.x, -to.y)
		if to.length() > (4.0 if lord != null and aim == lord else 2.0):
			hero["push"] = to.normalized() * 7.0 # a short step into the blow
	hero["face"] = face
	hero["body"].rotation.y = face
	face_lock = 0.3
	var ahead := Vector2(-sin(face), -cos(face))
	_slash(face, combo)
	sound.play("swing", -6.0)
	var landed := false
	for target in _targets():
		if not (creatures.has(target) or (lord != null and target == lord)):
			continue # the fight ended on an earlier blow of this swing
		var to: Vector2 = global_of(target) - here
		var reach: float = float(blow["reach"]) + (2.5 if lord != null and target == lord else 0.0)
		if to.length() > reach:
			continue
		if combo < COMBO.size() and to.length() > 1.5 and to.normalized().dot(ahead) < 0.2:
			continue
		landed = true
		_deal(hero, target, float(blow["damage"]) * progress.damage_scale(), blow["push"], true, combo == COMBO.size())
	if combo == COMBO.size():
		_shockwave(hero["body"].position + Vector3(0, 0.3, 0), Color(1.0, 0.75, 0.3), float(blow["reach"]))
	if landed:
		sound.play("hit", -3.0)
		hitstop = 0.09 if combo == COMBO.size() else 0.04
		shake = maxf(shake, 0.4 if combo == COMBO.size() else 0.18)

func _combat_clocks(delta: float) -> void:
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	combo_left = maxf(0.0, combo_left - delta)
	face_lock = maxf(0.0, face_lock - delta)
	fov_kick = maxf(0.0, fov_kick - delta * 18.0)
	attack_buffer -= delta
	if attack_buffer > 0.0 and attack_cooldown <= 0.0:
		attack()

func _flinch(actor: Dictionary, squash: float, strength: float = 0.55) -> void:
	actor["squash"] = maxf(float(actor.get("squash", 0.0)), squash)
	actor["flash"] = 0.09
	JUICE.tint(actor["body"], Color(1.0, 1.0, 1.0, strength))

# Flinch and slide away from where the blow came from.
func _recoil(actor: Dictionary, from: Vector2, push: float) -> void:
	_flinch(actor, 0.18)
	var away := global_of(actor) - from
	actor["push"] = (away.normalized() if away.length() > 0.05 else Vector2.DOWN) * push

func _apply_push(actor: Dictionary, delta: float) -> void:
	var push: Vector2 = actor.get("push", Vector2.ZERO)
	if push.length() < 0.1:
		return
	set_global(actor, land.resolve(global_of(actor) + push * delta, 0.3))
	actor["push"] = push.move_toward(Vector2.ZERO, 40.0 * delta)

# Nobody stands inside anybody else, and nobody stands inside a boss.
func _separate() -> void:
	var bodies: Array = [hero]
	bodies.append_array(escorts)
	bodies.append_array(creatures)
	for i in range(bodies.size()):
		for j in range(i + 1, bodies.size()):
			var between: Vector2 = (bodies[j]["pos"] as Vector2) - (bodies[i]["pos"] as Vector2)
			var overlap := 0.85 - between.length()
			if overlap > 0.0:
				var way := between.normalized() if between.length() > 0.01 else Vector2.from_angle(j * 2.4)
				# The hero shoulders through; others give way to him.
				var share := 0.15 if i == 0 else 0.5
				bodies[i]["pos"] = (bodies[i]["pos"] as Vector2) - way * overlap * share
				bodies[j]["pos"] = (bodies[j]["pos"] as Vector2) + way * overlap * (1.0 - share)
		if lord != null:
			var out: Vector2 = (bodies[i]["pos"] as Vector2) - (lord["pos"] as Vector2)
			if out.length() < 2.0:
				var way := out.normalized() if out.length() > 0.01 else Vector2.DOWN
				bodies[i]["pos"] = (lord["pos"] as Vector2) + way * 2.0

# A beaten creature falls over and sinks instead of vanishing.
func _topple(actor: Dictionary, from: Vector2) -> void:
	var body: Node3D = actor["body"]
	JUICE.tint(body, Color(1.0, 1.0, 1.0, 0.6))
	if actor.has("bar"):
		(actor["bar"] as MeshInstance3D).get_parent().visible = false
	var away := (global_of(actor) - from).normalized()
	dying.append({"body": body, "left": 0.6, "slide": away * 5.0})

func _dying(delta: float) -> void:
	for corpse in dying.duplicate():
		corpse["left"] = float(corpse["left"]) - delta
		var body: Node3D = corpse["body"]
		var slide: Vector2 = corpse["slide"]
		body.position += Vector3(slide.x, 0, slide.y) * delta
		corpse["slide"] = slide.move_toward(Vector2.ZERO, 12.0 * delta)
		body.rotation.x = minf(1.5, body.rotation.x + delta * 5.0)
		if float(corpse["left"]) < 0.4:
			JUICE.tint(body, Color(0, 0, 0, 0))
		if float(corpse["left"]) < 0.25:
			body.position.y -= delta * 1.5
			body.scale = body.scale * maxf(0.0, 1.0 - delta * 3.0)
		if float(corpse["left"]) <= 0.0:
			remove_child(body)
			body.queue_free()
			dying.erase(corpse)

func _escorts(delta: float) -> void:
	_strike(hero, 22.0, 2.8, delta)
	for i in range(escorts.size()):
		var escort: Dictionary = escorts[i]
		var at := global_of(escort)
		var goal: Vector2 = global_of(hero) + _slot(i)
		var foe: Variant = _nearest(at, _targets(), 16.0)
		if foe != null:
			var size := 2.8 if lord != null and foe == lord else 1.4
			goal = global_of(foe) + (at - global_of(foe)).normalized() * size
		# Step out of a marked circle before it strikes.
		for warning in warnings:
			if at.distance_to(warning["at"]) < float(warning["radius"]) + 0.5:
				goal = warning["at"] + (at - (warning["at"] as Vector2)).normalized() * (float(warning["radius"]) + 1.5)
				break
		var to := goal - at
		escort["moving"] = to.length() > 0.3
		if to.length() > 60.0:
			set_global(escort, goal)
		elif escort["moving"]:
			set_global(escort, land.resolve(at + to.limit_length(maxf(7.0, SPEEDS[speed_index][1]) * delta), 0.3))
			escort["face"] = atan2(-to.x, -to.y)
		_apply_push(escort, delta)
		_strike(escort, 13.0, 2.4, delta)
		if float(escort["health"]) <= 0.0:
			escorts.remove_at(i)
			_remove(escort)
			return

func spawn(kind: String, at: Vector2) -> Dictionary:
	var model: Node3D = PROPS.warrior(kind == "archer") if kind in ["warrior", "archer"] else MODELS.creature(kind)
	var creature := _actor(model, at, CREATURES[kind]["health"])
	creature["kind"] = kind
	creatures.append(creature)
	return creature

func _creatures(delta: float, region: int) -> void:
	spawn_clock -= delta
	var at_camp: bool = global_of(hero).distance_to(gen.camp_centre()) < 45.0
	var near_arena: bool = global_of(hero).distance_to(gen.arena_centre()) < gen.ARENA_RADIUS + 25.0
	if spawn_clock <= 0.0:
		spawn_clock = 5.0
		if region == 0 and lord == null and not at_camp and not near_arena and guards.is_empty() and creatures.size() < MAX_CREATURES:
			var kind: String = ["hound", "hound", "brute", "wisp"][rng.randi_range(0, 3)]
			spawn(kind, global_of(hero) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(22.0, 34.0))
	for creature in creatures.duplicate():
		var stats: Dictionary = CREATURES[creature["kind"]]
		var at := global_of(creature)
		if at.distance_to(global_of(hero)) > 90.0:
			creatures.erase(creature)
			_remove(creature)
			continue
		_apply_push(creature, delta)
		at = global_of(creature)
		var prey: Variant = _nearest(at, [hero] + escorts, 30.0)
		creature["cooldown"] = maxf(0.0, float(creature["cooldown"]) - delta)
		creature["moving"] = false
		# Guards do not chase far from their altar.
		if creature.has("home") and (prey == null or at.distance_to(creature["home"]) > 40.0):
			var back: Vector2 = (creature["home"] as Vector2) - at
			if back.length() > 9.0:
				creature["moving"] = true
				creature["face"] = atan2(-back.x, -back.y)
				set_global(creature, at + back.normalized() * float(stats["speed"]) * delta)
			continue
		if prey == null:
			continue
		var to: Vector2 = global_of(prey) - at
		creature["face"] = atan2(-to.x, -to.y)
		if float(creature.get("windup", 0.0)) > 0.0:
			creature["windup"] = float(creature["windup"]) - delta
			if float(creature["windup"]) <= 0.0:
				_creature_blow(creature, prey, stats)
		elif to.length() > float(stats["reach"]):
			creature["moving"] = true
			set_global(creature, land.resolve(at + to.normalized() * float(stats["speed"]) * delta, 0.4))
		elif float(creature["cooldown"]) <= 0.0:
			creature["windup"] = WINDUP
			creature["flash"] = WINDUP
			JUICE.tint(creature["body"], Color(1.0, 0.45, 0.05, 0.45))

# The strike at the end of a wind-up: stepping away or dodging avoids it.
func _creature_blow(creature: Dictionary, prey: Dictionary, stats: Dictionary) -> void:
	creature["cooldown"] = 1.4 - WINDUP
	creature["attack"] = 0.4
	if global_of(creature).distance_to(global_of(prey)) > float(stats["reach"]) + 0.8:
		return
	if float(stats["reach"]) > 5.0:
		_bolt(creature["body"].position + Vector3(0, 1.5, 0), prey["body"].position + Vector3(0, 1.1, 0))
	if prey == hero and dodge_time > 0.0:
		_number(hero["body"].position + Vector3(0, 1.6, 0), "Уклон!", Color(0.6, 0.95, 1.0))
		return
	prey["health"] = float(prey["health"]) - float(stats["damage"]) * difficulty
	_recoil(prey, global_of(creature), 3.0)

func _hazards(delta: float) -> void:
	var under := global_of(hero)
	if dodge_time <= 0.0 and gen.lava(under.x, under.y) > 0.5:
		hero["health"] = float(hero["health"]) - 25.0 * delta
	# Wounds close quickly at rest and very slowly in the middle of a fight.
	var rate := 8.0 if lord == null and creatures.is_empty() else 1.5
	for actor in [hero] + escorts:
		actor["health"] = minf(float(actor["max"]), float(actor["health"]) + rate * delta)

func _fall() -> void:
	# Beaten in a far arena, the hero wakes at its edge rather than at the camp.
	var far_away := fight if lord != null else 0
	travel_to(gen.camp_centre() if far_away == 0 else entrance(far_away))
	guards.clear()
	hero["health"] = hero["max"]
	boss_ready_clock = 6.0
	say("Вы пали. Отряд отнёс вас в безопасное место.")

func _remove(actor: Dictionary) -> void:
	var body: Node3D = actor["body"]
	remove_child(body)
	body.queue_free()

func _clear_creatures() -> void:
	for creature in creatures:
		_remove(creature)
	creatures = []
	guards.clear()

# --- effects ------------------------------------------------------------------

func _effect(node: Node3D, at: Vector3, life: float, velocity: Vector3 = Vector3.ZERO) -> void:
	node.position = at
	add_child(node)
	effects.append({"node": node, "left": life, "velocity": velocity})

func _effects(delta: float) -> void:
	for effect in effects.duplicate():
		effect["left"] -= delta
		effect["node"].position += (effect["velocity"] as Vector3) * delta
		if effect.has("grow"):
			var done := clampf(1.0 - float(effect["left"]) / float(effect["life"]), 0.0, 1.0)
			var eased := 1.0 - pow(1.0 - done, 3.0)
			effect["node"].scale = Vector3.ONE * lerpf(effect["grow"].x, effect["grow"].y, eased)
			if effect.has("fade"):
				var material: StandardMaterial3D = effect["fade"]
				material.albedo_color.a = float(effect["alpha"]) * (1.0 - done)
			effect["node"].rotation.y += float(effect.get("spin", 0.0)) * delta
		if float(effect["left"]) <= 0.0:
			effect["node"].queue_free()
			effects.erase(effect)

func _clear_effects() -> void:
	for effect in effects:
		effect["node"].queue_free()
	effects = []
	for corpse in dying:
		remove_child(corpse["body"])
		corpse["body"].queue_free()
	dying = []

# An effect that grows from one size to another and may fade on the way.
func _growing(mesh: Mesh, at: Vector3, colour: Color, life: float, grow: Vector2, spin: float = 0.0, turn: float = 0.0) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var material := JUICE.glow(colour)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.rotation.y = turn
	node.scale = Vector3.ONE * grow.x
	_effect(node, at, life)
	effects.back().merge({"life": life, "grow": grow, "fade": material, "alpha": colour.a, "spin": spin})

func _shockwave(at: Vector3, colour: Color, radius: float) -> void:
	_growing(JUICE.ring_mesh(), at, Color(colour.lightened(0.3), 0.9), 0.35, Vector2(0.3, radius))

# The three cuts of the combo swing right, left, then wide.
func _slash(face: float, step_of_combo: int) -> void:
	var side := -1.0 if step_of_combo == 2 else 1.0
	var big := step_of_combo == COMBO.size()
	var colour := Color(1.0, 0.6, 0.15, 0.85) if big else Color(1.0, 0.95, 0.8, 0.75)
	_growing(JUICE.slash_mesh(), hero["body"].position + Vector3(0, 1.1 if step_of_combo != 2 else 1.4, 0), colour, 0.18, Vector2(0.8, 1.5 if big else 1.1), side * (9.0 if big else 6.0), face - side * 0.5)

func _dust(at: Vector3, count: int) -> void:
	if effects.size() > 30 or quality == "low":
		return
	_burst(at + Vector3(0, 0.1, 0), Color(0.55, 0.48, 0.42), count, 0.35)

func _burst(at: Vector3, colour: Color, count: int, force: float = 1.0) -> void:
	if effects.size() > 40:
		return
	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = count if quality != "low" else maxi(3, count / 3)
	sparks.lifetime = 0.7
	sparks.mesh = MODELS.box(Vector3.ONE * 0.16)
	sparks.material_override = MODELS.material(colour, 2.0)
	sparks.direction = Vector3.UP
	sparks.spread = 80.0
	sparks.initial_velocity_min = 3.0 * force
	sparks.initial_velocity_max = 8.0 * force
	sparks.gravity = Vector3(0, -14, 0)
	_effect(sparks, at, 1.0)
	sparks.emitting = true

func _number(at: Vector3, text: String, colour: Color = Color(1.0, 0.85, 0.35), size: float = 1.0) -> void:
	if effects.size() > 60:
		return
	var label := Label3D.new()
	label.text = text
	label.font_size = 56
	label.outline_size = 14
	label.modulate = colour
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.012
	_effect(label, at + Vector3(rng.randf_range(-0.5, 0.5), 0.8, 0), 0.7, Vector3(0, 2.2, 0))
	# It pops in large and settles.
	effects.back().merge({"life": 0.7, "grow": Vector2(size * 1.45, size)})

func _bolt(from: Vector3, to: Vector3) -> void:
	var bolt := Node3D.new()
	MODELS.part(bolt, MODELS.ball(0.16), Vector3.ZERO, Color(1.0, 0.5, 0.1), 3.0)
	PROPS.halo(bolt, Vector3.ZERO, 1.6, Color(1.0, 0.4, 0.05, 0.6))
	_effect(bolt, from, 0.28, (to - from) / 0.28)

# --- presentation ---------------------------------------------------------------

func _place(delta: float) -> void:
	for actor in actors():
		var at := global_of(actor)
		var body: Node3D = actor["body"]
		var pos: Vector2 = actor["pos"]
		body.position = Vector3(pos.x, gen.height(at.x, at.y), pos.y)
		_pose(actor, body, delta)
		actor["attack"] = maxf(0.0, float(actor.get("attack", 0.0)) - maxf(delta, 0.0))
		if actor["anim"] != null:
			var clip := "Walk" if actor["moving"] else ("Work" if float(actor["attack"]) > 0.0 else "Idle")
			NPC_VISUAL.play(actor["anim"], clip, 5.0)
		else:
			_animate(actor, body)
	for warning in warnings:
		var at: Vector2 = warning["at"]
		var local := at - Vector2(land.origin)
		warning["node"].position = Vector3(local.x, gen.height(at.x, at.y) + 0.15, local.y)
	var focus: Vector3 = hero["body"].position
	var back := 24.0 if lord != null else 13.0
	var offset := Vector3(0, back * (0.62 if lord != null else 0.46), back).rotated(Vector3.UP, camera_yaw)
	var pace: Vector2 = hero.get("vel", Vector2.ZERO)
	lead = lead.lerp(pace * 0.22, minf(1.0, delta * 3.0))
	focus += Vector3(lead.x, 0, lead.y)
	camera.fov = lerpf(camera.fov, 60.0 + clampf((pace.length() - 5.0) * 1.1, 0.0, 9.0) + fov_kick, minf(1.0, delta * 10.0))
	var wanted := focus + offset
	camera.position = wanted if delta <= 0.0 else camera.position.lerp(wanted, minf(1.0, delta * 6.0))
	camera.look_at(focus + Vector3(0, 3.6, 0))
	shake = maxf(0.0, shake - delta * 1.6)
	# Small knocks stay small; big ones are felt.
	var trauma := minf(shake * shake, 1.0)
	camera.h_offset = (sin(clock * 47.0) + sin(clock * 83.0) * 0.5) * trauma * 0.4
	camera.v_offset = (cos(clock * 53.0) + sin(clock * 97.0) * 0.5) * trauma * 0.4
	ash.position = focus + Vector3(0, 9, 0)
	embers.position = focus
	smoke.position = focus
	sites.place(land.origin, gen.height)
	for mark in get_tree().get_nodes_in_group("expedition_landmark"):
		var global: Vector2 = mark.get_meta("global")
		var local := global - Vector2(land.origin)
		mark.position = Vector3(local.x, gen.height(global.x, global.y), local.y)

# Turning, squash, flash and lean, laid over whatever clip is playing.
func _pose(actor: Dictionary, body: Node3D, delta: float) -> void:
	if actor.has("face"):
		body.rotation.y = float(actor["face"]) if delta <= 0.0 else lerp_angle(body.rotation.y, actor["face"], 1.0 - exp(-18.0 * delta))
	var squash := float(actor.get("squash", 0.0))
	actor["squash"] = squash * exp(-14.0 * delta)
	var size := float(actor.get("size", 1.0))
	body.scale = Vector3(size * (1.0 + squash * 0.6), size * (1.0 - squash), size * (1.0 + squash * 0.6))
	if float(actor.get("flash", 0.0)) > 0.0:
		actor["flash"] = float(actor["flash"]) - delta
		if float(actor["flash"]) <= 0.0:
			# A creature still winding up keeps its warning colour.
			JUICE.tint(body, Color(1.0, 0.45, 0.05, 0.45) if float(actor.get("windup", 0.0)) > 0.0 else Color(0, 0, 0, 0))
	var lean := 0.0
	if actor == hero:
		if dodge_time > 0.0:
			lean = -0.6 * sin(PI * dodge_time / DODGE_SECONDS)
		else:
			lean = -minf(0.16, (actor.get("vel", Vector2.ZERO) as Vector2).length() * 0.016)
	elif float(actor.get("windup", 0.0)) > 0.0:
		lean = 0.35 * (1.0 - float(actor["windup"]) / WINDUP)
	elif actor.has("kind"):
		lean = -0.45 * sin(PI * float(actor.get("attack", 0.0)) / 0.4)
	body.rotation.x = lean if delta <= 0.0 else lerpf(body.rotation.x, lean, minf(1.0, delta * 20.0))
	if actor["anim"] == null and actor != lord:
		if actor.get("kind", "") == "wisp":
			body.position.y += sin(clock * 3.0 + float(body.get_instance_id() % 7)) * 0.2
		elif actor["moving"]:
			body.position.y += absf(sin(clock * 9.0)) * 0.09

# Swinging legs and weapon arms for bodies built in code.
func _animate(actor: Dictionary, body: Node3D) -> void:
	var model: Node3D = body
	var stride := sin(clock * 9.0) * 0.6 if actor["moving"] else 0.0
	for side in [-1, 1]:
		var leg: Node3D = model.get_node_or_null("leg%d" % side)
		if leg != null:
			leg.rotation.x = stride * side * (0.5 if str(model.name).begins_with("Boss_") else 1.0)
	for side in [-1, 1]:
		var wing: Node3D = model.get_node_or_null("wing%d" % side)
		if wing != null:
			wing.rotation.z = sin(clock * 2.2) * 0.22 * side
	var arm: Node3D = model.get_node_or_null("arm")
	if arm != null:
		if lord != null and actor == lord:
			arm.rotation.x = -2.3 * sin(PI * swing / 0.6) + sin(clock * 1.5) * 0.08
		else:
			arm.rotation.x = -2.0 * sin(PI * float(actor.get("attack", 0.0)) / 0.4)

func _make_landmarks() -> void:
	var arena := Node3D.new()
	for i in range(14):
		var at: Vector2 = Vector2.from_angle(i * TAU / 14.0) * (float(gen.ARENA_RADIUS) - 1.0)
		MODELS.column(arena, Vector3(at.x, 0, at.y), 7.0 if i % 2 == 0 else 4.0)
		var top := Vector3(at.x, (8.4 if i % 2 == 0 else 5.4), at.y)
		PROPS.fire(arena, top, 0.9)
	# A paved floor crossed by glowing seals.
	var floor_radius: float = gen.ARENA_RADIUS
	MODELS.part(arena, MODELS.cylinder(floor_radius - 2.0, floor_radius - 2.0, 0.1, 48), Vector3(0, 0.03, 0), Color(0.13, 0.1, 0.1))
	for ring in [8.0, 17.0, 26.0]:
		var seal := TorusMesh.new()
		seal.inner_radius = ring - 0.18
		seal.outer_radius = ring
		MODELS.part(arena, seal, Vector3(0, 0.08, 0), Color(0.9, 0.3, 0.04), 1.3)
	for i in range(8):
		var ray := Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0))
		MODELS.part(arena, MODELS.box(Vector3(18.0, 0.04, 0.25)), ray * 17.0 + Vector3(0, 0.1, 0), Color(0.9, 0.3, 0.04), 1.0, Vector3(0, -i * TAU / 8.0, 0))
	heart_light = OmniLight3D.new()
	heart_light.position = Vector3(0, 7, 0)
	heart_light.omni_range = 38.0
	heart_light.light_color = Color(1.0, 0.45, 0.15)
	heart_light.light_energy = 1.6
	arena.add_child(heart_light)
	PROPS.merge(arena)
	_landmark(arena, gen.arena_centre())
	for index in range(1, REGIONS.LIST.size()):
		_make_arena(index)
	var camp := Node3D.new()
	for tent in [Vector3(-7, 0, 3), Vector3(7, 0, 2), Vector3(-5, 0, 10)]:
		MODELS.part(camp, MODELS.cylinder(0.0, 2.2, 2.6, 4), tent + Vector3(0, 1.3, 0), Color(0.55, 0.42, 0.28))
	PROPS.fire(camp, Vector3(0, 0.4, 6), 1.1)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 2.5, 6)
	glow.omni_range = 16.0
	glow.light_color = Color(1.0, 0.55, 0.2)
	glow.light_energy = 1.8
	camp.add_child(glow)
	MODELS.part(camp, MODELS.box(Vector3(0.15, 5, 0.15)), Vector3(4, 2.5, 7), Color(0.3, 0.2, 0.12))
	MODELS.part(camp, MODELS.box(Vector3(1.8, 1.1, 0.06)), Vector3(4.95, 4.3, 7), Color(0.2, 0.5, 1.0))
	PROPS.cart(camp, Vector3(-10, 0, 6), 0.6)
	for at in [Vector3(9, 0, 6), Vector3(9.8, 0, 7), Vector3(-8, 0, 8.5)]:
		PROPS.barrel(camp, at)
	PROPS.crate(camp, Vector3(8.4, 0, 7.8), 0.3)
	PROPS.merge(camp)
	_landmark(camp, gen.camp_centre())
	var falls := Node3D.new()
	PROPS.lava_fall(falls)
	PROPS.merge(falls)
	var fall_at: Vector2 = gen.arena_centre() + Vector2(85, 93)
	_landmark(falls, fall_at)
	for side in [-6.5, 0.0, 6.5]:
		land.solid.append({"at": fall_at + Vector2(side, -2.5), "radius": 4.0})

# The ring of standing stones of one of the six other bosses.
func _make_arena(index: int) -> void:
	var id: String = REGIONS.LIST[index]["id"]
	var colour: Color = BOSSES.LIST[id]["colour"]
	var skin: String = {"frost": "frost/rock", "forest": "forest/ground", "sky": "sky/marble",
		"swamp": "swamp/moss", "crystal": "crystal/ground", "dark": "dark/stone"}[id]
	var stone := TEXTURES.material(skin, Color(1.4, 1.4, 1.4) if id == "forest" else Color.WHITE, 0.35)
	var arena := Node3D.new()
	var radius: float = gen.ARENA_RADIUS
	MODELS.part(arena, MODELS.cylinder(radius - 2.0, radius - 2.0, 0.1, 48), Vector3(0, 0.03, 0), colour).material_override = TEXTURES.material(skin, Color(0.7, 0.7, 0.72), 0.16)
	for i in range(14):
		var at: Vector2 = Vector2.from_angle(i * TAU / 14.0) * (radius - 1.0)
		var tall := 7.0 if i % 2 == 0 else 4.0
		MODELS.part(arena, MODELS.cylinder(0.55, 0.9, tall, 6), Vector3(at.x, tall / 2.0, at.y), colour).material_override = stone
		MODELS.part(arena, MODELS.cylinder(0.0, 0.45, 1.1, 6), Vector3(at.x, tall + 0.6, at.y), colour, 2.0)
		PROPS.halo(arena, Vector3(at.x, tall + 0.8, at.y), 3.0, Color(colour, 0.55))
	for ring in [8.0, 17.0, 26.0]:
		var seal := TorusMesh.new()
		seal.inner_radius = ring - 0.18
		seal.outer_radius = ring
		MODELS.part(arena, seal, Vector3(0, 0.1, 0), colour, 1.2)
	PROPS.merge(arena)
	_landmark(arena, gen.arena_centre(index))

func _landmark(node: Node3D, global: Vector2) -> void:
	node.set_meta("global", global)
	node.add_to_group("expedition_landmark")
	add_child(node)

func _make_sky() -> void:
	camera = Camera3D.new()
	camera.fov = 60.0
	camera.far = 520.0
	sky_material = ShaderMaterial.new()
	sky_material.shader = SKY
	sky_material.set_shader_parameter("grain", STREAMER.grain())
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.62, 0.55, 0.68)
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 0.95
	environment.fog_enabled = true
	environment.fog_density = 0.0045
	environment.fog_light_color = Color(0.45, 0.17, 0.08)
	environment.fog_sky_affect = 0.0
	camera.environment = environment
	add_child(camera)
	camera.current = true
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 145, 0) # low light from beside the volcano
	sun.light_energy = 1.0
	sun.light_color = Color(1.0, 0.74, 0.54)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 48.0
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-55, -40, 0)
	fill.light_energy = 0.35
	fill.light_color = Color(0.6, 0.65, 1.0)
	add_child(fill)
	embers = _drift(90, Color(1.0, 0.55, 0.1, 0.9), 0.07, Vector3(0.3, 1.0, 0.1), 0.4, 1.8)
	smoke = _drift(18, Color(0.08, 0.06, 0.06, 0.18), 1.6, Vector3(1.0, 0.25, 0.2), 0.8, 1.8)
	ash = CPUParticles3D.new()
	ash.amount = 500 if quality != "low" else 160
	ash.lifetime = 2.5
	ash.local_coords = false
	ash.mesh = MODELS.box(Vector3(0.09, 0.09, 0.09))
	ash.material_override = MODELS.material(Color(0.62, 0.55, 0.5, 0.9))
	ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ash.emission_box_extents = Vector3(22, 5, 22)
	ash.direction = Vector3(1, -0.3, 0.2)
	ash.spread = 12.0
	ash.initial_velocity_min = 8.0
	ash.initial_velocity_max = 14.0
	ash.gravity = Vector3(0, -1.5, 0)
	ash.emitting = false
	add_child(ash)
	motes = _drift(110, Color(0.6, 0.8, 1.0), 0.07, Vector3(0.2, 1, 0), 0.2, 0.7)
	motes.emitting = false

# Slow particles floating around the hero.
func _drift(amount: int, colour: Color, size: float, direction: Vector3, slow: float, fast: float) -> CPUParticles3D:
	var cloud := CPUParticles3D.new()
	cloud.amount = amount if quality != "low" else amount / 3
	cloud.lifetime = 5.0
	cloud.preprocess = 5.0
	cloud.local_coords = false
	cloud.mesh = MODELS.ball(size / 2.0) if size > 0.5 else MODELS.box(Vector3.ONE * size)
	cloud.material_override = MODELS.material(colour)
	if size > 0.5:
		cloud.mesh = PROPS.soft_puff(size * 2.0, colour)
		cloud.material_override = null
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cloud.emission_box_extents = Vector3(28, 2.5, 28)
	cloud.direction = direction
	cloud.spread = 25.0
	cloud.gravity = Vector3.ZERO
	cloud.initial_velocity_min = slow
	cloud.initial_velocity_max = fast
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cloud)
	return cloud

func banner(text: String, colour: Color) -> void:
	banner_label.text = text
	banner_label.add_theme_color_override("font_color", colour.lightened(0.35))
	banner_label.pivot_offset = banner_label.size / 2.0
	banner_label.scale = Vector2.ONE * 2.0
	banner_label.modulate.a = 1.0
	var tween := banner_label.create_tween()
	tween.tween_property(banner_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(1.2)
	tween.tween_property(banner_label, "modulate:a", 0.0, 0.5)

func say(text: String, seconds: float = 5.0) -> void:
	message.text = text
	message_clock = seconds

func _button(text: String, at: Vector2, size: Vector2, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.position = at
	button.custom_minimum_size = size
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	JUICE.bouncy(button)
	hud.add_child(button)
	return button

func _text(at: Vector2, width: float) -> Label:
	var label := Label.new()
	label.position = at
	label.size = Vector2(width, 0)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_font_size_override("font_size", 20)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(label)
	return label

func _bar(at: Vector2, size: Vector2, colour: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.position = at
	bar.size = size
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = colour
	bar.add_theme_stylebox_override("fill", fill)
	hud.add_child(bar)
	return bar

func _make_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 5
	add_child(hud)
	hurt_veil = ColorRect.new()
	hurt_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_veil.color = Color(0.75, 0.04, 0.0, 0.0)
	hurt_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hurt_veil)
	info = _text(Vector2(20, 14), 700)
	quest_label = _text(Vector2(20, 102), 440)
	quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	quest_label.add_theme_font_size_override("font_size", 18)
	minimap = MINIMAP.new()
	minimap.run = self
	minimap.position = Vector2(1090, 86)
	minimap.size = Vector2(170, 170)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(minimap)
	use_bar = _bar(Vector2(490, 560), Vector2(300, 22), Color(1.0, 0.75, 0.2))
	use_bar.visible = false
	message = _text(Vector2(240, 150), 800)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hero_ghost = _bar(Vector2(20, 76), Vector2(320, 18), Color(1.0, 0.9, 0.7))
	hero_bar = _bar(Vector2(20, 76), Vector2(320, 18), Color(0.2, 0.7, 0.3))
	hero_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	boss_label = _text(Vector2(390, 84), 500)
	boss_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.4))
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_ghost = _bar(Vector2(340, 116), Vector2(600, 24), Color(1.0, 0.85, 0.6))
	boss_ghost.visible = false
	boss_bar = _bar(Vector2(340, 116), Vector2(600, 24), Color(0.85, 0.22, 0.08))
	boss_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	boss_bar.visible = false
	boss_label.visible = false
	_button("В деревню", Vector2(1110, 12), Vector2(154, 68), leave)
	_button("В лагерь", Vector2(950, 12), Vector2(150, 68), func(): travel_to(gen.camp_centre()))
	speed_button = _button(SPEEDS[speed_index][0], Vector2(930, 616), Vector2(150, 80), _next_speed)
	dodge_button = _button("Уклон", Vector2(1100, 590), Vector2(160, 106), dodge)
	attack_button = _button("Удар", Vector2(1100, 466), Vector2(160, 106), attack)
	# It answers the moment the thumb lands, not when it lifts.
	attack_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_cooldown_shade(dodge_button)
	_cooldown_shade(attack_button)
	banner_label = _text(Vector2(240, 230), 800)
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.add_theme_font_size_override("font_size", 44)
	banner_label.add_theme_constant_override("outline_size", 10)
	banner_label.modulate.a = 0.0
	_button("Звук", Vector2(790, 12), Vector2(150, 68), func(): sound.toggle())
	_button("Боссы", Vector2(1110, 272), Vector2(150, 72), func(): travel_panel.visible = not travel_panel.visible)
	_make_travel_panel()
	var edges := SCREEN_FIT.insets(get_viewport().get_visible_rect().size.x)
	SCREEN_FIT.fit(hud, edges)
	var stick := STICK.new()
	stick.run = self
	stick.inset = edges.x
	hud.add_child(stick)

# A shade that drains off a button while it recharges.
func _cooldown_shade(button: Button) -> void:
	var shade := ColorRect.new()
	shade.name = "Cooldown"
	shade.color = Color(0, 0, 0, 0.45)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.anchor_top = 1.0
	button.add_child(shade)

func _make_travel_panel() -> void:
	travel_panel = VBoxContainer.new()
	travel_panel.position = Vector2(400, 140)
	travel_panel.visible = false
	hud.add_child(travel_panel)
	for index in range(REGIONS.LIST.size()):
		var button := Button.new()
		button.text = "%s — %s" % [REGIONS.title(index), REGIONS.LIST[index]["boss"]]
		button.custom_minimum_size = Vector2(480, 60)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(visit_boss.bind(index))
		travel_panel.add_child(button)

func _next_speed() -> void:
	speed_index = (speed_index + 1) % SPEEDS.size()
	speed_button.text = SPEEDS[speed_index][0]

# The Ashen Lands have their quest; elsewhere the goal is the local boss.
func quest_now() -> Dictionary:
	var index := arena_index()
	if index == 0:
		return sites.quest(progress)
	var done: bool = progress.artifacts.has(REGIONS.LIST[index]["id"])
	return {"text": ("Повторить бой: %s" if done else "Победить: %s") % REGIONS.LIST[index]["boss"], "target": gen.arena_centre(index)}

func _update_hud(region: int) -> void:
	hud_clock -= frame_delta
	var redraw := hud_clock <= 0.0
	if redraw:
		hud_clock = 0.1
	var at := global_of(hero)
	var to_arena: Vector2 = gen.arena_centre(arena_index()) - at
	if redraw:
		info.text = "%s · %.1f, %.1f км · отряд %d · арена %d м · %d FPS" % [REGIONS.title(region), at.x / 1000.0, -at.y / 1000.0, escorts.size(), int(to_arena.length()), Engine.get_frames_per_second()]
	if redraw:
		var quest: Dictionary = quest_now()
		quest_label.text = "Цель: %s (%d м)" % [quest["text"], int(at.distance_to(quest["target"]))]
	var lost := last_health - float(hero["health"])
	last_health = hero["health"]
	var veil: float = hurt_veil.color.a
	veil = maxf(veil * 0.88, clampf(lost / 60.0, 0.0, 0.4))
	if float(hero["health"]) < float(hero["max"]) * 0.3:
		veil = maxf(veil, 0.12 + 0.06 * sin(clock * 6.0))
	hurt_veil.color.a = veil
	if redraw:
		minimap.queue_redraw()
	hero_bar.max_value = hero["max"]
	hero_bar.value = hero["health"]
	if lost > 4.0:
		_number(hero["body"].position + Vector3(0, 1.4, 0), "-%d" % int(lost), Color(1.0, 0.3, 0.25), 1.2)
	hero_ghost.max_value = hero["max"]
	hero_ghost.value = maxf(float(hero["health"]), move_toward(float(hero_ghost.value), float(hero["health"]), float(hero["max"]) * 0.45 * frame_delta))
	(dodge_button.get_node("Cooldown") as ColorRect).anchor_top = 1.0 - clampf(dodge_cooldown, 0.0, 1.0)
	(attack_button.get_node("Cooldown") as ColorRect).anchor_top = 1.0 - clampf(attack_cooldown / attack_wait, 0.0, 1.0)
	attack_button.text = "Удар %s" % "•".repeat(combo) if combo_left > 0.0 else "Удар"
	if lord != null:
		boss_ghost.value = maxf(mind.health, move_toward(float(boss_ghost.value), mind.health, mind.max_health * 0.2 * frame_delta))
		boss_bar.value = mind.health
		boss_label.text = "%s · фаза %d из 3" % [REGIONS.LIST[fight]["boss"], mind.phase]

func leave() -> void:
	end_fight()
	var at := global_of(hero)
	progress.position = [at.x, at.y]
	progress.save_state()
	left.emit()

# Left half of the screen moves, right half turns the camera.
func _unhandled_input(event: InputEvent) -> void:
	var half := get_viewport().get_visible_rect().size.x / 2.0
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x < half and stick_finger < 0:
			stick_finger = event.index
			stick_start = event.position
		elif event.pressed and event.position.x >= half:
			look_finger = event.index
		elif not event.pressed and event.index == stick_finger:
			stick_finger = -1
			move_input = Vector2.ZERO
		elif not event.pressed and event.index == look_finger:
			look_finger = -1
	elif event is InputEventScreenDrag:
		if event.index == stick_finger:
			move_input = ((event.position - stick_start) / STICK.REACH).limit_length(1.0)
		elif event.index == look_finger:
			camera_yaw -= event.relative.x * 0.006
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_SPACE:
		dodge()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_J:
		attack()

func _input(event: InputEvent) -> void:
	# A second finger does not press ordinary buttons, so dodge is handled here.
	if event is InputEventScreenTouch and event.pressed and event.index > 0:
		if attack_button.get_global_rect().has_point(event.position):
			attack()
		elif dodge_button.get_global_rect().has_point(event.position):
			dodge()
		elif speed_button.get_global_rect().has_point(event.position):
			_next_speed()

func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	# A heavy blow holds the world still for a few frames.
	if hitstop > 0.0:
		hitstop -= delta
		delta *= 0.08
	step(delta)
