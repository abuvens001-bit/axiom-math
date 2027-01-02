extends SceneTree
# Photos of the expedition as the player sees it. Needs a display.

const SAVE_CODEC = preload("res://scripts/npc_save_codec.gd")
const REGIONS = preload("res://scripts/expedition/regions.gd")

var run

func _initialize() -> void:
	call_deferred("_run")

func _clear_saves() -> void:
	var directory := DirAccess.open(SAVE_CODEC.SAVE_DIR)
	if directory != null:
		for file in directory.get_files():
			directory.remove(file)

func _photo(name: String, seconds: float) -> void:
	# The world moves without drawing; only the last frames are rendered.
	RenderingServer.render_loop_enabled = false
	for i in range(int(seconds * 20)):
		run.hero["health"] = run.hero["max"]
		run.step(0.05)
		await process_frame
	RenderingServer.render_loop_enabled = true
	var started := Time.get_ticks_msec()
	for i in range(2):
		await process_frame
	await RenderingServer.frame_post_draw
	print("FRAMETIME %s %d ms" % [name, (Time.get_ticks_msec() - started) / 3])
	var image := root.get_texture().get_image()
	print("DRAWS %s %d" % [name, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://photos"))
	image.save_png("res://photos/%s.png" % name)
	image.resize(640, 360)
	print("BOSS_%s_BASE64: %s" % [name, Marshalls.raw_to_base64(image.save_jpg_to_buffer(0.75))])

func _run() -> void:
	_clear_saves()
	root.size = Vector2i(1280, 720)
	var world: Node = load("res://main.tscn").instantiate()
	root.add_child(world)
	for i in range(30):
		await process_frame
	world.expedition_progress.researched.append("ashen")
	world.start_expedition()
	await process_frame
	run = world.expedition
	run.set_process(false)
	await _photo("camp", 0.8)
	var altar: Dictionary = run.sites.get_entry("altar_west")
	run.travel_to(altar["global"] + Vector2(3, 19))
	await _photo("altar", 1.2)
	run._clear_creatures()
	run.progress.altars.append("altar_west")
	run.sites.refresh(run.progress)
	run.travel_to(run.sites.get_entry("village")["global"] + Vector2(2, 14))
	run._clear_creatures()
	await _photo("village", 0.6)
	for spot in [["city", "city", Vector2(0, 22)], ["gate", "gate", Vector2(2, 20)], ["tower", "tower", Vector2(4, 20)]]:
		run.travel_to(run.sites.get_entry(spot[1])["global"] + spot[2])
		run._clear_creatures()
		await _photo(spot[0], 0.6)
	run.travel_to(run.gen.arena_centre() + Vector2(85, 128))
	run._clear_creatures()
	await _photo("falls", 0.6)
	run.travel_to(run.gen.arena_centre() + Vector2(120, 200))
	run.weather = "storm"
	run.weather_clock = 100.0
	run.spawn("hound", run.global_of(run.hero) + Vector2(5, -7))
	run.spawn("brute", run.global_of(run.hero) + Vector2(-6, -9))
	await _photo("storm", 1.5)
	run.weather = "calm"
	run.travel_to(run.gen.arena_centre() + Vector2(0, 17))
	run.begin_fight()
	await _photo("boss", 3.4)
	run.damage_lord(run.mind.max_health * 0.7)
	await _photo("boss_phase3", 3.2)
	run.end_fight()
	run.travel_to(run.gen.camp_centre() + Vector2(0, 40))
	run.camera_yaw = 0.0
	await _photo("horizon", 1.0)
	run.travel_to(REGIONS.point(1, 30000.0))
	await _photo("frost_30km", 1.0)
	for biome in [["frost", 1], ["forest", 2], ["sky", 3], ["swamp", 4], ["crystal", 5], ["dark", 6]]:
		run.travel_to(REGIONS.point(biome[1], 12000.0))
		run.camera_yaw = 0.0
		run._clear_creatures()
		await _photo(biome[0], 1.5)
	# What a phone shows by default.
	run.set_quality("medium")
	run.travel_to(run.gen.camp_centre() + Vector2(0, 40))
	run._clear_creatures()
	await _photo("phone_ashen", 2.0)
	run.travel_to(REGIONS.point(5, 12000.0))
	run._clear_creatures()
	await _photo("phone_crystal", 2.0)
	_clear_saves()
	quit(0)
