extends SceneTree

const UI_SCRIPT = preload("res://scripts/ui/game_hud.gd")

var failures := 0
var checks := 0

class FakeGame:
    extends Node
    var calls: Array[String] = []
    func _build_random() -> void:
        calls.append("build")
    func _save_game() -> void:
        calls.append("save")
    func _load_game() -> void:
        calls.append("load")
    func _spawn_boss() -> void:
        calls.append("boss")
    func _toggle_control_mode() -> void:
        calls.append("mode")
    func _toggle_camera_perspective() -> void:
        calls.append("camera")

func _initialize() -> void:
    call_deferred("_run")

func _check(value: bool, label: String) -> void:
    checks += 1
    if value:
        print("PASS: " + label)
    else:
        failures += 1
        push_error("FAIL: " + label)

func _run() -> void:
    var game := FakeGame.new()
    root.add_child(game)
    var ui = UI_SCRIPT.new()
    root.add_child(ui)
    ui.setup(game)
    await process_frame

    _check(ui.hud_label != null and ui.hint_label != null and ui.boss_label != null, "HUD creates resource, hint and boss status labels")
    _check(ui.is_compact_layout() == (get_root().size.x < 900.0 or get_root().size.y > get_root().size.x), "HUD chooses compact layout from viewport dimensions")
    ui.set_resources(250, 180, 120, 100, 3)
    _check(ui.hud_label.text.contains("250") and ui.hud_label.text.contains("180"), "resource HUD displays authoritative resource values")
    _check(ui.hint_label.text.contains("NEXORA"), "context feedback has a readable initial state")

    var root_control: Control = ui.get_node("UIRoot")
    _check(root_control.mouse_filter == Control.MOUSE_FILTER_IGNORE, "transparent UI root does not intercept empty-world input")
    var dock: Control = root_control.get_node("EmpireActionDock")
    _check(dock.mouse_filter == Control.MOUSE_FILTER_STOP, "action dock consumes taps before world input")

    var buttons := dock.find_children("*", "Button", true, false)
    _check(buttons.size() == 6, "action dock exposes four prototype actions and two hybrid-mode actions")
    for node in buttons:
        var button := node as Button
        if button != null:
            button.pressed.emit()
    _check(game.calls.size() == 6 and game.calls.has("mode") and game.calls.has("camera"), "all HUD actions route to their game-controller callbacks")

    ui.queue_free()
    game.queue_free()
    await process_frame
    print("UI TESTS: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
