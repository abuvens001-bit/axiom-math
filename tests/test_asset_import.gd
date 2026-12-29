extends SceneTree

const MODEL_PATHS := [
    {"path": "res://assets/3d/models/armor_silver.glb", "animated": false, "character": false},
    {"path": "res://assets/3d/models/model_img.glb", "animated": false, "character": false},
    {"path": "res://assets/3d/models/sample.glb", "animated": false, "character": false},
    {"path": "res://assets/3d/animated/armor_silver.glb", "animated": true, "character": false},
    {"path": "res://assets/3d/animated/model_img.glb", "animated": true, "character": false},
    {"path": "res://assets/3d/animated/sample.glb", "animated": true, "character": false},
    {"path": "res://assets/3d/base/man_base_character_rigged.glb", "animated": false, "character": true}
]

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var failures := 0
    for info in MODEL_PATHS:
        var path: String = info["path"]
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
        var instance: Node = packed_scene.instantiate()
        if instance == null:
            push_error("Could not instantiate GLB: " + path)
            failures += 1
            continue
        var stats := {"meshes": 0, "surfaces": 0, "vertices": 0, "materials": 0, "skinned_meshes": 0}
        _inspect_node(instance, stats)
        if stats["meshes"] == 0 or stats["vertices"] == 0:
            push_error("No renderable geometry found in: " + path)
            failures += 1
        elif info["character"]:
            var skeletons := instance.find_children("*", "Skeleton3D", true, false)
            var players := instance.find_children("*", "AnimationPlayer", true, false)
            if skeletons.is_empty():
                push_error("Base character has no Skeleton3D: " + path)
                failures += 1
            elif (skeletons[0] as Skeleton3D).get_bone_count() < 15:
                push_error("Base character skeleton has unexpectedly few bones: " + path)
                failures += 1
            if stats["skinned_meshes"] == 0:
                push_error("Base character has no skinned MeshInstance3D: " + path)
                failures += 1
            if players.is_empty():
                push_error("Base character has no AnimationPlayer: " + path)
                failures += 1
            else:
                var player := players[0] as AnimationPlayer
                var has_walk := false
                var has_run := false
                for clip in player.get_animation_list():
                    has_walk = has_walk or clip.to_lower().contains("walk")
                    has_run = has_run or clip.to_lower().contains("run")
                if not has_walk or not has_run:
                    push_error("Base character must include Walk and Run clips: " + path + " | " + str(player.get_animation_list()))
                    failures += 1
                else:
                    print("RIGGED_BASE_CHARACTER_OK: bones=", (skeletons[0] as Skeleton3D).get_bone_count(), " | animations=", player.get_animation_list())
        elif info["animated"]:
            var players := instance.find_children("*", "AnimationPlayer", true, false)
            if players.is_empty():
                push_error("Animated GLB has no AnimationPlayer: " + path)
                failures += 1
            else:
                var player := players[0] as AnimationPlayer
                for clip in ["Idle", "ShowcaseTurn"]:
                    if not player.has_animation(clip):
                        push_error("Missing animation clip " + clip + " in " + path)
                        failures += 1
                if player.has_animation("Idle") and player.has_animation("ShowcaseTurn"):
                    print("GLB_ANIMATION_IMPORT_OK: ", path, " | clips=Idle,ShowcaseTurn")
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
        print("All original, animated and rigged base character checks passed.")
        quit(0)

func _inspect_node(node: Node, stats: Dictionary) -> void:
    if node is MeshInstance3D and node.mesh != null:
        stats["meshes"] += 1
        if node.skin != null:
            stats["skinned_meshes"] += 1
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
