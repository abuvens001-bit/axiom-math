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
    if _make_landmark():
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

# One material per name across all houses, so identical textures are kept in memory once.
static var _shared_materials := {}
var has_interior := false
var view_level := 0 # 0 whole house, 1 roof off, 2 roof and upper storey off
var doors := {} # name -> {body, angle, open, upper, shape}
var _roof_shapes: Array[CollisionShape3D] = []
var _lights: Array[OmniLight3D] = []
const INTERIOR_VISIBLE_RANGE := 45.0
const DOOR_SECONDS := 0.45

func _load_model() -> bool:
    if model_id.is_empty() or not ResourceLoader.exists(HOUSE_DIR + model_id + ".glb"):
        return false
    var report = JSON.parse_string(FileAccess.get_file_as_string(HOUSE_DIR + "houses.json"))
    if not report is Dictionary or not report.has(model_id):
        push_warning("House collision data is missing for " + model_id)
        return false
    var data: Dictionary = report[model_id]
    var model: Node3D = (load(HOUSE_DIR + model_id + ".glb") as PackedScene).instantiate()
    model.name = "HouseModel"
    add_child(model)
    _share_materials(model)
    var far := model.find_child("Far", true, false) as Node3D
    if far != null:
        far.visible = false
    var index := 0
    for box in data["collision"]:
        var collision := _box_shape(_vec(box["size"]))
        collision.name = "CollisionShape3D" if index == 0 else "CollisionShape3D%d" % index
        collision.position = _vec(box["position"])
        collision.rotation.z = float(box["tilt"])
        add_child(collision)
        if box["group"] == "Roof":
            _roof_shapes.append(collision)
        index += 1
    for entry in data["doors"]:
        _make_door(model, entry)
    for entry in data["lights"]:
        var light := OmniLight3D.new()
        light.position = _vec(entry["position"])
        light.omni_range = float(entry["range"])
        light.light_color = Color(1.0, 0.76, 0.48)
        light.light_energy = 1.2
        light.visible = false
        add_child(light)
        _lights.append(light)
    has_interior = true
    _update_interior()
    return true

func _vec(values: Array) -> Vector3:
    return Vector3(values[0], values[1], values[2])

func _box_shape(size: Vector3) -> CollisionShape3D:
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collision.shape = shape
    return collision

func _share_materials(model: Node) -> void:
    for node in model.find_children("*", "MeshInstance3D", true, false):
        var mesh: Mesh = node.mesh
        for i in range(mesh.get_surface_count()):
            var material := mesh.surface_get_material(i)
            if material == null or material.resource_name.is_empty():
                continue
            if not _shared_materials.has(material.resource_name):
                _shared_materials[material.resource_name] = material
            mesh.surface_set_material(i, _shared_materials[material.resource_name])

func _make_door(model: Node, entry: Dictionary) -> void:
    var visual := model.find_child(str(entry["name"]), true, false) as Node3D
    if visual == null:
        push_warning("House door is missing: %s %s" % [model_id, entry["name"]])
        return
    var body := AnimatableBody3D.new()
    body.name = str(entry["name"]) + "Body"
    body.sync_to_physics = false
    body.position = _vec(entry["hinge"])
    body.set_meta("house_door", str(entry["name"]))
    var collision := _box_shape(_vec(entry["size"]))
    collision.position = _vec(entry["offset"])
    body.add_child(collision)
    add_child(body)
    visual.reparent(body, false)
    visual.position = Vector3.ZERO
    doors[str(entry["name"])] = {"body": body, "angle": float(entry["angle"]), "open": false, "upper": bool(entry["upper"])}

func is_door_open(door_name: String) -> bool:
    return doors.has(door_name) and doors[door_name]["open"]

func set_door_open(door_name: String, open: bool, instant := false) -> void:
    if not doors.has(door_name) or doors[door_name]["open"] == open:
        return
    var door: Dictionary = doors[door_name]
    door["open"] = open
    var target := deg_to_rad(door["angle"]) if open else 0.0
    var body: Node3D = door["body"]
    if instant:
        body.rotation.y = target
    else:
        create_tween().tween_property(body, "rotation:y", target, DOOR_SECONDS)
    _update_interior()

func toggle_door(door_name: String) -> void:
    set_door_open(door_name, not is_door_open(door_name))

# Look inside: hide the roof, then the upper storey, then restore the whole house.
func set_view_level(level: int) -> void:
    if not has_interior:
        return
    view_level = level
    var model := get_node("HouseModel")
    var roof := model.find_child("Roof", true, false) as Node3D
    var upper := model.find_child("Upper", true, false) as Node3D
    if roof != null:
        roof.visible = level < 1
    if upper != null:
        upper.visible = level < 2
    for door in doors.values():
        if door["upper"]:
            door["body"].visible = level < 2
    var far := model.find_child("Far", true, false) as Node3D
    if far != null and level > 0:
        far.visible = false
        for group in ["Shell", "Interior"]:
            (model.find_child(group, true, false) as Node3D).visible = true
        for door in doors.values():
            if not door["upper"]:
                door["body"].visible = true
    # A hidden roof must not swallow taps aimed at the rooms.
    for shape in _roof_shapes:
        shape.disabled = level > 0
    _update_interior()

