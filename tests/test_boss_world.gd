extends SceneTree
# The 100 km world, the Ashen Lands and the Ash Lord, driven through the real game.

const REGIONS = preload("res://scripts/expedition/regions.gd")
const GENERATOR = preload("res://scripts/expedition/generator.gd")
const BOSS = preload("res://scripts/expedition/boss.gd")
const PROGRESS = preload("res://scripts/expedition/progress.gd")
const SAVE_CODEC = preload("res://scripts/npc_save_codec.gd")

var failures := 0

func _check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok:
		failures += 1
		push_error(what)

func _initialize() -> void:
	call_deferred("_run")

func _clear_saves() -> void:
	var directory := DirAccess.open(SAVE_CODEC.SAVE_DIR)
	if directory != null:
		for file in directory.get_files():
			directory.remove(file)

func _marked(run, spot: Vector2) -> bool:
	return run.warnings.any(func(w): return spot.distance_to(w["at"]) < float(w["radius"]) + 0.6)

# A simple player: stays near the boss and, if careful, leaves marked circles.
func _fight(run, careful: bool) -> Dictionary:
	run.begin_fight()
	var phases := {}
	var seconds := 0.0
	var falls := 0
	while run.lord != null and seconds < 400.0:
		var at: Vector2 = run.global_of(run.hero)
		var goal: Vector2 = run.global_of(run.lord)
		goal += (at - goal).normalized() * 2.4
		if careful:
			if _marked(run, at) or _marked(run, goal):
				# The closest unmarked spot, looking in widening circles.
				var found := false
				for ring in range(1, 9):
					for i in range(16):
						var spot := at + Vector2.from_angle(i * TAU / 16.0) * (ring * 1.5)
						if not found and not _marked(run, spot):
							goal = spot
							found = true
				if run.warnings.any(func(w): return at.distance_to(w["at"]) < float(w["radius"]) and float(w["left"]) < 0.25):
					run.dodge()
		var to := goal - at
		run.move_input = to.limit_length(1.0)
		phases[run.mind.phase] = true
		var health: float = run.hero["health"]
		run.step(0.05)
		if float(run.hero["health"]) > health + 50.0:
			falls += 1
		seconds += 0.05
	run.move_input = Vector2.ZERO
	return {"boss_left": run.mind.health, "phases": phases.size(), "seconds": seconds, "falls": falls, "health": run.hero["health"], "escorts": run.escorts.size()}

