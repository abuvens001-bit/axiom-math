extends StaticBody3D

# Procedural medieval house kit: distinct footprints, roof profiles and workshop details.
# Repeated trim is batched with MultiMesh to keep draw calls controlled on Android.
var building_name := "Building"
var terrain_type := "Plains"
var rarity := "Common"
var rarity_color := Color(0.8, 0.8, 0.8)
var special_trait := "Standard"
var roof_variant := 0
var variant_seed := 1
# Optional authored GLB from assets/3d/houses; the procedural kit is the fallback.
var model_id := ""
const HOUSE_DIR := "res://assets/3d/houses/"
var rng := RandomNumberGenerator.new()
var house_width := 3.0
var house_depth := 3.0
var wall_height := 2.65
var roof_height := 1.55

func _ready() -> void:
    rng.seed = variant_seed
    add_to_group("buildings")
    if _load_model():
        return
    _select_profile()
    _make_collision()
    _make_foundation()
    _make_walls()
    _make_roof()
    _make_frame()
    _make_windows_and_door()
    _make_roof_tiles()
    _make_special_detail()

func _load_model() -> bool:
    if model_id.is_empty() or not ResourceLoader.exists(HOUSE_DIR + model_id + ".glb"):
        return false
    var report = JSON.parse_string(FileAccess.get_file_as_string(HOUSE_DIR + "houses.json"))
    if not report is Dictionary or not report.has(model_id):
        push_warning("House collision data is missing for " + model_id)
        return false
    var model: Node3D = (load(HOUSE_DIR + model_id + ".glb") as PackedScene).instantiate()
    model.name = "HouseModel"
    add_child(model)
    var index := 0
    for box in report[model_id]["collision"]:
        var collision := CollisionShape3D.new()
        collision.name = "CollisionShape3D" if index == 0 else "CollisionShape3D%d" % index
        var shape := BoxShape3D.new()
        shape.size = Vector3(box["size"][0], box["size"][1], box["size"][2])
        collision.shape = shape
        collision.position = Vector3(box["position"][0], box["position"][1], box["position"][2])
        add_child(collision)
        index += 1
    return true

func _select_profile() -> void:
    var n := building_name.to_lower()
    if n.contains("hall") or n.contains("manor") or n.contains("inn"):
        house_width = 4.0
        house_depth = 3.5
        wall_height = 3.2
        roof_height = 1.8
    elif n.contains("tower") or n.contains("keep") or n.contains("castle") or n.contains("fort"):
        house_width = 3.4
        house_depth = 3.4
        wall_height = 4.0
        roof_height = 1.7
    elif n.contains("mill"):
        house_width = 3.5
        house_depth = 3.2
        wall_height = 3.0
        roof_height = 1.8
    elif n.contains("hut") or n.contains("cottage") or n.contains("cabin"):
        house_width = 2.7
        house_depth = 2.6
        wall_height = 2.35
        roof_height = 1.35
    elif n.contains("stable") or n.contains("barn") or n.contains("granary"):
        house_width = 4.1
        house_depth = 3.2
        wall_height = 2.7
        roof_height = 1.55
    if n.contains("stone") or n.contains("forge") or n.contains("quarry") or terrain_type == "Highlands":
        wall_height += 0.12

func _mat(color: Color, roughness := 0.88) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = roughness
    return m

