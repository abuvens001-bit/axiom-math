extends SceneTree
# One world: walk from the village square into a biome and back, no loading.

const REGIONS = preload("res://scripts/expedition/regions.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok:
		failures += 1

func _walk(run, goal: Vector2, limit: float) -> float:
	var seconds := 0.0
	var worst := 0.0
	var last: float = run.hero["body"].position.y
	while run.global_of(run.hero).distance_to(goal) > 6.0 and seconds < limit:
		var to: Vector2 = goal - run.global_of(run.hero)
		run.move_input = to.limit_length(1.0).rotated(run.camera_yaw)
		run.hero["health"] = run.hero["max"]
		run.step(0.1)
		var y: float = run.hero["body"].position.y
		worst = maxf(worst, absf(y - last))
		last = y
		seconds += 0.1
	run.move_input = Vector2.ZERO
	return worst

func _run() -> void:
	var world: Node = load("res://main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.set_process(false)
	world.expedition_progress.position = null
	world.start_expedition()
	await process_frame
	var run = world.expedition
	run.set_process(false)
	_check(run.global_of(run.hero).length() < 20.0 and world.visible and world.process_mode != Node.PROCESS_MODE_DISABLED, "the hero steps out into a living village")
	_check(is_equal_approx(run.gen.height(20.0, 30.0), world._height_at(20.0, 30.0)), "he walks on the village's own ground")
	var step := 0.0
	for x in [127.0, 128.0, 129.0, 160.0, 191.0, 192.0, 193.0]:
		step = maxf(step, absf(run.gen.height(x, 10.0) - run.gen.height(x - 1.0, 10.0)))
	_check(step < 2.0, "the village ground runs into the wild without a cliff (%.2f m)" % step)
	var units_before: int = world.units.size()
	run.speed_index = 2
	var target: Vector2 = run.gen.camp_centre()
	var worst := _walk(run, target, 200.0)
	var at: Vector2 = run.global_of(run.hero)
	_check(at.distance_to(target) < 12.0 and REGIONS.index_at(at.x, at.y) == 0, "he rides on into the Ashen Lands on foot, no menu")
	_check(worst < 2.5, "without a jump in the ground (%.2f m)" % worst)
	_check(not world.visible and world.process_mode == Node.PROCESS_MODE_DISABLED, "far from home the village sleeps")
	_walk(run, Vector2(0, 12), 200.0)
	_check(run.global_of(run.hero).length() < 30.0 and world.visible and world.units.size() == units_before, "and wakes, unchanged, when he returns")
	_check(run.land.origin == Vector2i.ZERO, "the village and the wild share one zero point")
	# Every biome can be walked into from its neighbour.
	for index in range(REGIONS.LIST.size()):
		var point := REGIONS.point(index, 800.0)
		_check(REGIONS.index_at(point.x, point.y) == index and run.gen.height(point.x, point.y) > -5.0, str(REGIONS.LIST[index]["id"]) + " borders the home lands")
	run.leave()
	await process_frame
	_check(world.expedition == null and world.visible and world.camera.current and world.sun_light.visible, "the ruler's view comes back")
	print("ONE WORLD TEST: failures=%d" % failures)
	quit(1 if failures > 0 else 0)