func _run() -> void:
	_clear_saves()
	# The map: 100 km across, seven regions around the home lands.
	_check(is_equal_approx(REGIONS.HALF * 2.0, 100000.0), "the world is 100 km across")
	var found := {}
	for i in range(REGIONS.LIST.size()):
		for distance in [3000.0, 20000.0, 49000.0]:
			var at := REGIONS.point(i, distance)
			_check(REGIONS.index_at(at.x, at.y) == i, "region %s holds the point %d km out" % [REGIONS.LIST[i]["id"], int(distance / 1000)])
		found[i] = true
	_check(found.size() == 7 and REGIONS.index_at(0, 0) == REGIONS.HOME, "seven regions and home")
	var first = GENERATOR.new()
	first.setup(5)
	var second = GENERATOR.new()
	second.setup(5)
	var same := true
	var steepest := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in range(4000):
		var x := rng.randf_range(-49000.0, 49000.0)
		var z := rng.randf_range(-49000.0, 49000.0)
		same = same and first.height(x, z) == second.height(x, z)
		steepest = maxf(steepest, absf(first.height(x + 0.5, z) - first.height(x, z)))
	_check(same, "the same seed gives the same ground")
	_check(steepest < 3.0, "no cliffs or holes between neighbouring points (steepest %.2f m)" % steepest)

	# The village leads into the expedition and back.
	var world: Node = load("res://main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.set_process(false)
	world.gold = 100
	world.food = 100
	_check(world.research_region().begins_with("Не хватает"), "research needs resources")
	world.gold = 500
	world.food = 300
	world.research_region()
	_check(world.expedition_progress.researched.has("ashen") and world.gold == 380 and world.food == 240, "research is paid once")
	world.command_ui.toggle("world")
	world.start_expedition()
	await process_frame
	var run = world.expedition
	run.set_process(false)
	_check(run != null and not world.visible and world.process_mode == Node.PROCESS_MODE_DISABLED, "the village stands still during the expedition")
	_check(run.land.chunks.size() == 81, "only the chunks around the hero exist (%d)" % run.land.chunks.size())
	run.step(0.05)
	_check(world.expedition_progress.discovered.has("ashen"), "walking in discovers the region")

	# Walking moves the hero; the zero point follows.
	var before: Vector2 = run.global_of(run.hero)
	run.move_input = Vector2(0, -1)
	for i in range(100):
		run.step(0.05)
	var walked: float = before.distance_to(run.global_of(run.hero))
	_check(walked > 10.0, "the hero walks (%.1f m in 5 s)" % walked)
	run.move_input = Vector2.ZERO

	# Far travel: 45 km out, with small coordinates and a bounded number of chunks.
	var far := REGIONS.point(3, 45000.0)
	run.travel_to(far)
	run.step(0.05)
	_check(run.global_of(run.hero).distance_to(far) < 5.0, "the hero reaches 45 km from home")
	_check((run.hero["pos"] as Vector2).length() < 500.0 and run.hero["body"].position.length() < 600.0, "scene coordinates stay small there")
	_check(run.land.chunks.size() == 81, "memory does not grow with distance (%d chunks)" % run.land.chunks.size())
	before = run.global_of(run.hero)
	run.speed_index = 2
	run.move_input = Vector2(1, 0)
	var shifted: Vector2i = run.land.origin
	for i in range(800):
		run.step(0.05)
	_check(run.land.origin != shifted, "the zero point shifts while riding")
	_check(run.global_of(run.hero).x - before.x > 300.0 and run.land.chunks.size() <= 81, "a long ride keeps streaming")
	run.move_input = Vector2.ZERO
	run.speed_index = 1
	run.travel_to(Vector2(80000, 0))
	_check(run.global_of(run.hero).x <= REGIONS.HALF, "the edge of the world holds")

	# The Ashen Lands.
	run.travel_to(run.gen.arena_centre() + Vector2(0, 250))
	var shelters := 0
	var lava := 0
	var solid := 0
	for entry in run.land.chunks.values():
		shelters += entry["shelters"].size()
		lava += entry["lava"].size()
		solid += entry["obstacles"].size()
	_check(lava > 0 and solid > 50, "lava and solid scenery are placed (%d lava, %d solid, %d ruins)" % [lava, solid, shelters])
	var obstacle: Dictionary = run.land.around(run.global_of(run.hero), "obstacles")[0]
	_check(run.land.resolve(obstacle["at"], 0.4).distance_to(obstacle["at"]) >= float(obstacle["radius"]), "solid things push the hero out")
	run.weather = "calm"
	run.weather_clock = 0.01
	run.step(0.05)
	run.weather_clock = 0.01
	run.step(0.05)
	_check(run.weather == "storm" and run.ash.emitting, "an ash storm follows the warning")
	for i in range(900):
		run.hero["health"] = run.hero["max"]
		run.step(0.05)
	_check(not run.creatures.is_empty(), "creatures come hunting (%d)" % run.creatures.size())
	for kind in ["hound", "brute", "wisp"]:
		var beast: Dictionary = run.spawn(kind, run.global_of(run.hero) + Vector2(6, 0))
		for i in range(400):
			run.hero["health"] = run.hero["max"]
			run.step(0.05)
			if not run.creatures.has(beast):
				break
		_check(not run.creatures.has(beast), "the %s can be killed" % kind)

	# The Ash Lord.
	var boss = BOSS.new()
	boss.setup(1.0, 3, 1)
	_check(boss.phase == 1 and boss.hurt(boss.max_health * 0.4) and boss.phase == 2 and boss.hurt(boss.max_health * 0.3) and boss.phase == 3, "three phases by health")
	run.travel_to(run.gen.camp_centre())
	run.difficulty = 1.0
	run.progress.researched.erase("ashen")
	run.travel_to(run.gen.arena_centre())
	run.step(0.05)
	_check(run.lord == null, "the arena stays asleep without research")
	run.progress.researched.append("ashen")
	run.boss_ready_clock = 0.0
	run.step(0.05)
	_check(run.lord != null, "stepping into the arena wakes the Ash Lord")
	run.end_fight()
	run.travel_to(run.gen.arena_centre() + Vector2(0, 15))
	var careless: Dictionary = _fight(run, false)
	print("BOSS careless ", careless)
	run.end_fight()
	run.progress.artifacts.clear()
	run.progress.victories = 0
	run.progress.owed = {}
	run.travel_to(run.gen.arena_centre() + Vector2(0, 15))
	run.hero["health"] = run.hero["max"]
	var careful: Dictionary = _fight(run, true)
	print("BOSS careful ", careful)
	_check(run.progress.victories == 1 and careful["falls"] == 0, "a careful player wins")
	_check(careful["phases"] == 3 and careful["seconds"] > 25.0, "the fight goes through three phases (%.0f s)" % careful["seconds"])
	_check(careless["falls"] > 0 or float(careless["health"]) < float(careful["health"]), "standing in the warnings is punished")
	_check(run.progress.artifacts.has("ashen") and run.progress.damage_scale() > 1.0, "the Heart of the Volcano is won")
	run.boss_ready_clock = 0.0
	run.travel_to(run.gen.arena_centre() + Vector2(0, 15))
	run.hero["health"] = run.hero["max"]
	_fight(run, true)
	_check(run.progress.victories == 2, "the challenge can be repeated")
	var owed: int = run.progress.owed.get("gold", 0)
	_check(owed == PROGRESS.FIRST_REWARD["gold"] + PROGRESS.REPEAT_REWARD["gold"], "first and repeat rewards (%d)" % owed)

	# Home again, with the loot; everything is saved.
	var gold: int = world.gold
	run.leave()
	await process_frame
	_check(world.expedition == null and world.visible and world.camera.current, "the village returns")
	_check(world.gold == gold + owed, "the loot reaches the village once")
	var reloaded = PROGRESS.new()
	reloaded.load_state()
	_check(reloaded.victories == 2 and reloaded.artifacts.has("ashen") and reloaded.researched.has("ashen") and reloaded.owed.is_empty() and reloaded.position != null, "progress survives a reload")
	_clear_saves()
	print("BOSS WORLD TEST: failures=%d" % failures)
	quit(1 if failures > 0 else 0)
