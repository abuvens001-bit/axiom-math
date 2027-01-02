extends Control
# Shows where the moving thumb is: a ring where it landed and a knob it drags.

const REACH := 90.0

var run
var inset := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

var drawn := []

# Redrawn only when the thumb has moved.
func _process(_delta: float) -> void:
	var now := [run.stick_finger, run.stick_start, run.move_input, size]
	if now != drawn:
		drawn = now
		queue_redraw()

func _draw() -> void:
	var held: bool = run.stick_finger >= 0
	var middle: Vector2 = run.stick_start if held else Vector2(inset + 150.0, size.y - 150.0)
	var strength := 1.0 if held else 0.45
	draw_circle(middle, REACH, Color(0.0, 0.0, 0.0, 0.22 * strength))
	draw_arc(middle, REACH, 0, TAU, 48, Color(1.0, 1.0, 1.0, 0.55 * strength), 3.0)
	draw_circle(middle + (run.move_input as Vector2) * REACH, 36.0, Color(1.0, 0.9, 0.65, 0.75 * strength))