func cycle_view() -> void:
    var levels := 3 if get_node("HouseModel").find_child("Upper", true, false) != null else 2
    set_view_level((view_level + 1) % levels)

# Android: furniture is skipped from far away and lamps only burn when they can be seen.
func _update_interior() -> void:
    var opened := view_level > 0
    for door in doors.values():
        opened = opened or door["open"]
    for light in _lights:
        light.visible = opened
    var interior := get_node("HouseModel").find_child("Interior", true, false)
    if interior != null:
        for node in interior.find_children("*", "MeshInstance3D", true, false):
            node.visibility_range_end = 0.0 if opened else INTERIOR_VISIBLE_RANGE

# Merges the procedural kit into one vertex-coloured mesh: one draw call a house.
func bake_static() -> void:
    var vertices := PackedVector3Array()
    var normals := PackedVector3Array()
    var colors := PackedColorArray()
    var parts: Array = []
    for child in get_children():
        if child is MeshInstance3D:
            parts.append([child, child.mesh, [child.transform], child.material_override])
        elif child is MultiMeshInstance3D:
            var transforms: Array = []
            for i in range(child.multimesh.instance_count):
                transforms.append(child.transform * child.multimesh.get_instance_transform(i))
            parts.append([child, child.multimesh.mesh, transforms, child.material_override])
    for part in parts:
        var mesh: Mesh = part[1]
        var material := part[3] as StandardMaterial3D
        var color := material.albedo_color if material != null else Color(0.6, 0.6, 0.6)
        for surface in range(mesh.get_surface_count()):
            var arrays := mesh.surface_get_arrays(surface)
            var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
            var point_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
            var indices := PackedInt32Array()
            if arrays[Mesh.ARRAY_INDEX] != null:
                indices = arrays[Mesh.ARRAY_INDEX]
            if indices.is_empty():
                indices = PackedInt32Array(range(points.size()))
            for transform in part[2]:
                var turn: Basis = transform.basis.inverse().transposed()
                for index in indices:
                    vertices.append(transform * points[index])
                    normals.append((turn * point_normals[index]).normalized())
                    colors.append(color)
        part[0].free()
    if vertices.is_empty():
        return
    var baked := []
    baked.resize(Mesh.ARRAY_MAX)
    baked[Mesh.ARRAY_VERTEX] = vertices
    baked[Mesh.ARRAY_NORMAL] = normals
    baked[Mesh.ARRAY_COLOR] = colors
    var merged := ArrayMesh.new()
    merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, baked)
    var merged_material := _mat(Color.WHITE)
    merged_material.vertex_color_use_as_albedo = true
    merged_material.vertex_color_is_srgb = true
    merged.surface_set_material(0, merged_material)
    var node := MeshInstance3D.new()
    node.name = "BakedHouse"
    node.mesh = merged
    add_child(node)

# Far houses use a one-draw-call stand-in; near or opened ones show full detail.
func update_detail(eye: Vector3, distance: float) -> void:
    if not has_interior:
        return
    var model := get_node("HouseModel")
    var far := model.find_child("Far", true, false) as Node3D
    if far == null:
        return
    var opened := view_level > 0
    for door in doors.values():
        opened = opened or door["open"]
    var near := opened or eye.distance_to(global_position) < distance
    far.visible = not near
    for group in ["Shell", "Upper", "Roof", "Interior"]:
        var node := model.find_child(group, true, false) as Node3D
        if node != null:
            node.visible = near and not (group == "Roof" and view_level > 0) and not (group == "Upper" and view_level > 1)
    for door in doors.values():
        door["body"].visible = near and not (door["upper"] and view_level > 1)

func _block(size: Vector3, at: Vector3, layer: int = 1) -> void:
    var body: CollisionObject3D = self
    if layer != 1:
        body = StaticBody3D.new()
        body.collision_layer = layer
        body.collision_mask = 0
        body.set_meta("kind", "gate")
        add_child(body)
    var shape := BoxShape3D.new()
    shape.size = size
    var collider := CollisionShape3D.new()
    collider.shape = shape
    collider.position = at
    body.add_child(collider)

