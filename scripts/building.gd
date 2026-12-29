extends StaticBody3D

var building_name := "Building"
var terrain_type := "Plains"
var rarity := "Common"
var rarity_color := Color(0.8, 0.8, 0.8)
var special_trait := "Standard"
var roof_variant := 0
var variant_seed := 1
var rng := RandomNumberGenerator.new()

func _ready() -> void:
    rng.seed = variant_seed
    add_to_group("buildings")
    _create_collision()
    _create_body()
    _create_roof()
    _create_details()
    _create_terrain_foundation()

func _create_collision() -> void:
    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(2.8, 3.2, 2.8)
    collider.shape = shape
    collider.position.y = 1.5
    add_child(collider)

func _create_body() -> void:
    var body := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(rng.randf_range(2.0, 3.2), rng.randf_range(1.7, 2.8), rng.randf_range(2.0, 3.2))
    body.mesh = mesh
    body.position.y = mesh.size.y / 2.0
    var mat := StandardMaterial3D.new()
    mat.albedo_color = _building_color()
    mat.roughness = rng.randf_range(0.55, 1.0)
    body.material_override = mat
    add_child(body)

func _create_roof() -> void:
    var roof := MeshInstance3D.new()
    roof.name = "Roof"
    # Always provide a valid mesh before selecting a procedural roof shape.
    roof.mesh = BoxMesh.new()
    var roof_mat := StandardMaterial3D.new()
    roof_mat.albedo_color = _roof_color()
    match roof_variant:
        0: # Gabled
            var m := PrismMesh.new()
            m.size = Vector3(3.5, 1.5, 3.5)
            roof.mesh = m
            roof.position.y = 2.6
        1: # Hipped
            var m := PrismMesh.new()
            m.size = Vector3(3.3, 1.2, 3.3)
            roof.mesh = m
            roof.rotation_degrees.y = 45
            roof.position.y = 2.6
        2: # Pyramid
            var m := PrismMesh.new()
            m.size = Vector3(3.0, 1.7, 3.0)
            roof.mesh = m
            roof.position.y = 2.8
        3: # Conical
            var m := CylinderMesh.new()
            m.top_radius = 0.05
            m.bottom_radius = 1.8
            m.height = 1.8
            roof.mesh = m
            roof.position.y = 2.8
        4: # Flat parapet
            var m := BoxMesh.new()
            m.size = Vector3(3.5, 0.4, 3.5)
            roof.mesh = m
            roof.position.y = 2.7
        5: # Stepped
            var m := BoxMesh.new()
            m.size = Vector3(2.7, 0.5, 2.7)
            roof.mesh = m
            roof.position.y = 2.8
            _add_roof_step(3.2, 3.0, roof_mat)
        6: # Mansard-like double tier
            var m := CylinderMesh.new()
            m.top_radius = 0.8
            m.bottom_radius = 1.7
            m.height = 0.8
            roof.mesh = m
            roof.position.y = 2.7
        7: # Dome
            var m := SphereMesh.new()
            m.radius = 1.55
            m.height = 1.3
            roof.mesh = m
            roof.position.y = 2.7
        8: # Turreted
            var m := CylinderMesh.new()
            m.top_radius = 0.15
            m.bottom_radius = 1.55
            m.height = 1.7
            roof.mesh = m
            roof.position.y = 2.8
            _add_turret(roof_mat)
        9: # Thatched
            var m := PrismMesh.new()
            m.size = Vector3(3.7, 1.25, 3.7)
            roof.mesh = m
            roof.position.y = 2.6
    if roof.mesh == null:
        var fallback_roof := BoxMesh.new()
        fallback_roof.size = Vector3(3.2, 0.6, 3.2)
        roof.mesh = fallback_roof
    roof.material_override = roof_mat
    add_child(roof)

func _add_roof_step(width: float, height: float, mat: Material) -> void:
    var step := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(width, 0.25, width)
    step.mesh = mesh
    step.position.y = height
    step.material_override = mat
    add_child(step)

