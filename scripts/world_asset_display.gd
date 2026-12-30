extends Node3D

const WORLD_MODELS := [
    {"path": "res://assets/3d/models/armor_silver.glb", "label": "Silver Armour Display", "position": Vector2(-8.0, 0.0), "height": 1.85},
    {"path": "res://assets/3d/models/model_img.glb", "label": "Imported Model II", "position": Vector2(-13.0, 0.0), "height": 2.2},
    {"path": "res://assets/3d/models/sample.glb", "label": "Imported Model III", "position": Vector2(-18.0, 0.0), "height": 1.6}
]

var imported_models: Array[Node3D] = []

func _ready() -> void:
    call_deferred("_spawn_all_world_models")

func _spawn_all_world_models() -> void:
    var world := get_parent()
    if world == null or not world.is_inside_tree():
        push_error("World model display parent is not ready.")
        return
    for info in WORLD_MODELS:
        _spawn_world_model(world, info)

func _spawn_world_model(world: Node, info: Dictionary) -> void:
    var path: String = info["path"]
    if not ResourceLoader.exists(path):
        push_error("World model is missing from the project: " + path)
        return
    var packed := load(path) as PackedScene
    if packed == null:
        push_error("World model did not import as PackedScene: " + path)
        return
    var model := packed.instantiate() as Node3D
    if model == null:
        push_error("World model root is not Node3D: " + path)
        return
    model.name = path.get_file().get_basename()
    _remove_empty_mesh_nodes(model)
    world.add_child(model)

    # The dummy renderer used by --headless cannot provide reliable mesh bounds.
    # Keep asset import/scene checks renderer-independent; full bounds and placement
    # are validated by the software-rendered Xvfb test.
    if DisplayServer.get_name() == "headless":
        imported_models.append(model)
        print("GAME_WORLD_MODEL_IMPORTED_HEADLESS: ", path)
        return

    var bounds := _combined_bounds(model)
    if bounds.size.y <= 0.001:
        push_error("World model has no measurable mesh bounds: " + path)
        model.queue_free()
        return

    var target_height: float = float(info["height"])
    var factor := target_height / bounds.size.y
    model.scale = Vector3.ONE * factor
    var xz: Vector2 = info["position"]
    var ground_y := float(world.call("_height_at", xz.x, xz.y))
    model.position = Vector3(xz.x, ground_y - bounds.position.y * factor, xz.y)
    model.rotation.y = PI * 0.12

    var pedestal := MeshInstance3D.new()
    var pedestal_mesh := CylinderMesh.new()
    pedestal_mesh.top_radius = maxf(bounds.size.x, bounds.size.z) * factor * 0.62
    pedestal_mesh.bottom_radius = pedestal_mesh.top_radius * 1.08
    pedestal_mesh.height = 0.22
    pedestal.mesh = pedestal_mesh
    pedestal.position = Vector3(xz.x, ground_y + 0.11, xz.y)
    var stone := StandardMaterial3D.new()
    stone.albedo_color = Color(0.22, 0.25, 0.27)
    stone.roughness = 0.88
    pedestal.material_override = stone
    world.add_child(pedestal)

    var label := Label3D.new()
    label.text = str(info["label"])
    label.position = Vector3(xz.x, ground_y + target_height + 0.45, xz.y)
    label.font_size = 28
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    world.add_child(label)

    imported_models.append(model)
    print("GAME_WORLD_MODEL_IMPORTED: ", path, " | scaled_height=", target_height)

func _remove_empty_mesh_nodes(root: Node3D) -> void:
    # Imported GLBs may contain placeholder MeshInstance3D nodes without a mesh.
    # Keep their scene hierarchy intact, but give them an empty mesh resource.
    # Freeing a null-mesh instance makes Godot 4.3's dummy renderer emit
    # mesh_get_surface_count(null) errors during scene teardown.
    for node in root.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh == null:
            mesh_instance.mesh = ArrayMesh.new()

func _combined_bounds(root: Node3D) -> AABB:
    var result := AABB()
    var found := false
    for node in root.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh == null or mesh_instance.mesh.get_surface_count() == 0:
            continue
        var relative_transform := _relative_transform(root, mesh_instance)
        var transformed := relative_transform * mesh_instance.mesh.get_aabb()
        if not found:
            result = transformed
            found = true
        else:
            result = result.merge(transformed)
    return result

func _relative_transform(root: Node3D, node: Node3D) -> Transform3D:
    var chain: Array[Node3D] = []
    var current: Node = node
    while current != null and current != root:
        if current is Node3D:
            chain.append(current as Node3D)
        current = current.get_parent()
    var relative := Transform3D.IDENTITY
    for index in range(chain.size() - 1, -1, -1):
        relative = relative * chain[index].transform
    return relative
