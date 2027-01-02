extends SceneTree
# The 100 km world, the Ashen Lands and the Ash Lord, driven through the real game.

const REGIONS = preload("res://scripts/expedition/regions.gd")
const GENERATOR = preload("res://scripts/expedition/generator.gd")
const BOSS = preload("res://scripts/expedition/boss.gd")
const BOSS_MODELS = preload("res://scripts/expedition/boss_models.gd")
const PROGRESS = preload("res://scripts/expedition/progress.gd")
const SITES = preload("res://scripts/expedition/ashen/sites.gd")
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
	_check(run != null and run.village == world, "the expedition is the same world as the village")
	_check(run.land.chunks.size() == 81, "only the chunks around the hero exist (%d)" % run.land.chunks.size())
	# The hero starts in the village square now; these checks are about the wild.
	run.travel_to(run.gen.camp_centre())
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
	var mid: Vector2 = run.global_of(run.hero)
	for i in range(-150, 150, 3):
		for j in range(-150, 150, 3):
			if run.gen.lava(mid.x + i, mid.y + j) > 0.5:
				lava += 1
	var solid := 0
	for entry in run.land.chunks.values():
		shelters += entry["shelters"].size()
		solid += entry["obstacles"].size()
	_check(lava > 0 and solid > 50, "lava rivers and solid scenery are there (%d lava samples, %d solid, %d ruins)" % [lava, solid, shelters])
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

	# The places and the road to the boss.
	var road_dry := true
	for i in range(0, 150, 3):
		var at: Vector2 = run.gen.camp_centre().lerp(run.gen.arena_centre(), i / 150.0)
		road_dry = road_dry and run.gen.lava(at.x, at.y) == 0.0
	_check(road_dry, "no lava on the road from the camp to the arena")
	var dry := true
	for entry in run.sites.list:
		dry = dry and run.gen.lava(entry["global"].x, entry["global"].y) == 0.0
	_check(dry and run.sites.list.size() == SITES.PLACES.size(), "every place stands on firm ground (%d places)" % run.sites.list.size())
	run.travel_to(run.gen.arena_centre())
	_check(run.may_wake().contains("алтари"), "the boss sleeps until the altars burn")
	for id in SITES.ALTARS:
		var altar: Dictionary = run.sites.get_entry(id)
		run.travel_to(altar["global"] + Vector2(0, 3))
		run.step(0.05)
		_check(run.guarded(id) and run.guards[id].size() == 5, "%s has a war band" % id)
		for i in range(50):
			run.hero["health"] = run.hero["max"]
			run.step(0.05)
		_check(not run.progress.altars.has(id), "%s cannot be lit under guard" % id)
		for guard in run.guards[id]:
			if run.creatures.has(guard): # the escort may have felled some
				run.creatures.erase(guard)
				run._remove(guard)
		run.guards[id] = []
		run.set_global(run.hero, altar["global"])
		for i in range(50):
			run.step(0.05)
		_check(run.progress.altars.has(id), "%s is lit after the fight" % id)
	_check(run.may_wake().is_empty() and run.sites.quest(run.progress)["target"] == run.gen.arena_centre(), "three altars open the fight")
	var owed_before: Dictionary = run.progress.owed.duplicate()
	for id in ["lore_village", "chest_village", "ore_south"]:
		run.travel_to(run.sites.get_entry(id)["global"])
		run._clear_creatures()
		for i in range(45):
			run.step(0.05)
	_check(run.progress.lore.has("lore_village") and run.progress.chests.has("chest_village") and run.sites.mined.has("ore_south"), "lore is read, the chest opened, ore mined")
	_check(int(run.progress.owed.get("gold", 0)) - int(owed_before.get("gold", 0)) == SITES.CHEST_GOLD and int(run.progress.owed.get("stone", 0)) - int(owed_before.get("stone", 0)) == SITES.ORE_STONE, "finds are owed to the village")
	var loot: Dictionary = run.progress.owed.duplicate()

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
	run.progress.owed = loot.duplicate()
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
	_check(owed == PROGRESS.FIRST_REWARD["gold"] + PROGRESS.REPEAT_REWARD["gold"] + int(loot.get("gold", 0)), "first and repeat rewards (%d)" % owed)

	# The other six biomes have their own ground, sky and scenery.
	var returning: Vector2 = run.global_of(run.hero)
	for index in [1, 2, 3, 4, 5, 6]:
		var id: String = REGIONS.LIST[index]["id"]
		run.travel_to(REGIONS.point(index, 12000.0))
		for i in range(40):
			run.step(0.05)
		var spot: Vector2 = run.global_of(run.hero)
		var chunk: Dictionary = run.land.chunks[run.land.chunk_of(spot)]
		var land := chunk["node"].get_child(0) as MeshInstance3D
		_check(run.land.grounds.has(index) and land.material_override == run.land.grounds[index], id + " has its own ground")
		_check(chunk["node"].get_child_count() > 3 and run.motes.emitting, id + " has scenery and air")
		_check(run.gen.region_weight(spot.x, spot.y, index) > 0.99, id + " textures cover its heart")
	var seam := REGIONS.direction(4).rotated(REGIONS.sector() / 2.0) * 12000.0
	_check(run.gen.region_weight(seam.x, seam.y, 4) < 0.01 and run.gen.region_weight(seam.x, seam.y, 5) < 0.01, "biomes meet without a seam")
	run.travel_to(returning)

	# Each of the six other bosses can be visited, fought through three phases and beaten.
	var kept := [run.progress.victories, run.progress.artifacts.duplicate(), run.progress.owed.duplicate()]
	for index in range(1, REGIONS.LIST.size()):
		var id: String = REGIONS.LIST[index]["id"]
		run.visit_boss(index)
		run.hero["health"] = run.hero["max"]
		run.boss_ready_clock = 0.0
		run.set_global(run.hero, run.gen.arena_centre(index) - REGIONS.direction(index) * 20.0)
		run.step(0.05)
		_check(run.lord != null and run.fight == index and str(run.lord["body"].name) == "Boss_" + id, id + " boss wakes in its arena")
		var result := {"phases": {}, "falls": 0, "seconds": 0.0}
		while run.lord != null and float(result["seconds"]) < 400.0:
			var at: Vector2 = run.global_of(run.hero)
			var goal: Vector2 = run.global_of(run.lord)
			goal += (at - goal).normalized() * 2.4
			if _marked(run, at) or _marked(run, goal):
				var safe := at
				for ring in range(1, 14):
					for k in range(16):
						var spot := at + Vector2.from_angle(k * TAU / 16.0) * ring
						if safe == at and not _marked(run, spot):
							safe = spot
				goal = safe
			run.move_input = (goal - at).limit_length(1.0).rotated(run.camera_yaw)
			var health_before := float(run.hero["health"])
			result["phases"][run.mind.phase] = true
			run.step(0.05)
			if float(run.hero["health"]) > health_before + 100.0:
				result["falls"] += 1
			result["seconds"] += 0.05
		run.move_input = Vector2.ZERO
		print("BOSS %s: phases=%d falls=%d seconds=%.0f health=%.0f" % [id, result["phases"].size(), result["falls"], result["seconds"], run.hero["health"]])
		_check(run.progress.artifacts.has(id) and result["phases"].size() == 3 and result["falls"] == 0, id + " boss is beaten through three phases")
	for id in ["ashen", "frost", "forest", "sky", "swamp", "crystal", "dark"]:
		var model: Node3D = BOSS_MODELS.create(id)
		_check(model.has_node("leg-1") and model.has_node("leg1") and model.get_child_count() > 3, id + " boss has a model")
		model.free()
	run.progress.victories = kept[0]
	run.progress.artifacts = kept[1]
	run.progress.owed = kept[2]
	run.travel_to(returning)

	# Phones draw the 3D picture smaller and a lighter world.
	var quality = load("res://scripts/quality.gd")
	_check(is_equal_approx(quality.render_scale("medium", true, 1080.0, 1.0), 720.0 / 1080.0), "a 1080-line phone renders 720 lines")
	_check(quality.render_scale("low", true, 1440.0, 0.5) == quality.LOWEST_SCALE and quality.render_scale("high", false, 1080.0, 1.0) == 1.0, "the resolution stays within limits")
	run.set_quality("medium")
	_check(not run.sun.shadow_enabled and run.land.far < run.land.FAR, "medium drops shadows and the farthest ground")
	run.travel_to(returning + Vector2(200, 0))
	for i in range(100):
		run.step(0.05)
	var reach: int = (run.land.far * 2 + 1) * (run.land.far * 2 + 1)
	_check(run.land.chunks.size() <= reach, "the shorter view keeps %d chunks" % run.land.chunks.size())
	run.set_quality("high")
	run.travel_to(returning)

	# Home again, with the loot; everything is saved.
	var gold: int = world.gold
	run.leave()
	await process_frame
	_check(world.expedition == null and world.visible and world.camera.current, "the village returns")
	_check(world.gold == gold + owed, "the loot reaches the village once")
	var reloaded = PROGRESS.new()
	reloaded.load_state()
	_check(reloaded.victories == 2 and reloaded.artifacts.has("ashen") and reloaded.researched.has("ashen") and reloaded.owed.is_empty() and reloaded.altars.size() == 3 and reloaded.lore.size() >= 1 and reloaded.position != null, "progress survives a reload")
	_clear_saves()
	print("BOSS WORLD TEST: failures=%d" % failures)
	quit(1 if failures > 0 else 0)
