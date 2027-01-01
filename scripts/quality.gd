extends Node
# Graphics presets for phones and desktops, with an on-screen FPS counter and
# an automatic mode that steps down when the device cannot keep up.

const PRESETS := {
    "low": {"scale": 0.65, "shadows": false, "msaa": Viewport.MSAA_DISABLED, "density": 0.35, "range": 0.65, "house_detail": 20.0},
    "medium": {"scale": 0.85, "shadows": false, "msaa": Viewport.MSAA_DISABLED, "density": 0.7, "range": 0.85, "house_detail": 34.0},
    "high": {"scale": 1.0, "shadows": true, "msaa": Viewport.MSAA_2X, "density": 1.0, "range": 1.0, "house_detail": 52.0},
}
const ORDER := ["low", "medium", "high"]
const SETTINGS := "user://graphics.cfg"

var world: Node3D
var mode := "auto"
var level := "high"
var label: Button
var clock := 0.0
var slow_time := 0.0
var fast_time := 0.0

func setup(owner_world: Node3D, layer: CanvasLayer) -> void:
    world = owner_world
    var mobile := OS.has_feature("mobile")
    level = "medium" if mobile else "high"
    var config := ConfigFile.new()
    if config.load(SETTINGS) == OK:
        mode = str(config.get_value("graphics", "mode", "auto"))
    if PRESETS.has(mode):
        level = mode
    # Streaming renders the world a second time, so keep the game itself light.
    if OS.get_environment("SPECTATOR") == "1":
        mode = "low"
        level = "low"
    Engine.max_fps = 60
    label = Button.new()
    label.name = "GraphicsButton"
    label.position = Vector2(248, 82)
    label.custom_minimum_size = Vector2(250, 46)
    label.pressed.connect(cycle)
    layer.add_child(label)
    apply()

func cycle() -> void:
    var modes := ["auto", "low", "medium", "high"]
    mode = modes[(modes.find(mode) + 1) % modes.size()]
    if PRESETS.has(mode):
        level = mode
    var config := ConfigFile.new()
    config.set_value("graphics", "mode", mode)
    config.save(SETTINGS)
    apply()

func apply() -> void:
    var preset: Dictionary = PRESETS[level]
    var viewport := world.get_viewport()
    viewport.scaling_3d_scale = preset["scale"]
    viewport.msaa_3d = preset["msaa"]
    world.apply_quality(preset)
    _refresh()

func _refresh() -> void:
    if label != null:
        label.text = "FPS %d • Graphics: %s" % [Engine.get_frames_per_second(), ("Auto/" if mode == "auto" else "") + level.capitalize()]

func _process(delta: float) -> void:
    clock += delta
    if clock < 0.5:
        return
    var fps := Engine.get_frames_per_second()
    if mode == "auto" and Time.get_ticks_msec() > 6000 and DisplayServer.get_name() != "headless":
        slow_time = slow_time + clock if fps < 27.0 else 0.0
        fast_time = fast_time + clock if fps > 57.0 else 0.0
        var index := ORDER.find(level)
        if slow_time > 4.0 and index > 0:
            level = ORDER[index - 1]
            slow_time = 0.0
            apply()
        elif fast_time > 30.0 and index < ORDER.size() - 1 and not OS.has_feature("mobile"):
            level = ORDER[index + 1]
            fast_time = 0.0
            apply()
    clock = 0.0
    _refresh()
