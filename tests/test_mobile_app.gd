extends SceneTree
# The profile and PIN, the Back button, the lock after time away and the layout.

const PROFILE = preload("res://scripts/entry/profile.gd")
const SHELL = preload("res://scripts/entry/app_shell.gd")
const SCREEN_FIT = preload("res://scripts/entry/screen_fit.gd")
const TEST_PATH := "user://profile_test.cfg"

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1

func _profile():
	var profile = PROFILE.new()
	profile.path = TEST_PATH
	profile.load_profile()
	return profile

func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	var first = _profile()
	_check(not first.exists(), "no profile at first")
	_check(not first.create("  ", "") and not first.create("Алишер", "12") and not first.create("Алишер", "12a4"), "bad names and PINs are refused")
	_check(first.create("  Алишер  ", "2468") and first.name == "Алишер" and first.has_pin(), "a profile with a PIN is made")
	var stored := FileAccess.get_file_as_string(TEST_PATH)
	_check(not stored.contains("2468") and stored.contains("digest"), "the PIN itself is never written")

	var saved = _profile()
	_check(saved.check("2468", 1000), "the right PIN opens the game")
	for i in range(PROFILE.FREE_TRIES):
		_check(not saved.check("0000", 1000), "wrong PIN %d is refused" % (i + 1))
	_check(saved.wait_seconds(1000) == PROFILE.FIRST_WAIT, "five mistakes start a wait")
	var reopened = _profile()
	_check(not reopened.check("2468", 1010), "the wait survives a restart")
	_check(not reopened.check("1111", 1031) and reopened.wait_seconds(1031) == PROFILE.FIRST_WAIT * 2, "the next mistake waits longer")
	_check(reopened.check("2468", 1200) and reopened.fails == 0, "after the wait the right PIN works")

	reopened.erase_everything([])
	_check(not _profile().exists(), "a forgotten PIN can be reset")
	var open_profile = _profile()
	_check(open_profile.create("Гость") and not open_profile.has_pin() and open_profile.check(""), "a profile without a PIN opens at once")
	open_profile.erase_everything([])

	# The first screen builds and offers to make a profile.
	var entry: Control = load("res://entry.tscn").instantiate()
	entry.profile.path = TEST_PATH
	root.add_child(entry)
	await process_frame
	_check(entry.name_field != null, "a new player is asked for a name")
	entry.queue_free()

	var world = load("res://main.tscn").instantiate()
	root.add_child(world)
	for i in range(5):
		await process_frame
	var locked_profile = _profile()
	locked_profile.create("Алишер", "2468")
	var shell = SHELL.new()
	shell.profile = locked_profile
	root.add_child(shell)
	await process_frame
	_check(not world.chat_panel.visible, "the chat stays out of the way until someone is selected")
	world._set_selected(world.units[0])
	world._toggle_build_menu()
	shell.back()
	_check(not world.build_menu.visible and world.chat_panel.visible and not shell.veil.visible, "Back closes the menu first")
	shell.back()
	_check(not world.chat_panel.visible and not shell.veil.visible, "then the conversation")
	shell.back()
	_check(shell.veil.visible and paused, "then it asks before leaving")
	shell.back()
	_check(not shell.veil.visible and not paused, "and Back again stays in the game")

	shell.away_since = 1000
	shell.came_back(1000 + 10)
	_check(not shell.locked, "a short absence does not lock")
	shell.away_since = 1000
	shell.came_back(1000 + SHELL.RELOCK_SECONDS)
	shell.back()
	_check(shell.locked and paused, "a long absence locks, and Back cannot skip it")
	shell.close()

	# On a wider screen, right-hand controls stay by the right edge.
	var button := Button.new()
	button.position = Vector2(1110, 16)
	button.custom_minimum_size = Vector2(150, 60)
	var holder := Control.new()
	holder.size = Vector2(1600, 720)
	root.add_child(holder)
	holder.add_child(button)
	SCREEN_FIT.pin(button, Vector2(0, 40))
	await process_frame
	_check(is_equal_approx(button.position.x, 1600.0 - 170.0 - 40.0), "a right-hand button follows the right edge, clear of the notch")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	print("MOBILE APP TEST: failures=%d" % failures)
	quit(1 if failures > 0 else 0)
