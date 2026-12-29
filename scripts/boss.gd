extends StaticBody3D
signal defeated(boss_name: String)

var boss_name := "Guardian"
var biome_name := "Unknown Biome"
var health := 250
var max_health := 250
var boss_color := Color(0.42, 0.12, 0.16)

func _ready() -> void:
    add_to_group("bosses")
    var collider := CollisionShape3D.new()
    var shape := SphereShape3D.new()
    shape.radius = 1.8
    collider.shape = shape
    collider.position.y = 1.8
    add_child(collider)
    var body := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = 1.6
    mesh.height = 3.2
    body.mesh = mesh
    body.position.y = 1.8
    var material := StandardMaterial3D.new()
    material.albedo_color = boss_color
    material.emission_enabled = true
    material.emission = boss_color * 0.35
    body.material_override = material
    add_child(body)
    var arena_ring := MeshInstance3D.new()
    arena_ring.name = "BiomeAura"
    var ring_mesh := TorusMesh.new()
    ring_mesh.inner_radius = 3.0
    ring_mesh.outer_radius = 3.35
    arena_ring.mesh = ring_mesh
    arena_ring.position.y = 0.12
    arena_ring.material_override = material
    arena_ring.scale = Vector3(1.0, 1.0, 1.0)
    add_child(arena_ring)

func take_damage(amount: int) -> void:
    if health <= 0:
        return
    health = maxi(0, health - maxi(0, amount))
    if health == 0:
        defeated.emit(boss_name)
        queue_free()
