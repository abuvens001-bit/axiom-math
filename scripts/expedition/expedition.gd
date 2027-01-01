extends Node3D
# Walking the world: the hero and escort, creatures, ash storms, the arena and
# the on-screen controls. step() advances one frame, so tests can drive it.

signal left

const REGIONS = preload("res://scripts/expedition/regions.gd")
const GENERATOR = preload("res://scripts/expedition/generator.gd")
const STREAMER = preload("res://scripts/expedition/streamer.gd")
const MODELS = preload("res://scripts/expedition/models.gd")
const BOSS = preload("res://scripts/expedition/boss.gd")
const NPC_VISUAL = preload("res://scripts/npc_visual.gd")
const SPEEDS := [["Шаг", 1.4], ["Бег", 5.0], ["Верхом", 12.0]]
const CREATURES := {
	"hound": {"health": 55.0, "damage": 8.0, "speed": 4.2, "reach": 1.6},
	"brute": {"health": 160.0, "damage": 18.0, "speed": 2.2, "reach": 2.2},
	"wisp": {"health": 40.0, "damage": 6.0, "speed": 3.0, "reach": 11.0},
}
const MAX_CREATURES := 7
const MAX_ESCORT := 8
const HERO_HEALTH := 220.0
const STORM := {"calm": 50.0, "warning": 8.0, "storm": 22.0}
const SHIFT_AT := 384.0

var progress
var world_seed := 1
var soldiers := 0 # the village army that came along
var difficulty := 1.0

var gen
var land
var hero: Dictionary
var escorts: Array = []
var creatures: Array = []
var warnings: Array = []
var lord: Variant = null # the boss actor while the fight lasts
var mind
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
	land = STREAMER.new()
	land.gen = gen
	add_child(land)
	_make_sky()
	_make_hud()
	var start: Vector2 = gen.camp_centre()
	if progress.position != null:
		start = Vector2(float(progress.position[0]), float(progress.position[1]))
	hero = _actor(_character("elite_commander"), start, HERO_HEALTH)
	for i in range(clampi(3 + soldiers, 3, MAX_ESCORT)):
		escorts.append(_actor(_character("common_knight"), start + _slot(i), 120.0))
	_make_landmarks()
	travel_to(start)
	say("Поход начат. Арена Пепельного Владыки к северу от лагеря.")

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

# Moves everyone somewhere at once and builds the ground there.
func travel_to(at: Vector2) -> void:
	at = at.clamp(Vector2.ONE * (-REGIONS.HALF + 500.0), Vector2.ONE * (REGIONS.HALF - 500.0))
	end_fight()
	_clear_creatures()
	_shift(Vector2i(at) - land.origin)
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
	camera.position -= Vector3(by.x, 0, by.y)

func step(delta: float) -> void:
	dodge_time = maxf(0.0, dodge_time - delta)
	dodge_cooldown = maxf(0.0, dodge_cooldown - delta)
	boss_ready_clock = maxf(0.0, boss_ready_clock - delta)
	message_clock -= delta
	if message_clock <= 0.0:
		message.text = ""
	_move_hero(delta)
	land.update(global_of(hero), 1)
	var region: int = REGIONS.index_at(global_of(hero).x, global_of(hero).y)
	if progress.discover(region):
		say("Открыт новый регион: " + REGIONS.title(region))
	_weather(delta, region)
	_arena(delta)
	_escorts(delta)
	_creatures(delta, region)
	_warnings(delta)
	_hazards(delta)
	if float(hero["health"]) <= 0.0:
		_fall()
	if (hero["pos"] as Vector2).length() > SHIFT_AT:
		_shift(Vector2i(hero["pos"] as Vector2))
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
	if dodge_time > 0.0:
		pace = 14.0
	hero["moving"] = input.length() > 0.1
	if hero["moving"]:
		var at: Vector2 = land.resolve(global_of(hero) + input * pace * delta, 0.4)
		set_global(hero, at.clamp(Vector2.ONE * (-REGIONS.HALF + 500.0), Vector2.ONE * (REGIONS.HALF - 500.0)))
		hero["body"].rotation.y = atan2(-input.x, -input.y)

