extends SceneTree

const SAVE_CODEC = preload("res://scripts/npc_save_codec.gd")

func _initialize() -> void:
    call_deferred("_capture")

func _capture() -> void:
    # CI previews must always show the deterministic starter world, not user:// data
    # left behind by earlier tests or previous local runs.
    var world_save_path := ProjectSettings.globalize_path(SAVE_CODEC._path_for("nexora_village_world"))
    DirAccess.remove_absolute(world_save_path)
    var scene = load("res://main.tscn").instantiate()
    get_root().add_child(scene)
    for frame in range(90):
        await process_frame
    var starter_buildings: Array = scene.get("buildings")
    var starter_units: Array = scene.get("units")
    if starter_buildings.size() != 12 or starter_units.size() != 5:
        push_error("Fresh world preview must contain exactly 12 starter buildings and 5 residents; got %d buildings and %d residents." % [starter_buildings.size(), starter_units.size()])
        quit(1)
        return
    var image := get_root().get_texture().get_image()
    if image.is_empty():
        push_error("World preview capture returned an empty image")
        quit(1)
        return
    var output_dir := ProjectSettings.globalize_path("res://build")
    DirAccess.make_dir_recursive_absolute(output_dir)
    var result := image.save_png(output_dir.path_join("nexora-world-preview.png"))
    if result != OK:
        push_error("Could not save world preview image: %s" % result)
        quit(1)
        return
    var small: Image = image.duplicate()
    small.convert(Image.FORMAT_RGB8)
    small.resize(640, 360)
    print("PLAYER_BASE64:", Marshalls.raw_to_base64(small.save_jpg_to_buffer(0.7)))
    print("WORLD PREVIEW CAPTURED: %s" % output_dir.path_join("nexora-world-preview.png"))
    quit(0)
