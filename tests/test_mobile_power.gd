extends SceneTree
# What keeps a phone cool: a frame cap, few storage writes, no needless redraws.

const BRAIN = preload("res://scripts/npc_brain.gd")
const UNIT = preload("res://scripts/unit.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok:
		failures += 1

func _run() -> void:
	var brain = BRAIN.new("village_family", "heat_test")
	brain.set_identity("heat_test")
	brain.save_memory()
	var before: int = BRAIN.writes
	for i in range(200):
		brain.request_save()
	_check(BRAIN.writes == before and brain.unsaved, "two hundred routine changes cost no extra writes")
	brain.written_at -= BRAIN.SAVE_EVERY_MS
	brain.request_save()
	_check(BRAIN.writes == before + 1 and not brain.unsaved, "they are written together when the time comes")
	brain.save_memory()
	_check(BRAIN.writes == before + 2, "a forced save is immediate")
	_check(UNIT.RUNTIME_SAVE_INTERVAL >= 30.0, "villagers save every half minute, not every few seconds")

	var world: Node = load("res://main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var quality = world.quality
	quality.set_fps_cap(30)
	_check(Engine.max_fps == 30 and quality.fps_button.text == "Тихий 30", "the quiet mode holds 30 frames")
	quality.set_fps_cap(60)
	_check(Engine.max_fps == 60, "the smooth mode can be chosen")

	world.start_expedition()
	await process_frame
	var run = world.expedition
	run.set_process(false)
	run.step(0.05)
	run.info.text = "-"
	run.step(0.01)
	_check(run.info.text == "-", "the words are not rebuilt every frame")
	for i in range(12):
		run.step(0.01)
	_check(run.info.text != "-", "but stay current")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://graphics.cfg"))
	print("MOBILE POWER TEST: failures=%d" % failures)
	quit(1 if failures > 0 else 0)
