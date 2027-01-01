extends Node3D

const ASSETS := [
    {"path": "res://assets/3d/animated/armor_silver.glb", "label": "Silver plate armor", "animation": "ShowcaseTurn"},
    {"path": "res://assets/3d/animated/model_img.glb", "label": "IMG model", "animation": "ShowcaseTurn"},
    {"path": "res://assets/3d/animated/sample.glb", "label": "Sample model", "animation": "ShowcaseTurn"},
    {"path": "res://assets/3d/base/man_base_character_rigged.glb", "label": "Rigged human base", "animation": "Walk", "target_height": 1.85}
]
const TARGET_HEIGHT := 3.0
const SPACING := 4.5

func _ready() -> void:
    _create_lighting()
    _create_floor()
    _create_camera()
    for index in range(ASSETS.size()):
        _add_asset(ASSETS[index], index)

func _add_asset(info: Dictionary, index: int) -> void:
    var packed := load(info["path"]) as PackedScene
    if packed == null:
        push_error("Could not load GLB as PackedScene: " + info["path"])
        return

    var model := packed.instantiate() as Node3D
    if model == null:
        push_error("GLB root is not Node3D: " + info["path"])
        return
    add_child(model)

    var bounds := _get_combined_bounds(model)
    if bounds.size.length() <= 0.001:
        push_error("GLB has empty geometry bounds: " + info["path"])
        model.queue_free()
        return

    var has_skinned_mesh := false
    for node in model.find_children("*", "MeshInstance3D", true, false):
        if (node as MeshInstance3D).skin != null:
            has_skinned_mesh = true
            break

    var display_height := float(info.get("target_height", TARGET_HEIGHT))
    var factor := 1.0
    var collision_size := Vector3(0.6, display_height, 0.4)
    var x_position := (float(index) - 1.5) * SPACING
    if has_skinned_mesh:
        # Preserve the imported armature transform; static mesh bounds do not
        # include the final deformation produced by the skeleton skinning.
        model.scale = Vector3.ONE
        model.position = Vector3(x_position, 0.0, 0.0)
    else:
        factor = display_height / maxf(bounds.size.y, 0.001)
        model.scale = Vector3.ONE * factor
        model.position = Vector3(x_position, -bounds.position.y * factor, 0.0)
        collision_size = bounds.size * factor

    _play_animation(model, info["path"], info["animation"])
    _add_collision_proxy(x_position, collision_size)
    _add_label(info["label"], x_position, display_height)
    print("ANIMATED_ASSET_PREVIEW: ", info["path"], " | bounds=", bounds.size, " | skinned=", has_skinned_mesh, " | scale=", factor)

func _play_animation(model: Node3D, asset_path: String, preferred: String) -> void:
    var players := model.find_children("*", "AnimationPlayer", true, false)
    if players.is_empty():
        push_error("No AnimationPlayer imported from GLB: " + asset_path)
        return
    var player := players[0] as AnimationPlayer
    var selected := ""
    for clip in player.get_animation_list():
        if clip.to_lower().contains(preferred.to_lower()):
            selected = clip
            break
    if selected.is_empty():
        push_error("Animation '" + preferred + "' not found in " + asset_path + "; available=" + str(player.get_animation_list()))
        return
    var animation := player.get_animation(selected)
    animation.loop_mode = Animation.LOOP_LINEAR
    player.play(selected)
    print("GLB_ANIMATION_PLAYING: ", selected, " | ", asset_path)

func _get_combined_bounds(root: Node3D) -> AABB:
    var result := AABB()
    var found := false
    var inverse_root := root.global_transform.affine_inverse()
    for node in root.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh == null:
            continue
        var local_bounds := mesh_instance.get_aabb()
        var relative_transform := inverse_root * mesh_instance.global_transform
        var transformed := local_bounds * relative_transform
        if not found:
            result = transformed
            found = true
        else:
            result = result.merge(transformed)
    return result

func _add_collision_proxy(x_position: float, size: Vector3) -> void:
    var body := StaticBody3D.new()
    body.name = "PreviewCollisionProxy"
    body.position = Vector3(x_position, size.y * 0.5, 0.0)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(maxf(size.x, 0.15), maxf(size.y, 0.15), maxf(size.z, 0.15))
    collision.shape = shape
    body.add_child(collision)
    add_child(body)

func _add_label(label_text: String, x_position: float, display_height: float) -> void:
    var label := Label3D.new()
    label.text = label_text
    label.position = Vector3(x_position, display_height + 0.35, 0.0)
    label.font_size = 32
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    add_child(label)

func _create_floor() -> void:
    var floor := MeshInstance3D.new()
    var mesh := PlaneMesh.new()
    mesh.size = Vector2(28.0, 12.0)
    floor.mesh = mesh
    floor.position = Vector3(0.0, -0.04, 0.0)
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.19, 0.22, 0.20)
    material.roughness = 1.0
    floor.material_override = material
    add_child(floor)

    var floor_body := StaticBody3D.new()
    var floor_collision := CollisionShape3D.new()
    var floor_shape := BoxShape3D.new()
    floor_shape.size = Vector3(28.0, 0.1, 12.0)
    floor_collision.shape = floor_shape
    floor_body.position.y = -0.1
    floor_body.add_child(floor_collision)
    add_child(floor_body)

func _create_camera() -> void:
    var camera := Camera3D.new()
    camera.position = Vector3(0.0, 4.5, 20.0)
    camera.fov = 52.0
    add_child(camera)
    camera.look_at(Vector3(0.0, 1.5, 0.0), Vector3.UP)
    camera.current = true

func _create_lighting() -> void:
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48.0, -25.0, 0.0)
    sun.light_energy = 1.3
    add_child(sun)
    var environment_node := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color(0.075, 0.09, 0.105)
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.72, 0.76, 0.82)
    environment.ambient_light_energy = 0.8
    environment_node.environment = environment
    add_child(environment_node)
