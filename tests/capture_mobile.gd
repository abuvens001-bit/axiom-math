extends SceneTree
# Pictures of the entry screens and both interfaces on a 20:9 phone shape.

const SHELL = preload("res://scripts/entry/app_shell.gd")

func _initialize() -> void:
	call_deferred("_run")

func _shot(name: String) -> void:
	for i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.resize(800, int(800.0 * image.get_height() / image.get_width()))
	DirAccess.make_dir_recursive_absolute("res://photos")
	image.save_png("res://photos/%s.png" % name)
	print("MOBILE_%s_BASE64: %s" % [name, Marshalls.raw_to_base64(image.save_jpg_to_buffer(0.82))])

func _run() -> void:
	root.size = Vector2i(1600, 720)
	var entry: Control = load("res://entry.tscn").instantiate()
	entry.profile.path = "user://profile_capture.cfg"
	root.add_child(entry)
	await _shot("create")
	entry.profile.create("Алишер", "2468")
	entry.show_welcome()
	await _shot("pin")
	entry.queue_free()
	var world = load("res://main.tscn").instantiate()
	root.add_child(world)
	await _shot("village")
	world._set_selected(world.units[0])
	await _shot("chat")
	world.deselect()
	world.command_ui.toggle("army")
	await _shot("army")
	world.close_menus()
	world.start_expedition()
	var run = world.expedition
	run.visit_boss(1)
	await _shot("expedition")
	run.travel_panel.visible = true
	await _shot("bosses")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://profile_capture.cfg"))
	quit(0)
