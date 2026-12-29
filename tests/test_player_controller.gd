extends SceneTree

const PLAYER_SCRIPT = preload("res://scripts/player_character.gd")

var failures := 0
var checks := 0

func _initialize() -> void:
    call_deferred("_run")

func _check(value: bool, label: String) -> void:
    checks += 1
    if value:
        print("PASS: " + label)
    else:
        failures += 1
        push_error("FAIL: " + label)

func _run() -> void:
    var world := Node3D.new()
    world.name = "SharedWorld"
    root.add_child(world)
    var player = PLAYER_SCRIPT.new()
    player.name = "PlayerCharacter"
    world.add_child(player)
    await process_frame

    _check(player.get_parent() == world, "player is a child of the shared world")
    _check(player.third_person_camera != null and player.first_person_camera != null, "both camera perspectives are created for one character")
    var start_position: Vector3 = player.global_position
    player.set_camera_active(true)
    _check(player.third_person_camera.current, "third-person camera can be activated")
    player.set_camera_perspective("first_person")
    _check(player.first_person_camera.current and not player.third_person_camera.current, "camera switches to first-person")
    _check(not player.get_node("PlaceholderCharacterVisual").visible, "first-person view hides the character mesh")
    _check(player.global_position.is_equal_approx(start_position), "camera switch preserves player world position")
    player.set_camera_perspective("third_person")
    _check(player.third_person_camera.current and not player.first_person_camera.current, "camera switches back to third-person")
    _check(player.get_node("PlaceholderCharacterVisual").visible, "third-person view restores the character mesh")
    _check(player.get_parent() == world and world.get_node_or_null("PlayerCharacter") == player, "camera switching does not reload or reparent the character")

    player.set_touch_direction(Vector2(0, -1), true)
    _check(player.get_touch_input().is_equal_approx(Vector2(0, -1)), "touch movement input is registered")
    player.set_touch_direction(Vector2(0, -1), false)
    _check(player.get_touch_input() == Vector2.ZERO, "touch movement input releases cleanly")
    player.set_control_enabled(true)
    _check(player.control_enabled, "character control can be enabled in Knight mode")
    player.set_control_enabled(false)
    _check(not player.control_enabled and player.velocity == Vector3.ZERO, "leaving Knight mode disables movement without deleting the character")

    world.queue_free()
    await process_frame
    print("HYBRID WORLD TESTS: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