# Walls, gates, towers and churches have shapes of their own.
func _make_landmark() -> bool:
    var n := building_name.to_lower()
    var stone := _mat(_stone_color())
    var dark := _mat(_stone_color().darkened(0.25))
    var wood := _mat(_wood_color())
    if n == "stone wall":
        _add_box("Wall", Vector3(4.0, 2.4, 0.8), Vector3(0, 1.0, 0), stone)
        for i in range(4):
            _add_box("Merlon", Vector3(0.55, 0.45, 0.8), Vector3(-1.5 + i, 2.42, 0), dark)
        _block(Vector3(4.0, 3.2, 0.8), Vector3(0, 1.4, 0))
    elif n == "gatehouse":
        for side in [-1.0, 1.0]:
            _add_box("Gate tower", Vector3(1.1, 3.6, 1.3), Vector3(side * 1.75, 1.6, 0), stone)
            _add_box("Tower cap", Vector3(1.35, 0.35, 1.55), Vector3(side * 1.75, 3.55, 0), dark)
            _block(Vector3(1.1, 3.6, 1.3), Vector3(side * 1.75, 1.6, 0))
        _add_box("Lintel", Vector3(2.4, 0.5, 0.9), Vector3(0, 2.9, 0), wood)
        _block(Vector3(2.4, 2.6, 0.3), Vector3(0, 1.3, 0), 8)
    elif n == "watchtower":
        for x in [-1.0, 1.0]:
            for z in [-1.0, 1.0]:
                _add_box("Post", Vector3(0.28, 4.8, 0.28), Vector3(x, 2.2, z), wood)
        _add_box("Platform", Vector3(2.8, 0.25, 2.8), Vector3(0, 4.5, 0), wood)
        for side in [-1.0, 1.0]:
            _add_box("Rail", Vector3(2.8, 0.7, 0.14), Vector3(0, 4.95, side * 1.33), wood)
            _add_box("Rail", Vector3(0.14, 0.7, 2.8), Vector3(side * 1.33, 4.95, 0), wood)
            _add_box("Canopy post", Vector3(0.14, 1.6, 0.14), Vector3(side * 1.2, 5.4, side * 1.2), wood)
        _add_box("Canopy", Vector3(3.1, 0.3, 3.1), Vector3(0, 6.25, 0), _mat(Color(0.45, 0.16, 0.12)))
        _add_box("Base", Vector3(2.5, 0.5, 2.5), Vector3(0, 0.1, 0), stone)
        _block(Vector3(2.4, 4.8, 2.4), Vector3(0, 2.4, 0))
    elif n == "church":
        var plaster := _mat(Color(0.86, 0.82, 0.72))
        var slate := _mat(Color(0.24, 0.26, 0.34))
        _add_box("Nave", Vector3(3.2, 2.8, 4.4), Vector3(0, 1.4, 0.5), plaster)
        for side in [-1.0, 1.0]:
            var roof := _add_box("Roof", Vector3(2.3, 0.18, 4.7), Vector3(side * 0.85, 3.4, 0.5), slate)
            roof.rotation.z = -side * 0.72
        _add_box("Bell tower", Vector3(1.6, 5.2, 1.6), Vector3(0, 2.6, -2.2), stone)
        _add_box("Spire base", Vector3(1.8, 0.4, 1.8), Vector3(0, 5.35, -2.2), slate)
        _add_box("Spire", Vector3(0.9, 1.2, 0.9), Vector3(0, 6.1, -2.2), slate)
        _add_box("Cross", Vector3(0.14, 1.0, 0.14), Vector3(0, 7.15, -2.2), _mat(Color(0.9, 0.72, 0.2)))
        _add_box("Cross arm", Vector3(0.55, 0.14, 0.14), Vector3(0, 7.3, -2.2), _mat(Color(0.9, 0.72, 0.2)))
        _add_box("Door", Vector3(0.75, 1.5, 0.1), Vector3(0, 0.75, -3.02), wood)
        for side in [-1.0, 1.0]:
            for z in [-0.6, 0.6, 1.8]:
                _add_box("Window", Vector3(0.08, 1.1, 0.4), Vector3(side * 1.62, 1.6, z), _mat(Color(0.25, 0.4, 0.7)))
        _block(Vector3(3.2, 3.6, 5.6), Vector3(0, 1.8, 0))
    else:
        return false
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
    elif n.contains("stable") or n.contains("barn") or n.contains("granary") or n.contains("warehouse"):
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
    elif n.contains("warehouse"):
        # Stacked goods by the door tell a store apart from a dwelling.
        var wood := _mat(_wood_color().lightened(0.18))
        for spot in [Vector3(-1.5, 0.35, -0.55), Vector3(-0.85, 0.35, -0.5), Vector3(-1.2, 0.95, -0.52), Vector3(1.3, 0.35, -0.55)]:
            _add_box("Crate", Vector3(0.58, 0.58, 0.58), spot + Vector3(0, 0, -house_depth * 0.5), wood)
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