func dodge() -> void:
	if dodge_cooldown <= 0.0:
		dodge_time = 0.25
		dodge_cooldown = 1.0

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
	var fog := 0.022 if here else (0.006 if region == 0 else 0.002)
	environment.fog_density = lerpf(environment.fog_density, fog, minf(1.0, delta * 1.5))
	var sky := Color(0.22, 0.15, 0.12) if region == 0 else Color(0.5, 0.65, 0.8)
	if region >= 1:
		sky = (REGIONS.LIST[region]["high"] as Color).darkened(0.3)
	environment.background_color = environment.background_color.lerp(sky, minf(1.0, delta))
	environment.fog_light_color = environment.background_color
	if here and not sheltered() and lord == null:
		hero["health"] = float(hero["health"]) - 3.0 * delta

# --- the arena ---------------------------------------------------------------

func _arena(delta: float) -> void:
	var centre: Vector2 = gen.arena_centre()
	var distance := global_of(hero).distance_to(centre)
	if lord == null:
		if distance < gen.ARENA_RADIUS - 8.0 and boss_ready_clock <= 0.0:
			if progress.researched.has("ashen"):
				begin_fight()
			else:
				say("Сначала изучите Пепельные земли (панель «Мир» в деревне).")
		return
	if distance > gen.ARENA_RADIUS + 12.0:
		end_fight()
		say("Вы покинули арену. Владыка восстановил силы.")
		return
	var order: Dictionary = mind.think(delta, global_of(lord), global_of(hero), centre, gen.ARENA_RADIUS)
	for warning in order["warnings"]:
		add_warning(warning)
	for kind in order["summon"]:
		if creatures.size() < 3: # a few servants at a time
			spawn(kind, global_of(lord) + Vector2.from_angle(rng.randf() * TAU) * 5.0)
	var to: Vector2 = global_of(hero) - global_of(lord)
	lord["body"].rotation.y = atan2(-to.x, -to.y)
	if to.length() > mind.REACH:
		set_global(lord, global_of(lord) + to.normalized() * (1.6 + mind.phase * 0.4) * delta)

func begin_fight() -> void:
	if lord != null:
		return
	_clear_creatures()
	mind = BOSS.new()
	mind.setup(difficulty, escorts.size(), world_seed + progress.victories)
	lord = _actor(MODELS.ash_lord(), gen.arena_centre(), mind.max_health)
	boss_bar.max_value = mind.max_health
	boss_bar.visible = true
	boss_label.visible = true
	say("Пепельный Владыка пробудился!")

func end_fight() -> void:
	if lord == null:
		return
	_remove(lord)
	lord = null
	boss_bar.visible = false
	boss_label.visible = false
	boss_ready_clock = 6.0
	for warning in warnings:
		warning["node"].queue_free()
	warnings = []

func damage_lord(amount: float) -> void:
	if lord == null:
		return
	if mind.hurt(amount):
		say("Фаза %d: %s" % [mind.phase, mind.NAMES[mind.phase - 1]])
		lord["body"].scale = Vector3.ONE * (1.0 + 0.08 * (mind.phase - 1))
	lord["health"] = mind.health
	if mind.health <= 0.0:
		var result: Dictionary = progress.claim_victory("ashen")
		end_fight()
		_clear_creatures()
		say("Победа! " + ("Получено Сердце Вулкана: урон армии +15%." if result["first"] else "Награда за повторное испытание получена."), 8.0)

func add_warning(warning: Dictionary) -> void:
	var node := Node3D.new()
	MODELS.part(node, MODELS.cylinder(warning["radius"], warning["radius"], 0.12, 24), Vector3.ZERO, Color(1.0, 0.15, 0.05, 0.45))
	add_child(node)
	warnings.append({"at": warning["at"], "radius": warning["radius"], "left": warning["delay"], "damage": warning["damage"], "node": node})

func _warnings(delta: float) -> void:
	for warning in warnings.duplicate():
		warning["left"] -= delta
		if float(warning["left"]) > 0.0:
			continue
		for actor in [hero] + escorts:
			if global_of(actor).distance_to(warning["at"]) < float(warning["radius"]):
				if actor == hero and dodge_time > 0.0:
					continue
				# Guards take less, so that a long fight does not strip the escort.
				actor["health"] = float(actor["health"]) - float(warning["damage"]) * (1.0 if actor == hero else 0.12)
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
	if lord != null and target == lord:
		damage_lord(damage)
		return
	target["health"] = float(target["health"]) - damage
	if float(target["health"]) <= 0.0:
		creatures.erase(target)
		_remove(target)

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
			escort["body"].rotation.y = atan2(-to.x, -to.y)
		_strike(escort, 13.0, 2.4, delta)
		if float(escort["health"]) <= 0.0:
			escorts.remove_at(i)
			_remove(escort)
			return

