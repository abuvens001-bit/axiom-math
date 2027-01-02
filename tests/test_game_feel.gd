extends SceneTree
# Checks each of the five improvements through the real game.

const ECONOMY = preload("res://scripts/economy.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok:
		failures += 1

# An empty field with only the hero in it.
func _quiet(run) -> void:
	run.travel_to(run.gen.camp_centre())
	run._clear_creatures()
	for escort in run.escorts:
		run._remove(escort)
	run.escorts = []
	run.hero["health"] = run.hero["max"]
	run.hero["cooldown"] = 999.0 # no automatic blows: only the button
	run.hero["face"] = 0.0
	run.hero["body"].rotation.y = 0.0
	run.attack_cooldown = 0.0
	run.attack_buffer = 0.0
	run.combo_left = 0.0
	run.dodge_cooldown = 0.0

func _steps(run, count: int) -> void:
	for i in range(count):
		run.step(0.05)

func _run() -> void:
	var world: Node = load("res://main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.set_process(false)
	world.start_expedition()
	await process_frame
	var run = world.expedition
	run.set_process(false)

	# 1. Combat the player takes part in.
	_quiet(run)
	var here: Vector2 = run.global_of(run.hero)
	var brute: Dictionary = run.spawn("brute", here + Vector2(0, -2.0))
	run.attack()
	_check(float(brute["health"]) < float(brute["max"]) and run.combo == 1, "the attack button hurts the enemy in front")
	var health: float = brute["health"]
	run.attack()
	_check(float(brute["health"]) == health and run.attack_buffer > 0.0, "an early second tap is remembered, not lost")
	_steps(run, 7)
	_check(run.combo == 2 and float(brute["health"]) < health, "and lands as the second blow of the combo")
	_quiet(run)
	here = run.global_of(run.hero)
	var behind: Dictionary = run.spawn("brute", here + Vector2(0, 2.5))
	run.combo = 2
	run.combo_left = 1.0
	run.hero["face"] = 0.0
	run.creatures.erase(behind)
	run.attack()
	run.creatures.append(behind)
	run.combo = 2
	run.combo_left = 1.0
	run.attack_cooldown = 0.0
	run.attack()
	_check(run.combo == 3 and float(behind["health"]) < float(behind["max"]), "the finisher reaches all around")

	_quiet(run)
	here = run.global_of(run.hero)
	var hound: Dictionary = run.spawn("hound", here + Vector2(0, -1.4))
	health = run.hero["health"]
	run.step(0.05)
	_check(float(hound.get("windup", 0.0)) > 0.0 and float(run.hero["health"]) >= health, "an enemy draws back before it strikes")
	run.set_global(run.hero, here + Vector2(8, 0))
	_steps(run, 11)
	_check(float(run.hero["health"]) >= health, "stepping away avoids the blow")

	# 2. Weight.
	_quiet(run)
	here = run.global_of(run.hero)
	brute = run.spawn("brute", here + Vector2(0, -2.0))
	var mesh: MeshInstance3D = brute["body"].find_children("*", "MeshInstance3D", true, false)[0]
	var from: Vector2 = run.global_of(brute)
	run.attack()
	_check(mesh.material_overlay != null and float(brute["squash"]) > 0.0, "a struck enemy flashes and gives")
	_check(run.hitstop > 0.0, "a landed blow holds the world for an instant")
	run.step(0.05)
	_check(run.global_of(brute).distance_to(run.global_of(run.hero)) > from.distance_to(here), "and is knocked back")
	brute["cooldown"] = 999.0
	_steps(run, 6)
	_check(mesh.material_overlay == null, "the flash fades")
	brute["health"] = 1.0
	run.attack_cooldown = 0.0
	run.set_global(run.hero, run.global_of(brute) + Vector2(0, 2.0))
	run.attack()
	_check(not run.creatures.has(brute) and run.dying.size() == 1, "a beaten enemy falls instead of vanishing")
	_steps(run, 16)
	_check(run.dying.is_empty(), "and is cleared away afterwards")

	# 3. Movement, dodging, bodies and the camera.
	_quiet(run)
	here = run.global_of(run.hero)
	run.speed_index = 1
	run.move_input = Vector2(1, 0)
	run.step(0.05)
	var first: float = (run.hero["vel"] as Vector2).length()
	_steps(run, 10)
	_check(first > 0.5 and first < 4.5 and (run.hero["vel"] as Vector2).length() > 4.5, "the hero gathers speed (%.1f then %.1f)" % [first, (run.hero["vel"] as Vector2).length()])
	_check(run.camera.fov >= 60.0 and run.lead.length() > 0.5, "the camera looks ahead of a runner")
	run.move_input = Vector2.ZERO
	_steps(run, 8)
	_check((run.hero["vel"] as Vector2).length() < 0.1, "and comes to rest")
	_quiet(run)
	here = run.global_of(run.hero)
	run.dodge()
	_steps(run, 6)
	_check(run.global_of(run.hero).distance_to(here) > 2.0, "dodging from a standstill moves the hero (%.1f m)" % run.global_of(run.hero).distance_to(here))
	_quiet(run)
	brute = run.spawn("brute", run.global_of(run.hero))
	brute["cooldown"] = 999.0
	_steps(run, 4)
	_check(run.global_of(brute).distance_to(run.global_of(run.hero)) > 0.7, "bodies no longer stand inside each other")

	# 4. Reading the fight.
	_quiet(run)
	brute = run.spawn("brute", run.global_of(run.hero) + Vector2(0, -2.0))
	_check(not brute.has("bar"), "an unhurt enemy shows no bar")
	run.attack()
	var quad := (brute["bar"] as MeshInstance3D).mesh as QuadMesh
	_check(is_equal_approx(quad.size.x, 1.3 * float(brute["health"]) / float(brute["max"])), "a hurt one shows what it has left")
	run.step(0.05)
	var shade := run.attack_button.get_node("Cooldown") as ColorRect
	_check(shade.anchor_top < 1.0 and run.attack_button.text.contains("•"), "the button shows its recharge and the combo")
	_quiet(run)
	run.step(0.05)
	run.hero["health"] = float(run.hero["max"]) - 80.0
	run.step(0.05)
	_check(float(run.hero_ghost.value) > float(run.hero_bar.value), "lost health trails behind the bar")
	run.begin_fight(1)
	_check(run.banner_label.text == "Ледяной Король" and run.boss_ghost.visible, "a waking boss is announced")
	run.damage_lord(run.mind.max_health * 0.4)
	_check(run.banner_label.text.begins_with("Фаза 2") and run.hitstop > 0.1, "so is a new phase")
	run.set_global(run.hero, run.global_of(run.lord))
	run.step(0.05)
	_check(run.global_of(run.hero).distance_to(run.global_of(run.lord)) > 1.9, "the boss cannot be walked through")
	run.end_fight()
	run.leave()
	await process_frame

	# 5. The village answers.
	var feel = world.feel
	world._set_selected(world.units[0])
	_check(int(feel.counts.get("selected", 0)) == 1, "choosing a person is marked")
	world._move_selected(root.get_visible_rect().size / 2.0)
	_check(int(feel.counts.get("marker", 0)) >= 2, "an order shows where it was given")
	world.wood = 0
	world.begin_placement("house")
	_check(int(feel.counts.get("denied", 0)) == 1, "a refusal is heard and seen")
	world.wood = 500
	var spot := Vector3.INF
	for x in range(-80, 81, 6):
		for z in range(-80, 81, 6):
			var point := Vector3(x, world._height_at(x, z), z)
			if spot == Vector3.INF and world.placement_problem(point, "house").is_empty():
				spot = point
	_check(world.place_building("house", spot) and int(feel.counts.get("built", 0)) == 1, "a new building makes an entrance")
	var building: Node3D = world.buildings.back()
	await create_timer(0.8).timeout
	_check(building.scale.is_equal_approx(Vector3.ONE), "and ends at its true size")
	world.run_economy_tick()
	_check(int(feel.counts.get("income", 0)) == 1, "income floats up")
	var x_before: float = world.camera.position.x
	feel.dragged(Vector3(0.5, 0, 0))
	feel.dragged(Vector3(0.5, 0, 0))
	feel.released()
	feel.step(0.1)
	_check(world.camera.position.x > x_before, "the map glides after a swipe")
	feel.touched()
	_check(feel.glide == Vector3.ZERO, "and stops under a finger")
	print("GAME FEEL TEST: failures=%d" % failures)
	quit(1 if failures > 0 else 0)
