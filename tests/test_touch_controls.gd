extends SceneTree

var failures := 0
var world: Node3D

func _initialize() -> void:
    call_deferred("_run")

func _check(ok: bool, label: String) -> void:
    print(("PASS: " if ok else "FAIL: ") + label)
    if not ok:
        failures += 1

func _touch(index: int, pos: Vector2, pressed: bool) -> void:
    var event := InputEventScreenTouch.new()
    event.index = index
    event.position = pos
    event.pressed = pressed
    world._unhandled_input(event)

func _drag(index: int, pos: Vector2) -> void:
    var event := InputEventScreenDrag.new()
    event.index = index
    event.position = pos
    world._unhandled_input(event)

func _run() -> void:
    world = load("res://main.tscn").instantiate()
    get_root().add_child(world)
    for frame in range(10):
        await physics_frame
    var camera: Camera3D = world.camera
    var center := get_root().get_visible_rect().size / 2.0

    var hit: Dictionary = world._raycast(center)
    _check(not hit.is_empty(), "ray from screen centre hits something")
    if not hit.is_empty():
        var p: Vector3 = hit.position
        _check(absf(p.y - world._height_at(p.x, p.z)) < 0.6, "hit point lies on the terrain surface")

    var unit: Node3D = world.units[0]
    var on_unit := camera.unproject_position(unit.global_position + Vector3(0, 0.8, 0))
    _touch(0, on_unit, true)
    _check(world.selected_unit == null, "nothing is selected before the finger lifts")
    _touch(0, on_unit, false)
    _check(world.selected_unit == unit, "tap selects the unit")

    var before := camera.position
    var order: Vector3 = unit.destination
    _touch(0, center, true)
    _drag(0, center + Vector2(120, 0))
    _touch(0, center + Vector2(120, 0), false)
    _check(camera.position.x < before.x, "dragging right moves the camera left")
    _check(unit.destination == order, "drag gives no move order")

    var height := camera.position.y
    _touch(0, center - Vector2(30, 0), true)
    _touch(1, center + Vector2(30, 0), true)
    _drag(1, center + Vector2(130, 0))
    _touch(0, center, false)
    _touch(1, center, false)
    _check(camera.position.y < height, "spreading two fingers zooms in")

    print("TOUCH CONTROLS TEST: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
