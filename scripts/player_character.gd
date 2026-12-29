extends CharacterBody3D

const WALK_SPEED := 5.0
const GRAVITY := 18.0
const LOOK_SENSITIVITY := 0.0025

var control_enabled := false
var camera_perspective := "third_person"
var look_yaw := 0.0
var look_pitch := -0.12
var touch_input := Vector2.ZERO
var _pressed_directions: Dictionary = {}
var _camera_active := false
var _camera_pivot: Node3D
var _visual: MeshInstance3D
var third_person_camera: Camera3D
var first_person_camera: Camera3D

func _ready() -> void:
    add_to_group("player_character")
    var collision := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.36
    capsule.height = 1.8
    collision.shape = capsule
    collision.position = Vector3(0.0, 0.9, 0.0)
    add_child(collision)

    _visual = MeshInstance3D.new()
    var visual := _visual
    var capsule_mesh := CapsuleMesh.new()
    capsule_mesh.radius = 0.36
    capsule_mesh.height = 1.8
    visual.mesh = capsule_mesh
    visual.position = Vector3(0.0, 0.9, 0.0)
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.48, 0.39, 0.24)
    material.roughness = 0.9
    visual.material_override = material
    visual.name = "PlaceholderCharacterVisual"
    add_child(visual)

    _camera_pivot = Node3D.new()
    _camera_pivot.name = "CameraPivot"
    _camera_pivot.position = Vector3(0.0, 1.55, 0.0)
    add_child(_camera_pivot)

    third_person_camera = Camera3D.new()
    third_person_camera.name = "ThirdPersonCamera"
    third_person_camera.position = Vector3(0.0, 0.0, 4.2)
    third_person_camera.current = false
    _camera_pivot.add_child(third_person_camera)

    first_person_camera = Camera3D.new()
    first_person_camera.name = "FirstPersonCamera"
    first_person_camera.position = Vector3.ZERO
    first_person_camera.current = false
    _camera_pivot.add_child(first_person_camera)
    _apply_look_rotation()

func _physics_process(delta: float) -> void:
    if not control_enabled:
        return

    var movement := Vector2.ZERO
    if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
        movement.y -= 1.0
    if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
        movement.y += 1.0
    if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
        movement.x -= 1.0
    if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
        movement.x += 1.0
    movement += touch_input
    movement = movement.limit_length(1.0)

    var direction := Vector3(movement.x, 0.0, movement.y).rotated(Vector3.UP, look_yaw)
    velocity.x = direction.x * WALK_SPEED
    velocity.z = direction.z * WALK_SPEED
    if not is_on_floor():
        velocity.y -= GRAVITY * delta
    elif velocity.y < 0.0:
        velocity.y = 0.0
    move_and_slide()

func _unhandled_input(event: InputEvent) -> void:
    if not control_enabled:
        return
    if event is InputEventMouseMotion:
        _apply_look_delta(event.relative)
    elif event is InputEventScreenDrag:
        _apply_look_delta(event.relative)

func _apply_look_delta(relative: Vector2) -> void:
    look_yaw -= relative.x * LOOK_SENSITIVITY
    look_pitch = clamp(look_pitch - relative.y * LOOK_SENSITIVITY, -0.85, 0.55)
    _apply_look_rotation()

func _apply_look_rotation() -> void:
    rotation.y = look_yaw
    if _camera_pivot != null:
        _camera_pivot.rotation.x = look_pitch

func set_control_enabled(enabled: bool) -> void:
    control_enabled = enabled
    if not enabled:
        velocity = Vector3.ZERO
        _pressed_directions.clear()
        touch_input = Vector2.ZERO

func set_camera_active(active: bool) -> void:
    _camera_active = active
    if third_person_camera == null or first_person_camera == null:
        return
    third_person_camera.current = false
    first_person_camera.current = false
    if active:
        if camera_perspective == "first_person":
            first_person_camera.current = true
        else:
            third_person_camera.current = true

func set_camera_perspective(perspective: String) -> void:
    if perspective != "first_person" and perspective != "third_person":
        return
    camera_perspective = perspective
    if _visual != null:
        _visual.visible = perspective == "third_person"
    if _camera_active:
        set_camera_active(true)

func toggle_camera_perspective() -> void:
    set_camera_perspective("first_person" if camera_perspective == "third_person" else "third_person")

func set_touch_direction(direction: Vector2, pressed: bool) -> void:
    var key := "%s:%s" % [direction.x, direction.y]
    if pressed:
        _pressed_directions[key] = direction
    else:
        _pressed_directions.erase(key)
    touch_input = Vector2.ZERO
    for value in _pressed_directions.values():
        touch_input += value
    touch_input = touch_input.limit_length(1.0)

func get_touch_input() -> Vector2:
    return touch_input
