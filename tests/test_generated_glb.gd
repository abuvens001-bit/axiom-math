extends SceneTree

const MODEL_PATH := "res://assets/generated/cpu-smoke-test/cpu-smoke-test.glb"

var mesh_instance_count := 0
var face_vertex_count := 0

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var resource := load(MODEL_PATH)
    if not resource is PackedScene:
        push_error("Generated GLB did not import as a PackedScene: %s" % MODEL_PATH)
        quit(1)
        return

    var instance := (resource as PackedScene).instantiate()
    if instance == null:
        push_error("Generated GLB scene could not be instantiated")
        quit(1)
        return

    _collect_meshes(instance)
    instance.free()

    if mesh_instance_count == 0 or face_vertex_count == 0:
        push_error("Generated GLB contains no usable mesh geometry")
        quit(1)
        return

    print("Generated GLB Godot import passed: %d mesh instance(s), %d face vertices" % [
        mesh_instance_count,
        face_vertex_count
    ])
    quit(0)

func _collect_meshes(node: Node) -> void:
    if node is MeshInstance3D:
        var mesh := (node as MeshInstance3D).mesh
        if mesh != null:
            mesh_instance_count += 1
            face_vertex_count += mesh.get_faces().size()

    for child in node.get_children():
        _collect_meshes(child)
