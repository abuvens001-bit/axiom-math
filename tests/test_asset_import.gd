extends SceneTree

const MODEL_PATHS := [
    "res://assets/3d/models/armor_silver.glb",
    "res://assets/3d/models/model_img.glb",
    "res://assets/3d/models/sample.glb"
]

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var failures := 0
    for path in MODEL_PATHS:
        if not ResourceLoader.exists(path):
            push_error("Missing model file: " + path)
            failures += 1
            continue
        var resource = load(path)
        if not resource is PackedScene:
            push_error("GLB did not import as PackedScene: " + path)
            failures += 1
            continue
        var packed_scene := resource as PackedScene
        if packed_scene == null:
            push_error("Imported GLB resource is not a PackedScene: " + path)
            failures += 1
            continue
        var instance: Node = packed_scene.instantiate()
        if instance == null:
            push_error("Could not instantiate imported GLB: " + path)
            failures += 1
            continue
        var stats := {"meshes": 0, "surfaces": 0, "vertices": 0, "materials": 0}
        _inspect_node(instance, stats)
        if stats["meshes"] == 0 or stats["vertices"] == 0:
            push_error("No renderable geometry found in: " + path)
            failures += 1
        else:
            print("GLB_IMPORT_OK: ", path, " | ", stats)
        instance.free()

    var preview = load("res://asset_preview.tscn")
    if not preview is PackedScene:
        push_error("Asset preview scene failed to import.")
        failures += 1
    else:
        print("ASSET_PREVIEW_SCENE_OK")

    if failures > 0:
        push_error("Asset import validation failed: " + str(failures) + " failure(s).")
        quit(1)
    else:
        print("All GLB import checks passed.")
        quit(0)

func _inspect_node(node: Node, stats: Dictionary) -> void:
    if node is MeshInstance3D and node.mesh != null:
        stats["meshes"] += 1
        for surface in range(node.mesh.get_surface_count()):
            stats["surfaces"] += 1
            var arrays: Array = node.mesh.surface_get_arrays(surface)
            if arrays.size() > Mesh.ARRAY_VERTEX:
                var vertices = arrays[Mesh.ARRAY_VERTEX]
                if vertices is PackedVector3Array:
                    stats["vertices"] += vertices.size()
            if node.mesh.surface_get_material(surface) != null:
                stats["materials"] += 1
    for child in node.get_children():
        _inspect_node(child, stats)
