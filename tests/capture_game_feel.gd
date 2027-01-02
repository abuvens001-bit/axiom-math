extends SceneTree
# Pictures taken in the middle of the action.

func _initialize() -> void:
	call_deferred("_run")

func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.resize(800, int(800.0 * image.get_height() / image.get_width()))
	DirAccess.make_dir_recursive_absolute("res://photos")
	image.save_png("res://photos/%s.png" % name)
	print("MOBILE_%s_BASE64: %s" % [name, Marshalls.raw_to_base64(image.save_jpg_to_buffer(0.82))])

func _run() -> void:
	root.size = Vector2i(1600, 720)
	var world = load("res://main.tscn").instantiate()
	root.add_child(world)
	for i in range(6):
		await process_frame
	world.set_process(false)
	world.start_expedition()
	var run = world.expedition
	run.set_process(false)
	run.travel_to(run.gen.camp_centre() + Vector2(40, -40))
	var here: Vector2 = run.global_of(run.hero)
	for entry in [["brute", Vector2(0, -2.6)], ["hound", Vector2(2.0, -1.6)], ["hound", Vector2(-2.2, -1.4)]]:
		run.spawn(entry[0], here + (entry[1] as Vector2))
	run.hero["face"] = 0.0
	for i in range(3):
		run.attack_cooldown = 0.0
		run.attack()
		if i < 2:
			for k in range(6):
				run.step(0.05)
				await process_frame
	run.step(0.03)
	await _shot("combo")
	run.visit_boss(1)
	run.begin_fight(1)
	run.set_global(run.hero, run.gen.arena_centre(1) - load("res://scripts/expedition/regions.gd").direction(1) * 9.0)
	for i in range(44):
		run.hero["health"] = run.hero["max"]
		run.step(0.05)
		await process_frame
	run.attack()
	run.step(0.03)
	await _shot("boss")
	run.leave()
	await process_frame
	world.gold = 500
	world.wood = 500
	for x in range(-18, 30, 4):
		var point := Vector3(x, world._height_at(x, 22), 22)
		if world.placement_problem(point, "house").is_empty():
			world.place_building("house", point)
			break
	world.run_economy_tick()
	for i in range(3):
		await process_frame
	await _shot("build")
	quit(0)
