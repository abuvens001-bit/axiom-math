extends SceneTree

var checked_model_count := 0
var mesh_instance_count := 0
var face_vertex_count := 0
var failures: Array[String] = []

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var root_path := "res://assets/generated"
    var directory := DirAccess.open(root_path)
    if directory == null:
        push_error("Generated assets directory is missing: %s" % root_path)
        quit(1)
        return

    _scan_directory(root_path)
    if checked_model_count == 0:
        push_error("No generated GLB assets were found")
        quit(1)
        return
    if not failures.is_empty():
        for failure in failures:
            push_error(failure)
        quit(1)
        return

    print("Generated GLB Godot validation passed: %d model(s), %d mesh instance(s), %d face vertices" % [
        checked_model_count,
        mesh_instance_count,
        face_vertex_count
    ])
    quit(0)

func _scan_directory(path: String) -> void:
    var directory := DirAccess.open(path)
    if directory == null:
        failures.append("Cannot open directory: %s" % path)
        return

    directory.list_dir_begin()
    var entry := directory.get_next()
    while entry != "":
        if entry.begins_with("."):
            entry = directory.get_next()
            continue
        var child_path := path.path_join(entry)
        if directory.current_is_dir():
            _scan_directory(child_path)
        elif entry.to_lower().ends_with(".glb"):
            _validate_model(child_path)
        entry = directory.get_next()
    directory.list_dir_end()

func _validate_model(model_path: String) -> void:
    checked_model_count += 1
    var resource := load(model_path)
    if not resource is PackedScene:
        failures.append("GLB did not import as PackedScene: %s" % model_path)
        return

    var instance := (resource as PackedScene).instantiate()
    if instance == null:
        failures.append("GLB could not be instantiated: %s" % model_path)
        return

    var before_meshes := mesh_instance_count
    var before_faces := face_vertex_count
    _collect_meshes(instance)
    instance.free()

    if mesh_instance_count == before_meshes or face_vertex_count == before_faces:
        failures.append("GLB contains no usable mesh geometry: %s" % model_path)
    else:
        print("PASS %s" % model_path)

func _collect_meshes(node: Node) -> void:
    if node is MeshInstance3D:
        var mesh := (node as MeshInstance3D).mesh
        if mesh != null:
            mesh_instance_count += 1
            face_vertex_count += mesh.get_faces().size()
    for child in node.get_children():
        _collect_meshes(child)
