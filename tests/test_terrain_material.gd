extends SceneTree

var failures := 0
var checks := 0

func _initialize() -> void:
    call_deferred("_run")

func _check(condition: bool, message: String) -> void:
    checks += 1
    if condition:
        print("PASS: " + message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func _run() -> void:
    var game_script := load("res://scripts/game.gd")
    _check(game_script != null, "game script loads")
    if game_script == null:
        quit(1)
        return

    var game = game_script.new()
    root.add_child(game)
    await process_frame
    await process_frame

    var terrain_material: ShaderMaterial
    var terrain_mesh_instance: MeshInstance3D
    var stack: Array[Node] = [game]
    while not stack.is_empty():
        var node: Node = stack.pop_back()
        if node is MeshInstance3D:
            var mesh_instance := node as MeshInstance3D
            var candidate := mesh_instance.material_override as ShaderMaterial
            if candidate != null and candidate.shader != null and candidate.shader.resource_path.ends_with("terrain_triplanar.gdshader"):
                terrain_material = candidate
                terrain_mesh_instance = mesh_instance
                break
        for child in node.get_children():
            stack.append(child)

    _check(terrain_material != null, "terrain mesh uses the triplanar shader")
    _check(terrain_mesh_instance != null and terrain_mesh_instance.mesh != null, "terrain mesh resource exists")
    if terrain_material != null:
        var control_map := terrain_material.get_shader_parameter("terrain_control_map") as Texture2D
        _check(control_map != null, "terrain control map is assigned")
        if control_map != null:
            var image := control_map.get_image()
            _check(image != null and image.get_width() == 256 and image.get_height() == 256, "control map is a 256x256 image")
            if image != null:
                var samples_valid := true
                for point in [Vector2i(0, 0), Vector2i(64, 64), Vector2i(128, 128), Vector2i(192, 192), Vector2i(255, 255)]:
                    var weights := image.get_pixel(point.x, point.y)
                    var total := weights.r + weights.g + weights.b + weights.a
                    if weights.r < 0.0 or weights.g < 0.0 or weights.b < 0.0 or weights.a < 0.0 or total > 1.01:
                        samples_valid = false
                _check(samples_valid, "sampled biome weights are finite-range and do not exceed 1.01")

        var shader_code := terrain_material.shader.code
        _check(shader_code.contains("triplanar_grain"), "shader includes triplanar projection helper")
        _check(shader_code.contains("height_blend_sharpness"), "shader includes height-aware material blending")
        _check(shader_code.contains("macro_scale"), "shader includes macro variation control")

    print("TERRAIN MATERIAL TESTS: %d checks, %d failures" % [checks, failures])
    game.queue_free()
    await process_frame
    quit(1 if failures > 0 else 0)
