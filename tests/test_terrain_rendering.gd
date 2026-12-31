extends SceneTree

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var packed := load("res://main.tscn") as PackedScene
    if packed == null:
        push_error("Main scene failed to load.")
        quit(1)
        return
    var world := packed.instantiate()
    get_root().add_child(world)
    await process_frame
    var failures := 0
    var terrain_material: ShaderMaterial
    for node in world.find_children("*", "MeshInstance3D", true, false):
        var mi := node as MeshInstance3D
        if mi.mesh != null and mi.mesh.get_surface_count() > 0:
            var material := mi.get_active_material(0)
            if material is ShaderMaterial and (material as ShaderMaterial).shader != null:
                if (material as ShaderMaterial).shader.resource_path.ends_with("terrain_triplanar.gdshader"):
                    terrain_material = material
                    break
    if terrain_material == null:
        push_error("Terrain triplanar shader is not assigned to the terrain mesh.")
        failures += 1
    elif terrain_material.get_shader_parameter("terrain_control_map") == null:
        push_error("Runtime terrain control texture cache was not assigned.")
        failures += 1
    # Front faces are clockwise seen from above, so the XZ cross product points down.
    var chunks := 0
    var triangles := 0
    var wrong := 0
    for node in world.get_node("Terrain").get_children():
        var faces := (node as MeshInstance3D).mesh.get_faces()
        chunks += 1
        for i in range(0, faces.size(), 3):
            var normal := (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i])
            if absf(normal.y) < 0.0001:
                continue # the vertical skirts between detail levels
            triangles += 1
            if normal.y >= 0.0:
                wrong += 1
    print("TERRAIN WINDING: chunks=%d triangles=%d wrong=%d" % [chunks, triangles, wrong])
    if chunks != 128 or triangles == 0 or wrong > 0:
        push_error("Terrain chunks are missing or face downwards.")
        failures += 1
    if not world.get_node("TerrainBody").get_child(0).shape is HeightMapShape3D:
        push_error("The terrain has no height map collision.")
        failures += 1
    var grass := world.get_node_or_null("GPU_Instanced_Grass") as MultiMeshInstance3D
    var rocks := world.get_node_or_null("GPU_Instanced_Rocks") as MultiMeshInstance3D
    if grass == null or grass.multimesh == null or grass.multimesh.instance_count != 1250:
        push_error("GPU grass MultiMesh population is missing or has an incorrect count.")
        failures += 1
    if rocks == null or rocks.multimesh == null or rocks.multimesh.instance_count != 260:
        push_error("GPU rock MultiMesh population is missing or has an incorrect count.")
        failures += 1
    if grass != null and grass.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF:
        push_error("Grass dither LOD fade is not enabled.")
        failures += 1
    if rocks != null and rocks.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF:
        push_error("Rock dither LOD fade is not enabled.")
        failures += 1
    print("TERRAIN RENDER TEST: failures=%d grass=%d rocks=%d" % [failures, 1250 if grass != null else 0, 260 if rocks != null else 0])
    quit(1 if failures > 0 else 0)