func spawn(kind: String, at: Vector2) -> Dictionary:
	var creature := _actor(MODELS.creature(kind), at, CREATURES[kind]["health"])
	creature["kind"] = kind
	creatures.append(creature)
	return creature

func _creatures(delta: float, region: int) -> void:
	spawn_clock -= delta
	var at_camp: bool = global_of(hero).distance_to(gen.camp_centre()) < 45.0
	var near_arena: bool = global_of(hero).distance_to(gen.arena_centre()) < gen.ARENA_RADIUS + 25.0
	if spawn_clock <= 0.0:
		spawn_clock = 5.0
		if region == 0 and lord == null and not at_camp and not near_arena and creatures.size() < MAX_CREATURES:
			var kind: String = ["hound", "hound", "brute", "wisp"][rng.randi_range(0, 3)]
			spawn(kind, global_of(hero) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(22.0, 34.0))
	for creature in creatures.duplicate():
		var stats: Dictionary = CREATURES[creature["kind"]]
		var at := global_of(creature)
		if at.distance_to(global_of(hero)) > 90.0:
			creatures.erase(creature)
			_remove(creature)
			continue
		var prey: Variant = _nearest(at, [hero] + escorts, 30.0)
		creature["cooldown"] = maxf(0.0, float(creature["cooldown"]) - delta)
		if prey == null:
			continue
		var to: Vector2 = global_of(prey) - at
		creature["body"].rotation.y = atan2(-to.x, -to.y)
		if to.length() > float(stats["reach"]):
			set_global(creature, land.resolve(at + to.normalized() * float(stats["speed"]) * delta, 0.4))
		elif float(creature["cooldown"]) <= 0.0:
			creature["cooldown"] = 1.4
			if not (prey == hero and dodge_time > 0.0):
				prey["health"] = float(prey["health"]) - float(stats["damage"]) * difficulty

func _hazards(delta: float) -> void:
	if dodge_time <= 0.0 and land.inside(global_of(hero), "lava"):
		hero["health"] = float(hero["health"]) - 25.0 * delta
	# Wounds close quickly at rest and very slowly in the middle of a fight.
	var rate := 8.0 if lord == null and creatures.is_empty() else 1.5
	for actor in [hero] + escorts:
		actor["health"] = minf(float(actor["max"]), float(actor["health"]) + rate * delta)

func _fall() -> void:
	travel_to(gen.camp_centre())
	hero["health"] = hero["max"]
	boss_ready_clock = 6.0
	say("Вы пали. Отряд отнёс вас в лагерь.")

func _remove(actor: Dictionary) -> void:
	var body: Node3D = actor["body"]
	remove_child(body)
	body.queue_free()

func _clear_creatures() -> void:
	for creature in creatures:
		_remove(creature)
	creatures = []

# --- presentation ---------------------------------------------------------------

func _place(delta: float) -> void:
	for actor in actors():
		var at := global_of(actor)
		var body: Node3D = actor["body"]
		var pos: Vector2 = actor["pos"]
		body.position = Vector3(pos.x, gen.height(at.x, at.y), pos.y)
		if actor["anim"] != null:
			NPC_VISUAL.play(actor["anim"], "Walk" if actor["moving"] else "Idle", 5.0)
	for warning in warnings:
		var at: Vector2 = warning["at"]
		var local := at - Vector2(land.origin)
		warning["node"].position = Vector3(local.x, gen.height(at.x, at.y) + 0.15, local.y)
	var focus: Vector3 = hero["body"].position
	var back := 24.0 if lord != null else 13.0
	var offset := Vector3(0, back * 0.75, back).rotated(Vector3.UP, camera_yaw)
	var wanted := focus + offset
	camera.position = wanted if delta <= 0.0 else camera.position.lerp(wanted, minf(1.0, delta * 6.0))
	camera.look_at(focus + Vector3(0, 2.0 if lord != null else 1.2, 0))
	ash.position = focus + Vector3(0, 9, 0)
	for mark in get_tree().get_nodes_in_group("expedition_landmark"):
		var global: Vector2 = mark.get_meta("global")
		var local := global - Vector2(land.origin)
		mark.position = Vector3(local.x, gen.height(global.x, global.y), local.y)