func _add_box(label: String, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = label
    var mesh := BoxMesh.new()
    mesh.size = size
    node.mesh = mesh
    node.position = pos
    node.material_override = material
    add_child(node)
    return node

func _make_collision() -> void:
    var c := CollisionShape3D.new()
    c.name = "CollisionShape3D"
    var shape := BoxShape3D.new()
    shape.size = Vector3(house_width + 0.35, wall_height + roof_height, house_depth + 0.35)
    c.shape = shape
    c.position.y = (wall_height + roof_height) * 0.5
    add_child(c)

func _make_foundation() -> void:
    _add_box("Raised stone foundation", Vector3(house_width + 0.42, 0.34, house_depth + 0.42), Vector3(0, 0.17, 0), _mat(_stone_color()))
    _add_box("Front timber sill", Vector3(house_width + 0.12, 0.16, 0.14), Vector3(0, 0.43, -house_depth * 0.5 - 0.035), _mat(_wood_color().darkened(0.18)))

func _make_walls() -> void:
    _add_box("Detailed wall volume", Vector3(house_width, wall_height, house_depth), Vector3(0, 0.34 + wall_height * 0.5, 0), _mat(_building_color()))
    var stone := _mat(_stone_color())
    for side in [-1.0, 1.0]:
        _add_box("Stone corner pier", Vector3(0.22, wall_height, 0.24), Vector3(side * (house_width * 0.5 - 0.12), 0.34 + wall_height * 0.5, -house_depth * 0.5 - 0.02), stone)

func _make_roof() -> void:
    var roof := MeshInstance3D.new()
    roof.name = "Pitched medieval roof"
    var prism := PrismMesh.new()
    prism.size = Vector3(house_width + 0.62, roof_height, house_depth + 0.62)
    roof.mesh = prism
    roof.position.y = 0.34 + wall_height + roof_height * 0.5 - 0.05
    roof.material_override = _mat(_roof_color())
    if roof_variant % 4 == 1:
        roof.rotation.y = PI * 0.25
    add_child(roof)

func _batch(label: String, transforms: Array[Transform3D], material: Material) -> void:
    if transforms.is_empty():
        return
    var multi := MultiMesh.new()
    multi.transform_format = MultiMesh.TRANSFORM_3D
    var box := BoxMesh.new()
    box.size = Vector3.ONE
    multi.mesh = box
    multi.instance_count = transforms.size()
    for i in range(transforms.size()):
        multi.set_instance_transform(i, transforms[i])
    var node := MultiMeshInstance3D.new()
    node.name = label
    node.multimesh = multi
    node.material_override = material
    add_child(node)

func _scaled_box(pos: Vector3, size: Vector3) -> Transform3D:
    return Transform3D(Basis.IDENTITY.scaled(size), pos)

func _scaled_rotated_box(pos: Vector3, size: Vector3, rotation_z: float) -> Transform3D:
    # Scale first, then rotate: Basis.scaled() would shear the tilted tile.
    var basis := Basis(Vector3(0, 0, 1), rotation_z) * Basis.from_scale(size)
    return Transform3D(basis, pos)

func _make_frame() -> void:
    var t: Array[Transform3D] = []
    var y0 := 0.48
    var y1 := 0.34 + wall_height - 0.08
    var hw := house_width * 0.5 - 0.10
    var hd := house_depth * 0.5 - 0.10
    for z in [-hd, hd]:
        t.append(_scaled_box(Vector3(-hw, (y0+y1)*0.5, z), Vector3(0.16, y1-y0, 0.16)))
        t.append(_scaled_box(Vector3(hw, (y0+y1)*0.5, z), Vector3(0.16, y1-y0, 0.16)))
        t.append(_scaled_box(Vector3(0, y0, z), Vector3(house_width, 0.16, 0.16)))
        t.append(_scaled_box(Vector3(0, y1, z), Vector3(house_width, 0.18, 0.18)))
    for x in [-hw, hw]:
        t.append(_scaled_box(Vector3(x, (y0+y1)*0.5, 0), Vector3(0.16, y1-y0, house_depth)))
    _batch("Exposed timber frame", t, _mat(_wood_color().darkened(0.22)))

func _make_windows_and_door() -> void:
    var wood := _mat(_wood_color())
    var glass := _mat(Color(0.30, 0.48, 0.55), 0.28)
    var z := -house_depth * 0.5 - 0.09
    var frames: Array[Transform3D] = []
    for x in [-house_width * 0.29, house_width * 0.29]:
        var center := Vector3(x, 1.78, z)
        for dx in [-0.34, 0.34]:
            frames.append(_scaled_box(center + Vector3(dx, 0, 0), Vector3(0.10, 0.78, 0.12)))
        for dy in [-0.34, 0.34]:
            frames.append(_scaled_box(center + Vector3(0, dy, 0), Vector3(0.78, 0.10, 0.12)))
        _add_box("Inset window glass", Vector3(0.56, 0.58, 0.045), center, glass)
        _add_box("Window crossbar", Vector3(0.06, 0.58, 0.14), center, wood)
    _batch("Window frames", frames, wood)
    _add_box("Oak entrance door", Vector3(0.78, 1.55, 0.13), Vector3(0, 1.22, z - 0.015), wood)
    _add_box("Door iron handle", Vector3(0.07, 0.07, 0.07), Vector3(0.25, 1.18, z - 0.10), _mat(Color(0.72, 0.62, 0.38), 0.42))

func _make_roof_tiles() -> void:
    var t: Array[Transform3D] = []
    var roof_y := 0.34 + wall_height + roof_height * 0.72
    for side in [-1.0, 1.0]:
        for row in range(4):
            var x: float = side * (0.30 + float(row) * (house_width * 0.105))
            for col in range(5):
                var z := -house_depth * 0.48 + float(col) * (house_depth * 0.24)
                var y := roof_y - float(row) * (roof_height * 0.16)
                var slope_angle: float = -side * atan(roof_height / (house_width * 0.5 + 0.31))
                t.append(_scaled_rotated_box(Vector3(x, y, z), Vector3(0.48, 0.075, 0.52), slope_angle))
    _batch("Roof tile detailing", t, _mat(_roof_color().darkened(0.12)))
    _add_box("Roof ridge cap", Vector3(0.18, 0.18, house_depth + 0.72), Vector3(0, 0.34 + wall_height + roof_height - 0.08, 0), _mat(_roof_color().lightened(0.12)))

func _make_special_detail() -> void:
    var n := building_name.to_lower()
    var stone := _mat(_stone_color())
    if n.contains("forge") or n.contains("smith") or n.contains("smelter"):
        _add_box("Forge chimney", Vector3(0.52, 1.65, 0.58), Vector3(house_width * 0.30, 0.34 + wall_height + 0.65, -house_depth * 0.24), stone)
        _add_box("Chimney crown", Vector3(0.68, 0.16, 0.72), Vector3(house_width * 0.30, 1.10 + wall_height, -house_depth * 0.24), _mat(Color(0.20,0.18,0.16)))
    elif n.contains("mill"):
        _add_box("Mill axle", Vector3(0.18, 0.18, 1.8), Vector3(0, 1.8, -house_depth * 0.5 - 0.65), _mat(_wood_color()))
        for i in range(4):
            var sail := _add_box("Mill sail", Vector3(0.18, 1.35, 0.12), Vector3(0, 1.8, -house_depth * 0.5 - 0.78), _mat(_wood_color()))
            sail.rotation.z = float(i) * PI * 0.5
            sail.name = "Mill sail %d" % i
    else:
        _add_box("Stone chimney", Vector3(0.42, 0.95, 0.46), Vector3(house_width * 0.28, 0.34 + wall_height + roof_height * 0.58, -house_depth * 0.20), stone)

func _stone_color() -> Color:
    match terrain_type:
        "Forest": return Color(0.30, 0.29, 0.25)
        "Highlands": return Color(0.48, 0.47, 0.44)
        "Riverlands": return Color(0.38, 0.43, 0.42)
        "Marsh": return Color(0.34, 0.36, 0.29)
        _: return Color(0.48, 0.43, 0.34)

func _wood_color() -> Color:
    return Color(0.28, 0.16, 0.085) if terrain_type == "Forest" else Color(0.38, 0.23, 0.12)

func _building_color() -> Color:
    var palettes := {"Plains": Color(0.66,0.52,0.35), "Forest": Color(0.48,0.35,0.23), "Highlands": Color(0.52,0.51,0.48), "Riverlands": Color(0.49,0.54,0.49), "Marsh": Color(0.49,0.46,0.32)}
    var base: Color = palettes.get(terrain_type, Color(0.55,0.42,0.28))
    if rarity == "Legendary":
        return base.lerp(Color(0.95,0.72,0.18), 0.22)
    if rarity == "Epic":
        return base.lerp(Color(0.55,0.28,0.78), 0.14)
    return base

func _roof_color() -> Color:
    var colors := [Color(0.36,0.12,0.09), Color(0.22,0.27,0.32), Color(0.52,0.34,0.15), Color(0.22,0.31,0.19), Color(0.32,0.27,0.22), Color(0.48,0.43,0.34)]
    if rarity == "Legendary":
        return rarity_color
    return colors[rng.randi_range(0, colors.size() - 1)]
