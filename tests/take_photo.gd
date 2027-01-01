extends SceneTree
# Takes photos of the real game. Shots are described in tests/photo_shots.json.
# Needs a display (xvfb-run in CI); --headless renders nothing.

const SHOTS := "res://tests/photo_shots.json"
const OUT := "res://photos"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var shots: Variant = JSON.parse_string(FileAccess.get_file_as_string(SHOTS))
	if not shots is Array or shots.is_empty():
		_fail("photo_shots.json must be a non-empty list")
		return
	root.size = Vector2i(1280, 720)
	var world: Node3D = load("res://main.tscn").instantiate()
	root.add_child(world)
	for i in range(120):
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var camera: Camera3D = world.get("camera")
	for shot in shots:
		var name := String(shot.get("name", "")).validate_filename()
		var from := _vec(shot.get("from"))
		var look_at := _vec(shot.get("look_at"))
		if name.is_empty() or from.is_equal_approx(look_at):
			_fail("each shot needs a name and different 'from' and 'look_at'")
			return
		var panel := String(shot.get("panel", ""))
		if panel != "":
			world.command_ui.toggle(panel)
		camera.position = from
		# A straight-down view needs another "up" direction.
		var flat := Vector2(look_at.x - from.x, look_at.z - from.z).length()
		camera.look_at(look_at, Vector3.FORWARD if flat < 0.01 else Vector3.UP)
		camera.fov = float(shot.get("fov", 65.0))
		camera.current = true
		for i in range(30):
			await process_frame
		var image := root.get_texture().get_image()
		if image == null or image.is_empty() or image.save_png("%s/%s.png" % [OUT, name]) != OK:
			_fail("could not photograph " + name)
			return
		image.resize(640, 360)
		print("PHOTO_%s_BASE64: %s" % [name, Marshalls.raw_to_base64(image.save_jpg_to_buffer(0.75))])
		print("PHOTO SAVED: photos/%s.png" % name)
		if panel != "":
			world.command_ui.toggle(panel)
	quit(0)

func _vec(value: Variant) -> Vector3:
	if value is Array and value.size() == 3:
		return Vector3(value[0], value[1], value[2])
	return Vector3.ZERO

func _fail(message: String) -> void:
	push_error(message)
	quit(1)
