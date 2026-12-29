extends CharacterBody3D

var destination := Vector3.ZERO
var has_destination := false
var selected := false
var speed := 4.0
var body_mesh: MeshInstance3D
var selection_ring: MeshInstance3D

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
    if has_destination:
        var target := Vector3(destination.x, global_position.y, destination.z)
        var offset := target - global_position
        if offset.length() > 0.15:
            velocity = offset.normalized() * speed
            move_and_slide()
            rotation.y = atan2(-offset.x, -offset.z)
        else:
            velocity = Vector3.ZERO
            has_destination = false
    else:
        velocity = Vector3.ZERO

func set_destination(point: Vector3) -> void:
    destination = point
    has_destination = true

func set_selected(value: bool) -> void:
    selected = value
    selection_ring.visible = value
