extends CharacterBody3D

var destination := Vector3.ZERO
var has_destination := false
var selected := false
var speed := 4.0
var body_mesh: MeshInstance3D
var selection_ring: MeshInstance3D
var movement_path: Array[Vector3] = []
var path_index := 0

func _ready() -> void:
    add_to_group("units")
    var collider := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()
    shape.radius = 0.48
    shape.height = 1.5
    collider.shape = shape
    collider.position.y = 0.8
    add_child(collider)

    body_mesh = MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = 0.42
    capsule.height = 1.5
    body_mesh.mesh = capsule
    body_mesh.position.y = 0.8
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.24, 0.34, 0.72)
    body_mesh.material_override = mat
    add_child(body_mesh)

    selection_ring = MeshInstance3D.new()
    var ring := TorusMesh.new()
    ring.inner_radius = 0.55
    ring.outer_radius = 0.68
    selection_ring.mesh = ring
    selection_ring.position.y = 0.08
    var ring_mat := StandardMaterial3D.new()
    ring_mat.albedo_color = Color(0.95, 0.82, 0.18)
    ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    selection_ring.material_override = ring_mat
    selection_ring.visible = false
    add_child(selection_ring)

func _physics_process(delta: float) -> void:
    var horizontal_velocity := Vector3.ZERO
    if not movement_path.is_empty() and path_index < movement_path.size():
        destination = movement_path[path_index]
        has_destination = true
    if has_destination:
        var target := Vector2(destination.x, destination.z)
        var current := Vector2(global_position.x, global_position.z)
        var offset := target - current
        if offset.length() > 0.25:
            horizontal_velocity = Vector3(offset.x, 0.0, offset.y).normalized() * speed
            rotation.y = atan2(-offset.x, -offset.y)
        elif not movement_path.is_empty() and path_index < movement_path.size() - 1:
            path_index += 1
        else:
            has_destination = false
            movement_path.clear()
            path_index = 0
    velocity.x = horizontal_velocity.x
    velocity.z = horizontal_velocity.z
    if is_on_floor():
        velocity.y = -0.5
    else:
        velocity.y -= 24.0 * delta
    move_and_slide()

func set_destination(point: Vector3) -> void:
    movement_path.clear()
    path_index = 0
    destination = point
    has_destination = true

func set_path(points: Array[Vector3]) -> void:
    movement_path = points.duplicate()
    path_index = 0
    if movement_path.is_empty():
        has_destination = false
    else:
        destination = movement_path[0]
        has_destination = true

func set_selected(value: bool) -> void:
    selected = value
    selection_ring.visible = value
