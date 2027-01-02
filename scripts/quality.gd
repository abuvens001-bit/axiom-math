extends Node
# Graphics presets for phones and desktops, with an on-screen FPS counter and
# an automatic mode that holds the frame rate: first it renders the 3D picture
# smaller, then it steps down a preset.

const PRESETS := {
    "low": {"scale": 0.65, "shadows": false, "msaa": Viewport.MSAA_DISABLED, "density": 0.35, "range": 0.65, "house_detail": 20.0},
    "medium": {"scale": 0.85, "shadows": false, "msaa": Viewport.MSAA_DISABLED, "density": 0.7, "range": 0.85, "house_detail": 34.0},
    "high": {"scale": 1.0, "shadows": true, "msaa": Viewport.MSAA_2X, "density": 1.0, "range": 1.0, "house_detail": 52.0},
}
const ORDER := ["low", "medium", "high"]
# Phone screens are 1080 lines or more, so there the 3D picture is capped in
# lines. The interface stays sharp at full resolution.
const PHONE_LINES := {"low": 540.0, "medium": 720.0, "high": 900.0}
const LOWEST_SCALE := 0.4
const SETTINGS := "user://graphics.cfg"

var world: Node3D
var mode := "auto"
var level := "high"
var label: Button
var clock := 0.0
var slow_time := 0.0
var fast_time := 0.0
var trim := 1.0 # automatic extra reduction of the 3D resolution

static func render_scale(preset: String, phone: bool, lines: float, reduction: float) -> float:
    var base: float = PRESETS[preset]["scale"]
    if phone:
        base = minf(1.0, float(PHONE_LINES[preset]) / maxf(lines, 1.0))
    return clampf(base * reduction, LOWEST_SCALE, 1.0)

func setup(owner_world: Node3D, layer: CanvasLayer) -> void:
    world = owner_world
    # Keeps watching while the village stands still during an expedition.
    process_mode = Node.PROCESS_MODE_ALWAYS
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
    trim = 1.0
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
    viewport.scaling_3d_scale = render_scale(level, OS.has_feature("mobile"), viewport.size.y, trim)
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
        # Aim for 60 and never settle below 30.
        slow_time = slow_time + clock if fps < 50.0 else 0.0
        fast_time = fast_time + clock if fps > 57.0 else 0.0
        var index := ORDER.find(level)
        if slow_time > 2.0:
            slow_time = 0.0
            if trim > 0.75:
                trim -= 0.12
                apply()
            elif index > 0 and fps < 40.0:
                level = ORDER[index - 1]
                trim = 1.0
                apply()
        elif fast_time > 20.0:
            fast_time = 0.0
            if trim < 1.0:
                trim = minf(1.0, trim + 0.12)
                apply()
            elif index < ORDER.size() - 1 and not OS.has_feature("mobile"):
                level = ORDER[index + 1]
                apply()
    clock = 0.0
    _refresh()