func _add_turret(mat: Material) -> void:
    var turret := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = 0.04
    mesh.bottom_radius = 0.42
    mesh.height = 1.0
    turret.mesh = mesh
    turret.position = Vector3(0, 3.8, 0)
    turret.material_override = mat
    add_child(turret)

func _create_details() -> void:
    var detail_count := rng.randi_range(2, 7)
    for i in range(detail_count):
        var detail := MeshInstance3D.new()
        var choice := rng.randi_range(0, 3)
        if choice == 0:
            var tower := CylinderMesh.new()
            tower.top_radius = 0.22
            tower.bottom_radius = 0.34
            tower.height = rng.randf_range(1.0, 2.1)
            detail.mesh = tower
            detail.position = Vector3(rng.randf_range(-1.5,1.5), 1.3 + tower.height / 2.0, rng.randf_range(-1.5,1.5))
        elif choice == 1:
            var chimney := BoxMesh.new()
            chimney.size = Vector3(0.35, 1.1, 0.35)
            detail.mesh = chimney
            detail.position = Vector3(rng.randf_range(-1.1,1.1), 2.7, rng.randf_range(-1.1,1.1))
        elif choice == 2:
            var banner := BoxMesh.new()
            banner.size = Vector3(0.12, 0.9, 0.5)
            detail.mesh = banner
            detail.position = Vector3(rng.randf_range(-1.4,1.4), 2.4, rng.randf_range(-1.4,1.4))
        else:
            var buttress := BoxMesh.new()
            buttress.size = Vector3(0.35, 1.8, 0.45)
            detail.mesh = buttress
            detail.position = Vector3(rng.randf_range(-1.3,1.3), 0.9, rng.randf_range(-1.3,1.3))
        var detail_mat := StandardMaterial3D.new()
        detail_mat.albedo_color = rarity_color if rarity in ["Epic", "Legendary"] else _detail_color()
        detail.material_override = detail_mat
        add_child(detail)

func _create_terrain_foundation() -> void:
    var foundation := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = 1.85
    mesh.bottom_radius = 1.95
    mesh.height = 0.22
    foundation.mesh = mesh
    foundation.position.y = 0.05
    var mat := StandardMaterial3D.new()
    match terrain_type:
        "Forest": mat.albedo_color = Color(0.25,0.20,0.12)
        "Highlands": mat.albedo_color = Color(0.48,0.46,0.43)
        "Riverlands": mat.albedo_color = Color(0.32,0.42,0.38)
        "Marsh": mat.albedo_color = Color(0.30,0.35,0.22)
        _: mat.albedo_color = Color(0.48,0.40,0.25)
    foundation.material_override = mat
    add_child(foundation)

func _building_color() -> Color:
    var palettes := {
        "Plains": Color(0.62,0.48,0.27),
        "Forest": Color(0.38,0.28,0.17),
        "Highlands": Color(0.48,0.49,0.52),
        "Riverlands": Color(0.40,0.48,0.46),
        "Marsh": Color(0.43,0.42,0.28)
    }
    var base: Color = palettes.get(terrain_type, Color(0.55,0.42,0.28))
    if rarity == "Legendary":
        return base.lerp(Color(0.95,0.72,0.18), 0.48)
    if rarity == "Epic":
        return base.lerp(Color(0.55,0.28,0.78), 0.28)
    return base

func _roof_color() -> Color:
    var colors := [
        Color(0.42,0.16,0.12), Color(0.22,0.30,0.40), Color(0.58,0.42,0.18),
        Color(0.27,0.38,0.23), Color(0.35,0.31,0.28), Color(0.52,0.48,0.38)
    ]
    if rarity == "Legendary":
        return rarity_color
    return colors[rng.randi_range(0, colors.size() - 1)]

func _detail_color() -> Color:
    if rarity == "Rare":
        return Color(0.45,0.72,0.92)
    if rarity == "Fine":
        return Color(0.75,0.70,0.48)
    return Color(0.25,0.20,0.16)