func _make_landmarks() -> void:
	var arena := Node3D.new()
	for i in range(14):
		var at: Vector2 = Vector2.from_angle(i * TAU / 14.0) * (float(gen.ARENA_RADIUS) - 1.0)
		MODELS.column(arena, Vector3(at.x, 0, at.y), 7.0 if i % 2 == 0 else 4.0)
		MODELS.part(arena, MODELS.ball(0.5), Vector3(at.x, (8.4 if i % 2 == 0 else 5.4), at.y), MODELS.EMBER, 2.5)
	MODELS.part(arena, MODELS.cylinder(9.0, 9.0, 0.1, 40), Vector3(0, 0.06, 0), Color(0.16, 0.09, 0.07))
	_landmark(arena, gen.arena_centre())
	var camp := Node3D.new()
	for tent in [Vector3(-7, 0, 3), Vector3(7, 0, 2), Vector3(-5, 0, 10)]:
		MODELS.part(camp, MODELS.cylinder(0.0, 2.2, 2.6, 4), tent + Vector3(0, 1.3, 0), Color(0.55, 0.42, 0.28))
	MODELS.part(camp, MODELS.cylinder(0.0, 0.5, 1.2, 6), Vector3(0, 0.6, 6), MODELS.EMBER, 3.0)
	MODELS.part(camp, MODELS.box(Vector3(0.15, 5, 0.15)), Vector3(4, 2.5, 7), Color(0.3, 0.2, 0.12))
	MODELS.part(camp, MODELS.box(Vector3(1.8, 1.1, 0.06)), Vector3(4.95, 4.3, 7), Color(0.2, 0.5, 1.0))
	_landmark(camp, gen.camp_centre())

func _landmark(node: Node3D, global: Vector2) -> void:
	node.set_meta("global", global)
	node.add_to_group("expedition_landmark")
	add_child(node)

func _make_sky() -> void:
	camera = Camera3D.new()
	camera.fov = 60.0
	camera.far = 520.0
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.22, 0.15, 0.12)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.68, 0.66)
	environment.ambient_light_energy = 0.7
	environment.fog_enabled = true
	environment.fog_density = 0.006
	environment.fog_light_color = environment.background_color
	environment.fog_sky_affect = 0.0
	camera.environment = environment
	add_child(camera)
	camera.current = true
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.1
	sun.light_color = Color(1.0, 0.86, 0.72)
	add_child(sun)
	ash = CPUParticles3D.new()
	ash.amount = 500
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
	info = _text(Vector2(20, 14), 700)
	message = _text(Vector2(240, 150), 800)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hero_bar = _bar(Vector2(20, 76), Vector2(320, 18), Color(0.2, 0.7, 0.3))
	boss_label = _text(Vector2(390, 84), 500)
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_bar = _bar(Vector2(340, 116), Vector2(600, 24), Color(0.85, 0.22, 0.08))
	boss_bar.visible = false
	boss_label.visible = false
	_button("В деревню", Vector2(1110, 16), Vector2(150, 56), leave)
	_button("В лагерь", Vector2(950, 16), Vector2(150, 56), func(): travel_to(gen.camp_centre()))
	speed_button = _button(SPEEDS[speed_index][0], Vector2(950, 622), Vector2(150, 74), _next_speed)
	_button("Уклон", Vector2(1110, 622), Vector2(150, 74), dodge)

func _next_speed() -> void:
	speed_index = (speed_index + 1) % SPEEDS.size()
	speed_button.text = SPEEDS[speed_index][0]

func _update_hud(region: int) -> void:
	var at := global_of(hero)
	var to_arena: Vector2 = gen.arena_centre() - at
	info.text = "%s · %.1f, %.1f км · отряд %d · до арены %d м" % [REGIONS.title(region), at.x / 1000.0, -at.y / 1000.0, escorts.size(), int(to_arena.length())]
	hero_bar.max_value = hero["max"]
	hero_bar.value = hero["health"]
	if lord != null:
		boss_bar.value = mind.health
		boss_label.text = "Пепельный Владыка · фаза %d из 3" % mind.phase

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
			move_input = ((event.position - stick_start) / 90.0).limit_length(1.0)
		elif event.index == look_finger:
			camera_yaw -= event.relative.x * 0.006
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_SPACE:
		dodge()

func _input(event: InputEvent) -> void:
	# A second finger does not press ordinary buttons, so dodge is handled here.
	if event is InputEventScreenTouch and event.pressed and event.index > 0 and Rect2(1110, 622, 150, 74).has_point(event.position):
		dodge()

func _process(delta: float) -> void:
	step(minf(delta, 0.1))
