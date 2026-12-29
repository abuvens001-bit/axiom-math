extends StaticBody3D
signal defeated(boss_name: String)

var boss_name := "Guardian"
var biome_name := "Unknown Biome"
var health := 250
var max_health := 250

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
    material.albedo_color = Color(0.42, 0.12, 0.16)
    material.emission_enabled = true
    material.emission = Color(0.22, 0.025, 0.02)
    body.material_override = material
    add_child(body)

func take_damage(amount: int) -> void:
    if health <= 0:
        return
    health = maxi(0, health - maxi(0, amount))
    if health == 0:
        defeated.emit(boss_name)
        queue_free()
