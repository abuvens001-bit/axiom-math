extends SceneTree

const IDS := ["cottage", "townhouse", "smithy", "merchant", "lodge"]
const DIR := "res://assets/3d/houses/"
var failures := 0

func _initialize() -> void:
    call_deferred("_run")

func _check(ok: bool, label: String) -> void:
    print(("PASS: " if ok else "FAIL: ") + label)
    if not ok:
        failures += 1

func _remove_save() -> void:
    var codec = load("res://scripts/npc_save_codec.gd")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(codec._path_for("nexora_village_world")))

func _run() -> void:
    var report = JSON.parse_string(FileAccess.get_file_as_string(DIR + "houses.json"))
    _check(report is Dictionary, "houses.json is readable")
    var sizes := {}
    for id in IDS:
        _check(ResourceLoader.exists(DIR + id + ".glb"), id + " model is imported")
        var model: Node3D = load(DIR + id + ".glb").instantiate()
        var bounds := AABB()
        var surfaces := 0
        var textured := 0
        for node in model.find_children("*", "MeshInstance3D", true, false):
            var mesh: Mesh = node.mesh
            bounds = bounds.merge(node.transform * mesh.get_aabb())
            for i in range(mesh.get_surface_count()):
                var material := mesh.surface_get_material(i) as BaseMaterial3D
                surfaces += 1
                if material != null and material.albedo_texture != null and material.normal_texture != null:
                    textured += 1
        _check(surfaces >= 6 and textured == surfaces, "%s: %d surfaces, all with albedo and normal textures" % [id, surfaces])
        _check(bounds.size.x < 7.0 and bounds.size.z < 6.0 and bounds.size.y > 3.5 and bounds.size.y < 8.5, "%s size %s is house sized" % [id, bounds.size])
        _check(bounds.position.y > -0.2, id + " stands on the ground")
        _check(int(report[id]["triangles"]) > 2000 and int(report[id]["triangles"]) < 80000, "%s triangles %d within mobile budget" % [id, int(report[id]["triangles"])])
        sizes[id] = bounds.size
        model.free()
    var distinct := {}
    for id in sizes:
        distinct[sizes[id].snapped(Vector3.ONE * 0.1)] = true
    _check(distinct.size() == IDS.size(), "all five silhouettes have different dimensions")

    _remove_save()
    var world = load("res://main.tscn").instantiate()
    root.add_child(world)
    for frame in range(5):
        await process_frame
    var placed := {}
    for building in world.buildings:
        if building.get_node_or_null("HouseModel") != null:
            placed[building.model_id] = building.get_node_or_null("CollisionShape3D") != null
    _check(placed.size() == 5 and not placed.values().has(false), "five different houses with collision stand in the village")

    world.camera.look_at_from_position(Vector3(0, 13, 31), Vector3(0, 1.5, 11))
    for frame in range(5):
        await RenderingServer.frame_post_draw
    print("RENDER INFO: draw_calls=%d primitives=%d texture_mem_mb=%.1f" % [
        RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
        RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
        RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0])
    var image: Image = root.get_texture().get_image()
    image.convert(Image.FORMAT_RGB8)
    image.resize(960, 540)
    print("VILLAGE_BASE64:", Marshalls.raw_to_base64(image.save_jpg_to_buffer(0.75)))
    world.queue_free()
    await process_frame
    _remove_save()
    print("HOUSE TESTS: failures=%d" % failures)
    quit(1 if failures > 0 else 0)
