extends SceneTree

const GAME_SCRIPT = preload("res://scripts/game.gd")
const WORLD_DISPLAY_SCRIPT = preload("res://scripts/world_asset_display.gd")

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var world = GAME_SCRIPT.new()
    get_root().add_child(world)
    var display = WORLD_DISPLAY_SCRIPT.new()
    world.add_child(display)
    await process_frame
    var failures := 0
    if display.imported_models.size() != 3:
        push_error("Expected 3 imported GLB models in the gameplay world, got %d" % display.imported_models.size())
        failures += 1
    for model in display.imported_models:
        if not is_instance_valid(model) or model.get_child_count() == 0:
            push_error("An imported gameplay model is missing or empty.")
            failures += 1
    print("GAME WORLD MODEL TEST: imported=%d failures=%d" % [display.imported_models.size(), failures])
    quit(1 if failures > 0 else 0)
